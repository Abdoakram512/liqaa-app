import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/specialist_models.dart';
import 'specialist_repository.dart';

/// Cloud Firestore implementation of [SpecialistRepository].
///
/// Stores each approved specialist's cases strictly scoped under:
/// `/specialists/{specialistUid}/cases/{caseId}`
/// with child clinical records in `sessions`, `attempts`, `notes`,
/// and `assignments` subcollections.
class FirestoreSpecialistRepository implements SpecialistRepository {
  final FirebaseFirestore _firestore;
  final String _specialistUid;

  FirestoreSpecialistRepository({
    required FirebaseFirestore firestore,
    required String specialistUid,
  }) : _firestore = firestore,
       _specialistUid = specialistUid;

  CollectionReference<Map<String, dynamic>> get _casesCollection => _firestore
      .collection('specialists')
      .doc(_specialistUid)
      .collection('cases');

  /// The `cases` query currently in flight, shared by concurrent callers.
  ///
  /// Loading the workspace runs getCases, getSessions, getAttempts,
  /// getAssignments and getAssessments together; each needs the case list.
  /// Sharing the pending read turns five identical queries into one. The
  /// snapshot is not kept once the read completes, so later calls always read
  /// fresh data.
  Future<QuerySnapshot<Map<String, dynamic>>>? _casesReadInFlight;

  Future<QuerySnapshot<Map<String, dynamic>>> _readCases() {
    return _casesReadInFlight ??= _casesCollection.get().whenComplete(() {
      _casesReadInFlight = null;
    });
  }

  CollectionReference<Map<String, dynamic>> _subcollection(
    String caseId,
    String name,
  ) => _casesCollection.doc(caseId).collection(name);

  @override
  Future<List<SpecialistCase>> getCases() async {
    final snapshot = await _readCases();
    final cases = snapshot.docs
        .map((doc) => SpecialistCase.fromJson(doc.data(), documentId: doc.id))
        .toList();
    cases.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return cases;
  }

  @override
  Future<SpecialistCase?> getCaseById(String caseId) async {
    final doc = await _casesCollection.doc(caseId).get();
    if (!doc.exists) return null;
    final data = doc.data();
    if (data == null) return null;
    return SpecialistCase.fromJson(data, documentId: doc.id);
  }

  @override
  Future<SpecialistCase> saveCase(SpecialistCase item) async {
    final docRef = _casesCollection.doc(item.id);
    final existing = await docRef.get();
    if (!existing.exists) {
      await docRef.set(item.toFirestoreCreate(_specialistUid));
    } else {
      await docRef.update(item.toFirestoreUpdate(_specialistUid));
    }
    return item.copyWith(specialistUid: _specialistUid);
  }

  @override
  Future<void> deleteCase(String caseId) async {
    for (final sub in const [
      'notes',
      'sessions',
      'attempts',
      'assignments',
      'assessments',
    ]) {
      final snap = await _subcollection(caseId, sub).get();
      for (final d in snap.docs) {
        await d.reference.delete();
      }
    }
    await _casesCollection.doc(caseId).delete();
  }

  @override
  Future<List<TrainingSessionRecord>> getSessions({String? caseId}) async {
    final sessions = await _readCaseSubcollection(
      caseId: caseId,
      subcollectionName: 'sessions',
      fromJson: (data) => TrainingSessionRecord.fromJson(data),
    );
    sessions.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return sessions;
  }

  @override
  Future<TrainingSessionRecord> saveSession(
    TrainingSessionRecord session,
  ) async {
    final docRef = _subcollection(session.caseId, 'sessions').doc(session.id);
    await docRef.set({
      'id': session.id,
      'case_id': session.caseId,
      'specialist_uid': _specialistUid,
      'title': session.title,
      'target_phonemes': session.targetPhonemes,
      'notes': session.notes,
      'started_at': Timestamp.fromDate(session.startedAt),
      'completed_at': session.completedAt != null
          ? Timestamp.fromDate(session.completedAt!)
          : null,
    });
    await _touchCaseUpdatedAt(session.caseId);
    return session;
  }

  @override
  Future<List<PronunciationAttemptRecord>> getAttempts({
    String? caseId,
    String? sessionId,
  }) async {
    final attempts = await _readCaseSubcollection(
      caseId: caseId,
      subcollectionName: 'attempts',
      fromJson: (data) => PronunciationAttemptRecord.fromJson(data),
    );
    final filtered = sessionId == null
        ? attempts
        : attempts.where((a) => a.sessionId == sessionId).toList();
    filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return filtered;
  }

  @override
  Future<PronunciationAttemptRecord> recordAttempt(
    PronunciationAttemptRecord attempt,
  ) async {
    final docRef = _subcollection(attempt.caseId, 'attempts').doc(attempt.id);
    await docRef.set({
      'id': attempt.id,
      'case_id': attempt.caseId,
      'session_id': attempt.sessionId,
      'specialist_uid': _specialistUid,
      'word_id': attempt.wordId,
      'word_arabic': attempt.wordArabic,
      'target_phoneme': attempt.targetPhoneme,
      'recognized_transcript': attempt.recognizedTranscript,
      'score_indicator': attempt.scoreIndicator,
      'stars': attempt.stars,
      'error_type': attempt.errorType,
      'passed': attempt.passed,
      'timestamp': Timestamp.fromDate(attempt.timestamp),
    });
    await _touchCaseUpdatedAt(attempt.caseId);
    return attempt;
  }

