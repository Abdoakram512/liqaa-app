import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ai/models/pronunciation_assessment.dart';
import '../../../../core/ai/models/vocabulary_word.dart';
import '../../data/models/specialist_models.dart';
import '../../data/repos/firestore_specialist_repository.dart';
import '../../data/repos/specialist_repository.dart';
import 'specialist_state.dart';

class SpecialistCubit extends Cubit<SpecialistState> {
  final SpecialistRepository _repository;
  final SpecialistLocalRepository? _localDraftStore;
  final int legacyLocalCasesCount;
  int _idCounter = 0;
  final Set<String> _inFlightAssessmentSaves = <String>{};

  /// Newest checkpoint that arrived while an earlier save of the same
  /// assessment was still in flight; it is written as soon as that save ends.
  final Map<String, AssessmentRecord> _queuedAssessmentSaves = {};

  SpecialistCubit(
    this._repository, {
    this.legacyLocalCasesCount = 0,
    SpecialistLocalRepository? localDraftStore,
  }) : _localDraftStore = localDraftStore,
       super(const SpecialistState());

  bool get isCloudSynced => _repository is FirestoreSpecialistRepository;

  String _generateId(String prefix) {
    _idCounter += 1;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  Future<void> loadWorkspace() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final results = await Future.wait([
        _repository.getCases(),
        _repository.getSessions(),
        _repository.getAttempts(),
        _repository.getAssignments(),
        _repository.getAssessments(),
      ]);
      final cases = results[0] as List<SpecialistCase>;
      final sessions = results[1] as List<TrainingSessionRecord>;
      final attempts = results[2] as List<PronunciationAttemptRecord>;
      final assignments = results[3] as List<SpecialistActivityAssignment>;
      final assessments = results[4] as List<AssessmentRecord>;

      // Fetch every case's notes concurrently instead of one round trip at a time.
      final notesPerCase = await Future.wait(
        cases.map((c) => _repository.getNotes(c.id)),
      );
      final Map<String, List<SpecialistNoteEntry>> notesMap = {
        for (int i = 0; i < cases.length; i++) cases[i].id: notesPerCase[i],
      };

      if (isClosed) return;
      emit(
        state.copyWith(
          isLoading: false,
          allCases: cases,
          allSessions: sessions,
          allAttempts: attempts,
          notesByCase: notesMap,
          allAssignments: assignments,
          allAssessments: assessments,
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'تعذّر تحميل بيانات الحالات: $e',
        ),
      );
    }
  }

  Future<SpecialistCase?> loadCaseById(String caseId) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final fetched = await _repository.getCaseById(caseId);
      if (fetched == null) {
        if (isClosed) return null;
        emit(
          state.copyWith(
            isLoading: false,
            allCases: state.allCases.where((c) => c.id != caseId).toList(),
          ),
        );
        return null;
      }

      final details = await Future.wait([
        _repository.getNotes(caseId),
        _repository.getSessions(caseId: caseId),
        _repository.getAttempts(caseId: caseId),
        _repository.getAssignments(caseId: caseId),
        _repository.getAssessments(caseId: caseId),
      ]);
      final notes = details[0] as List<SpecialistNoteEntry>;
      final sessions = details[1] as List<TrainingSessionRecord>;
      final attempts = details[2] as List<PronunciationAttemptRecord>;
      final assignments = details[3] as List<SpecialistActivityAssignment>;
      final remoteAssessments = details[4] as List<AssessmentRecord>;
      final drafts =
          await _localDraftStore?.getAssessmentDrafts(caseId: caseId) ??
          const <AssessmentRecord>[];
      final mergedById = <String, AssessmentRecord>{
        for (final a in remoteAssessments) a.id: a,
      };
      final syncMap = Map<String, AssessmentSyncState>.from(
        state.assessmentSyncStates,
      );
      for (final a in remoteAssessments) {
        syncMap.putIfAbsent(
          a.id,
          () => isCloudSynced
              ? AssessmentSyncState.cloudConfirmed
              : AssessmentSyncState.localOnly,
        );
      }
      for (final d in drafts) {
        final existing = mergedById[d.id];
        if (existing == null || d.updatedAt.isAfter(existing.updatedAt)) {
          mergedById[d.id] = d;
          syncMap[d.id] = AssessmentSyncState.localRetained;
        }
      }
      final assessments = mergedById.values.toList()
        ..sort((a, b) => b.assessmentDate.compareTo(a.assessmentDate));

      if (isClosed) return fetched;
      final updatedCases = [
        fetched,
        ...state.allCases.where((c) => c.id != caseId),
      ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final updatedNotes = Map<String, List<SpecialistNoteEntry>>.from(
        state.notesByCase,
      )..[caseId] = notes;
      final updatedSessions = [
        ...sessions,
        ...state.allSessions.where((s) => s.caseId != caseId),
      ];
      final updatedAttempts = [
        ...attempts,
        ...state.allAttempts.where((a) => a.caseId != caseId),
      ];
      final updatedAssignments = [
        ...assignments,
        ...state.allAssignments.where((a) => a.caseId != caseId),
      ];
      final updatedAssessments = [
        ...assessments,
        ...state.allAssessments.where((a) => a.caseId != caseId),
      ];

      emit(
        state.copyWith(
          isLoading: false,
          allCases: updatedCases,
          allSessions: updatedSessions,
          allAttempts: updatedAttempts,
          notesByCase: updatedNotes,
          allAssignments: updatedAssignments,
          allAssessments: updatedAssessments,
          assessmentSyncStates: syncMap,
        ),
      );
      return fetched;
    } catch (e) {
      if (isClosed) return null;
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'تعذّر تحميل بيانات الحالة: $e',
        ),
      );
      return null;
    }
  }

  void setSearchQuery(String query) {
    emit(state.copyWith(searchQuery: query));
  }

  void setStatusFilter(CaseStatus? status) {
    if (status == null) {
      emit(state.copyWith(clearStatusFilter: true));
    } else {
      emit(state.copyWith(statusFilter: status));
    }
  }

  Future<SpecialistCase> createCase({
    required String childName,
    int? ageYears,
    DateTime? birthDate,
    CaseGender? gender,
    CaseClassification? caseType,
    String? caseTypeDetail,
    String? guardianPhone,
    required List<String> targetPhonemes,
    String clinicalNotes = '',
    CaseStatus status = CaseStatus.active,
  }) async {
    final now = DateTime.now();
    final derivedAge = birthDate != null
        ? (ChronologicalAge.calculate(
                birthDate: birthDate,
                assessmentDate: now,
              )?.years ??
              0)
        : (ageYears ?? 0);
    final created = SpecialistCase(
      id: _generateId('case'),
      childName: childName.trim(),
      ageYears: derivedAge,
      birthDate: birthDate,
      gender: gender,
      caseType: caseType,
      caseTypeDetail: caseTypeDetail?.trim().isEmpty == true
          ? null
          : caseTypeDetail?.trim(),
      guardianPhone: guardianPhone?.trim().isEmpty == true
          ? null
          : guardianPhone?.trim(),
      targetPhonemes: targetPhonemes,
      clinicalNotes: clinicalNotes.trim(),
      status: status,
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _repository.saveCase(created);
      if (clinicalNotes.trim().isNotEmpty) {
        await _repository.addNote(
          SpecialistNoteEntry(
            id: _generateId('note'),
            caseId: created.id,
            content: clinicalNotes.trim(),
            createdAt: now,
          ),
        );
      }
      await loadWorkspace();
      return created;
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(errorMessage: 'تعذّر حفظ بيانات الحالة: $e'));
      }
      rethrow;
    }
  }

  Future<AssessmentRecord> createAssessment({
    required String caseId,
    required String caseName,
    required DateTime assessmentDate,
    DateTime? birthDate,
    ChronologicalAge? chronologicalAge,
    bool ageManuallyEdited = false,
    CaseGender? gender,
    CaseClassification? caseType,
    String? caseTypeDetail,
    String? respondentName,
    String? respondentAddress,
    int? relationshipDays,
    int? relationshipMonths,
    String? examinerName,
    String? examinerAddress,
  }) async {
    final now = DateTime.now();
    final computedAge = birthDate != null
        ? ChronologicalAge.calculate(
            birthDate: birthDate,
            assessmentDate: assessmentDate,
          )
        : null;
    if (birthDate != null && computedAge == null && !ageManuallyEdited) {
      throw ArgumentError(
        'تاريخ التقييم يجب أن يكون بعد أو مساوياً لتاريخ الميلاد',
      );
    }
    final effectiveAge = (ageManuallyEdited && chronologicalAge != null)
        ? chronologicalAge
        : (chronologicalAge ?? computedAge);
    final record = AssessmentRecord(
      id: _generateId('assess'),
      caseId: caseId,
      caseName: caseName.trim(),
      assessmentDate: assessmentDate,
      birthDate: birthDate,
      chronologicalAge: effectiveAge,
      ageManuallyEdited: ageManuallyEdited,
      gender: gender,
      caseType: caseType,
      caseTypeDetail: caseTypeDetail?.trim().isEmpty == true
          ? null
          : caseTypeDetail?.trim(),
      respondentName: respondentName?.trim().isEmpty == true
          ? null
          : respondentName?.trim(),
      respondentAddress: respondentAddress?.trim().isEmpty == true
          ? null
          : respondentAddress?.trim(),
      relationshipDays: relationshipDays,
      relationshipMonths: relationshipMonths,
      examinerName: examinerName?.trim().isEmpty == true
          ? null
          : examinerName?.trim(),
      examinerAddress: examinerAddress?.trim().isEmpty == true
          ? null
          : examinerAddress?.trim(),
      subscaleResults: SubscaleResultEntry.emptyDefaults(),
      compositeResult: const CompositePerformanceResult(),
      createdAt: now,
      updatedAt: now,
    );
    try {
      await _repository.saveAssessment(record);
      await loadCaseById(caseId);
      return record;
    } catch (e) {
      await _localDraftStore?.saveAssessmentDraft(record);
      if (!isClosed) {
        emit(
          state.copyWith(
            errorMessage: 'تعذّر حفظ استمارة التقييم: $e',
            assessmentSyncStates: {
              ...state.assessmentSyncStates,
              record.id: AssessmentSyncState.syncFailed,
            },
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> updateAssessment(AssessmentRecord updated) async {
    final age = (updated.ageManuallyEdited && updated.chronologicalAge != null)
        ? updated.chronologicalAge
        : (updated.birthDate != null
              ? ChronologicalAge.calculate(
                  birthDate: updated.birthDate!,
                  assessmentDate: updated.assessmentDate,
                )
              : updated.chronologicalAge);
    if (updated.birthDate != null &&
        age == null &&
        !updated.ageManuallyEdited) {
      throw ArgumentError(
        'تاريخ التقييم يجب أن يكون بعد أو مساوياً لتاريخ الميلاد',
      );
    }
    try {
      final saved = updated.copyWith(
        chronologicalAge: age,
        clearChronologicalAge:
            !updated.ageManuallyEdited &&
            updated.birthDate == null &&
            age == null,
        updatedAt: DateTime.now(),
      );
      await _repository.saveAssessment(saved);
      await _localDraftStore?.clearAssessmentDraft(saved.id);
      await loadCaseById(updated.caseId);
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(errorMessage: 'تعذّر تحديث استمارة التقييم: $e'));
      }
      rethrow;
    }
  }

  /// Crash-resilient checkpoint & final save with duplicate in-flight guard.
  Future<AssessmentSyncState> saveAssessmentProgress(
    AssessmentRecord assessment, {
    bool syncRemote = true,
  }) async {
    final stamped = assessment.copyWith(updatedAt: DateTime.now());
    await _localDraftStore?.saveAssessmentDraft(stamped);
    final retainedState = isCloudSynced
        ? AssessmentSyncState.localRetained
        : AssessmentSyncState.localOnly;

    if (!isClosed) {
      emit(
        state.copyWith(
          allAssessments: [
            stamped,
            ...state.allAssessments.where((a) => a.id != stamped.id),
          ],
          assessmentSyncStates: {
            ...state.assessmentSyncStates,
            stamped.id: retainedState,
          },
        ),
      );
    }

    if (!syncRemote) return retainedState;
    if (_inFlightAssessmentSaves.contains(stamped.id)) {
      _queuedAssessmentSaves[stamped.id] = stamped;
      return retainedState;
    }
    _inFlightAssessmentSaves.add(stamped.id);
    try {
      var pending = stamped;
      while (true) {
        await _repository.saveAssessment(pending);
        var next = _queuedAssessmentSaves.remove(stamped.id);
        if (next == null) {
          await _localDraftStore?.clearAssessmentDraft(stamped.id);
          next = _queuedAssessmentSaves.remove(stamped.id);
          if (next == null) break;
        }
        pending = next;
      }
      final doneState = isCloudSynced
          ? AssessmentSyncState.cloudConfirmed
          : AssessmentSyncState.localOnly;
      if (!isClosed) {
        emit(
          state.copyWith(
            assessmentSyncStates: {
              ...state.assessmentSyncStates,
              stamped.id: doneState,
            },
          ),
        );
      }
      return doneState;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            assessmentSyncStates: {
              ...state.assessmentSyncStates,
              stamped.id: AssessmentSyncState.syncFailed,
            },
          ),
        );
      }
      return AssessmentSyncState.syncFailed;
    } finally {
      _inFlightAssessmentSaves.remove(stamped.id);
      _queuedAssessmentSaves.remove(stamped.id);
    }
  }

  Future<void> updateCase(SpecialistCase updated) async {
    try {
      await _repository.saveCase(updated.copyWith(updatedAt: DateTime.now()));
      await loadWorkspace();
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(errorMessage: 'تعذّر تحديث بيانات الحالة: $e'));
      }
      rethrow;
    }
  }

  Future<void> deleteCase(String caseId) async {
    await _repository.deleteCase(caseId);
    await loadWorkspace();
  }

  Future<void> addCaseNote({
    required String caseId,
    required String content,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    await _repository.addNote(
      SpecialistNoteEntry(
        id: _generateId('note'),
        caseId: caseId,
        content: trimmed,
        createdAt: DateTime.now(),
      ),
    );
    await loadWorkspace();
  }

  Future<void> updateCaseNote({
    required SpecialistNoteEntry note,
    required String content,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    await _repository.updateNote(
      SpecialistNoteEntry(
        id: note.id,
        caseId: note.caseId,
        content: trimmed,
        createdAt: note.createdAt,
      ),
    );
    await loadWorkspace();
  }

  Future<void> deleteCaseNote({
    required String caseId,
    required String noteId,
  }) async {
    await _repository.deleteNote(caseId, noteId);
    await loadWorkspace();
  }

  Future<void> completeSession({
    required String caseId,
    required String sessionId,
  }) async {
    final existing = state
        .sessionsForCase(caseId)
        .where((s) => s.id == sessionId)
        .firstOrNull;
    if (existing == null || existing.completedAt != null) return;
    await _repository.saveSession(
      existing.copyWith(completedAt: DateTime.now()),
    );
    await loadWorkspace();
  }

  Future<TrainingSessionRecord> startGuidedSession({
    required String caseId,
    String? customTitle,
    List<String>? targetPhonemes,
    String notes = '',
  }) async {
    final targetCase =
        state.caseById(caseId) ?? await _repository.getCaseById(caseId);
    final phonemes = targetPhonemes ?? targetCase?.targetPhonemes ?? const [];
    final existingCount = state.sessionsForCase(caseId).length;

    final session = TrainingSessionRecord(
      id: _generateId('session'),
      caseId: caseId,
      title: customTitle?.trim().isNotEmpty == true
          ? customTitle!.trim()
          : 'جلسة تدريب #${existingCount + 1}',
      targetPhonemes: phonemes,
      notes: notes.trim(),
      startedAt: DateTime.now(),
    );
    await _repository.saveSession(session);
    await loadWorkspace();
    return session;
  }

  /// Records a genuine speech evaluation into the active case & session history.
  ///
  /// Excludes system/hardware failures and withholds numeric scores on
  /// silence/noise/uncertain audio so progress charts never display fake data.
  Future<void> recordEvaluatedAttempt({
    required String caseId,
    required String sessionId,
    required VocabularyWord word,
    required PronunciationAssessment assessment,
  }) async {
    if (assessment.errorType.isSystemFailure) return;

    final bool hasValidScoreIndicator = !const {
      AssessmentErrorType.noSpeech,
      AssessmentErrorType.poorAudioQuality,
      AssessmentErrorType.uncertain,
      AssessmentErrorType.unrecognized,
    }.contains(assessment.errorType);

    final record = PronunciationAttemptRecord(
      id: _generateId('attempt'),
      caseId: caseId,
      sessionId: sessionId,
      wordId: word.id,
      wordArabic: word.wordArabic,
      targetPhoneme: word.targetPhoneme,
      recognizedTranscript: assessment.recognizedTranscript,
      scoreIndicator: hasValidScoreIndicator ? assessment.overallScore : null,
      stars: assessment.passed ? assessment.stars : 0,
      errorType: assessment.errorType.name,
      passed:
          assessment.passed &&
          assessment.errorType == AssessmentErrorType.correct,
      timestamp: DateTime.now(),
    );

    await _repository.recordAttempt(record);
    await loadWorkspace();
  }

  Future<SpecialistActivityAssignment> assignPersonalizedAdventure({
    required String caseId,
    String childProfileId = 'profile_default',
    required String title,
    required List<String> targetPhonemes,
    int difficultyLevel = 1,
    String assignedRegionId = 'sound_garden',
    List<String> assignedGameTypes = const [
      'discover_word',
      'hear_difference',
      'listen_and_choose',
      'repeat_after_yasser',
      'name_the_picture',
    ],
  }) async {
    final assignment = SpecialistActivityAssignment(
      id: _generateId('assign'),
      caseId: caseId,
      childProfileId: childProfileId,
      title: title.trim().isEmpty ? 'مسار تدريب مخصص' : title.trim(),
      targetPhonemes: targetPhonemes,
      difficultyLevel: difficultyLevel,
      assignedRegionId: assignedRegionId,
      assignedGameTypes: assignedGameTypes,
      isActive: true,
      createdAt: DateTime.now(),
    );
    await _repository.saveAssignment(assignment);
    await loadWorkspace();
    return assignment;
  }

  Future<void> removeAssignment(String assignmentId) async {
    await _repository.deleteAssignment(assignmentId);
    await loadWorkspace();
  }
}