  @override
  Future<List<SpecialistNoteEntry>> getNotes(String caseId) async {
    final snap = await _subcollection(caseId, 'notes').get();
    final notes = snap.docs
        .map((doc) => SpecialistNoteEntry.fromJson(doc.data()))
        .toList();
    notes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return notes;
  }

  @override
  Future<SpecialistNoteEntry> addNote(SpecialistNoteEntry note) async {
    final docRef = _subcollection(note.caseId, 'notes').doc(note.id);
    await docRef.set({
      'id': note.id,
      'case_id': note.caseId,
      'specialist_uid': _specialistUid,
      'content': note.content,
      'created_at': Timestamp.fromDate(note.createdAt),
    });
    await _touchCaseUpdatedAt(note.caseId);
    return note;
  }

  @override
  Future<SpecialistNoteEntry> updateNote(SpecialistNoteEntry note) async {
    final docRef = _subcollection(note.caseId, 'notes').doc(note.id);
    await docRef.update({'content': note.content});
    await _touchCaseUpdatedAt(note.caseId);
    return note;
  }

  @override
  Future<void> deleteNote(String caseId, String noteId) async {
    await _subcollection(caseId, 'notes').doc(noteId).delete();
    await _touchCaseUpdatedAt(caseId);
  }

  @override
  Future<List<SpecialistActivityAssignment>> getAssignments({
    String? caseId,
    String? childProfileId,
  }) async {
    final all = await _readCaseSubcollection(
      caseId: caseId,
      subcollectionName: 'assignments',
      fromJson: (data) => SpecialistActivityAssignment.fromJson(data),
    );
    final filtered = childProfileId == null
        ? all
        : all.where((a) => a.childProfileId == childProfileId).toList();
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return filtered;
  }

  @override
  Future<SpecialistActivityAssignment> saveAssignment(
    SpecialistActivityAssignment assignment,
  ) async {
    final docRef = _subcollection(
      assignment.caseId,
      'assignments',
    ).doc(assignment.id);
    await docRef.set({
      'id': assignment.id,
      'case_id': assignment.caseId,
      'specialist_uid': _specialistUid,
      'child_profile_id': assignment.childProfileId,
      'title': assignment.title,
      'target_phonemes': assignment.targetPhonemes,
      'difficulty_level': assignment.difficultyLevel,
      'assigned_region_id': assignment.assignedRegionId,
      'assigned_game_types': assignment.assignedGameTypes,
      'is_active': assignment.isActive,
      'created_at': Timestamp.fromDate(assignment.createdAt),
    });
    return assignment;
  }

  @override
  Future<void> deleteAssignment(String assignmentId) async {
    final casesSnap = await _casesCollection.get();
    for (final caseDoc in casesSnap.docs) {
      final ref = caseDoc.reference.collection('assignments').doc(assignmentId);
      final snap = await ref.get();
      if (snap.exists) {
        await ref.delete();
        return;
      }
    }
  }

  @override
  Future<List<AssessmentRecord>> getAssessments({String? caseId}) async {
    final list = await _readCaseSubcollection(
      caseId: caseId,
      subcollectionName: 'assessments',
      fromJson: (data) => AssessmentRecord.fromJson(data),
    );
    list.sort((a, b) => b.assessmentDate.compareTo(a.assessmentDate));
    return list;
  }

  @override
  Future<AssessmentRecord> saveAssessment(AssessmentRecord assessment) async {
    final docRef = _subcollection(
      assessment.caseId,
      'assessments',
    ).doc(assessment.id);
    final existing = await docRef.get();
    if (!existing.exists) {
      await docRef.set(assessment.toFirestoreCreate(_specialistUid));
    } else {
      await docRef.update(assessment.toFirestoreUpdate(_specialistUid));
    }
    await _touchCaseUpdatedAt(assessment.caseId);
    return assessment.copyWith(specialistUid: _specialistUid);
  }

  Future<List<T>> _readCaseSubcollection<T>({
    required String? caseId,
    required String subcollectionName,
    required T Function(Map<String, dynamic>) fromJson,
  }) async {
    if (caseId != null) {
      final snap = await _subcollection(caseId, subcollectionName).get();
      return snap.docs.map((d) => fromJson(d.data())).toList();
    }
    final casesSnap = await _readCases();
    final snapshots = await Future.wait(
      casesSnap.docs.map(
        (caseDoc) => caseDoc.reference.collection(subcollectionName).get(),
      ),
    );
    return [
      for (final snap in snapshots)
        for (final doc in snap.docs) fromJson(doc.data()),
    ];
  }

  Future<void> _touchCaseUpdatedAt(String caseId) async {
    final docRef = _casesCollection.doc(caseId);
    final snap = await docRef.get();
    if (!snap.exists) return;
    await docRef.update({'updated_at': FieldValue.serverTimestamp()});
  }
}
