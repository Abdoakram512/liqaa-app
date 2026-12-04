import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

DateTime _parseDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  return fallback ?? DateTime.now();
}

DateTime? _parseOptionalDateTime(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

enum CaseStatus {
  active,
  followUp,
  completed,
  archived;

  String get arabicLabel => switch (this) {
    CaseStatus.active => 'نشطة',
    CaseStatus.followUp => 'متابعة',
    CaseStatus.completed => 'مكتملة',
    CaseStatus.archived => 'مؤرشفة',
  };
}

enum CaseGender {
  male,
  female;

  String get arabicLabel => switch (this) {
    CaseGender.male => 'ذكر',
    CaseGender.female => 'أنثى',
  };
}

enum AssessmentCompletionStatus {
  inProgress,
  completed;

  String get arabicLabel => switch (this) {
    AssessmentCompletionStatus.inProgress => 'قيد التنفيذ (غير مكتمل)',
    AssessmentCompletionStatus.completed => 'مكتمل',
  };
}

enum AssessmentSyncState {
  localOnly,
  localRetained,
  cloudConfirmed,
  syncFailed;

  String get arabicLabel => switch (this) {
    AssessmentSyncState.localOnly => 'محفوظ محليًا',
    AssessmentSyncState.localRetained => 'محفوظ محليًا بانتظار المزامنة',
    AssessmentSyncState.cloudConfirmed => 'تم الحفظ في السحابة',
    AssessmentSyncState.syncFailed => 'محفوظ محليًا (تعذرت المزامنة)',
  };
}

class SubscaleItemResponse extends Equatable {
  final String itemId;
  final String dimensionId;
  final bool isTraining;
  final String? selectedChoice;
  final int? examinerScore;
  final String? acousticSummary;
  final bool isTechnicalRetry;
  final String? notes;
  final DateTime updatedAt;
  final int? aiEvaluatedScore;
  final double? aiConfidence;
  final String? aiRationaleAr;
  final bool specialistOverridden;

  const SubscaleItemResponse({
    required this.itemId,
    required this.dimensionId,
    this.isTraining = false,
    this.selectedChoice,
    this.examinerScore,
    this.acousticSummary,
    this.isTechnicalRetry = false,
    this.notes,
    required this.updatedAt,
    this.aiEvaluatedScore,
    this.aiConfidence,
    this.aiRationaleAr,
    this.specialistOverridden = false,
  });

  bool get isConfirmedScored =>
      !isTraining &&
      !isTechnicalRetry &&
      (examinerScore == 0 || examinerScore == 1);

  Map<String, dynamic> toJson() => {
    'item_id': itemId,
    'dimension_id': dimensionId,
    'is_training': isTraining,
    'selected_choice': selectedChoice,
    'examiner_score': examinerScore,
    'acoustic_summary': acousticSummary,
    'is_technical_retry': isTechnicalRetry,
    'notes': notes,
    'updated_at': updatedAt.toIso8601String(),
    if (aiEvaluatedScore != null) 'ai_evaluated_score': aiEvaluatedScore,
    if (aiConfidence != null) 'ai_confidence': aiConfidence,
    if (aiRationaleAr != null) 'ai_rationale_ar': aiRationaleAr,
    if (specialistOverridden) 'specialist_overridden': specialistOverridden,
  };

  factory SubscaleItemResponse.fromJson(Map<String, dynamic> json) {
    return SubscaleItemResponse(
      itemId: json['item_id'] as String? ?? '',
      dimensionId: json['dimension_id'] as String? ?? '',
      isTraining: json['is_training'] as bool? ?? false,
      selectedChoice: json['selected_choice'] as String?,
      examinerScore: (json['examiner_score'] as num?)?.toInt(),
      acousticSummary: json['acoustic_summary'] as String?,
      isTechnicalRetry: json['is_technical_retry'] as bool? ?? false,
      notes: json['notes'] as String?,
      updatedAt: _parseDateTime(json['updated_at']),
      aiEvaluatedScore: (json['ai_evaluated_score'] as num?)?.toInt(),
      aiConfidence: (json['ai_confidence'] as num?)?.toDouble(),
      aiRationaleAr: json['ai_rationale_ar'] as String?,
      specialistOverridden: json['specialist_overridden'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [
    itemId,
    dimensionId,
    isTraining,
    selectedChoice,
    examinerScore,
    acousticSummary,
    isTechnicalRetry,
    notes,
    updatedAt,
    aiEvaluatedScore,
    aiConfidence,
    aiRationaleAr,
    specialistOverridden,
  ];
}

enum CaseClassification {
  normal,
  withDisability;

  String get arabicLabel => switch (this) {
    CaseClassification.normal => 'عادي',
    CaseClassification.withDisability => 'ذو إعاقة',
  };
}

/// Calendar-based chronological age components (`يوم / شهر / سنة`).
class ChronologicalAge extends Equatable {
  final int years;
  final int months;
  final int days;

  const ChronologicalAge({
    required this.years,
    required this.months,
    required this.days,
  });

  String get formattedArabic => '$years سنة • $months شهر • $days يوم';

  /// Calculates calendar chronological age from [birthDate] to [assessmentDate]
  /// using Gregorian calendar month/day stepping (no approximate /365 or /30).
  /// Returns `null` if [assessmentDate] precedes [birthDate].
  static ChronologicalAge? calculate({
    required DateTime birthDate,
    required DateTime assessmentDate,
  }) {
    final birth = DateTime.utc(birthDate.year, birthDate.month, birthDate.day);
    final assess = DateTime.utc(
      assessmentDate.year,
      assessmentDate.month,
      assessmentDate.day,
    );
    if (assess.isBefore(birth)) return null;

    var monthsTotal =
        (assess.year - birth.year) * 12 + (assess.month - birth.month);
    var anchor = _addCalendarMonths(birth, monthsTotal);
    if (anchor.isAfter(assess)) {
      monthsTotal -= 1;
      anchor = _addCalendarMonths(birth, monthsTotal);
    }
    final years = monthsTotal ~/ 12;
    final months = monthsTotal % 12;
    final days = assess.difference(anchor).inDays;
    return ChronologicalAge(years: years, months: months, days: days);
  }

  static DateTime _addCalendarMonths(DateTime base, int monthsToAdd) {
    final total = (base.year * 12 + (base.month - 1)) + monthsToAdd;
    final targetYear = total ~/ 12;
    final targetMonth = (total % 12) + 1;
    final maxDay = DateTime.utc(targetYear, targetMonth + 1, 0).day;
    final targetDay = base.day <= maxDay ? base.day : maxDay;
    return DateTime.utc(targetYear, targetMonth, targetDay);
  }

  Map<String, dynamic> toJson() => {
    'years': years,
    'months': months,
    'days': days,
  };

  factory ChronologicalAge.fromJson(Map<String, dynamic> json) {
    return ChronologicalAge(
      years: (json['years'] as num?)?.toInt() ?? 0,
      months: (json['months'] as num?)?.toInt() ?? 0,
      days: (json['days'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => [years, months, days];
}

class SpecialistCase extends Equatable {
  final String id;
  final String? specialistUid;
  final String childName;
  final int ageYears;
  final DateTime? birthDate;
  final CaseGender? gender;
  final CaseClassification? caseType;
  final String? caseTypeDetail;
  final String? guardianPhone;
  final List<String> targetPhonemes;
  final String clinicalNotes;
  final CaseStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SpecialistCase({
    required this.id,
    this.specialistUid,
    required this.childName,
    required this.ageYears,
    this.birthDate,
    this.gender,
    this.caseType,
    this.caseTypeDetail,
    this.guardianPhone,
    required this.targetPhonemes,
    this.clinicalNotes = '',
    this.status = CaseStatus.active,
    required this.createdAt,
    required this.updatedAt,
  });

  SpecialistCase copyWith({
    String? specialistUid,
    String? childName,
    int? ageYears,
    DateTime? birthDate,
    bool clearBirthDate = false,
    CaseGender? gender,
    bool clearGender = false,
    CaseClassification? caseType,
    bool clearCaseType = false,
    String? caseTypeDetail,
    bool clearCaseTypeDetail = false,
    String? guardianPhone,
    List<String>? targetPhonemes,
    String? clinicalNotes,
    CaseStatus? status,
    DateTime? updatedAt,
  }) {
    return SpecialistCase(
      id: id,
      specialistUid: specialistUid ?? this.specialistUid,
      childName: childName ?? this.childName,
      ageYears: ageYears ?? this.ageYears,
      birthDate: clearBirthDate ? null : (birthDate ?? this.birthDate),
      gender: clearGender ? null : (gender ?? this.gender),
      caseType: clearCaseType ? null : (caseType ?? this.caseType),
      caseTypeDetail: clearCaseTypeDetail
          ? null
          : (caseTypeDetail ?? this.caseTypeDetail),
      guardianPhone: guardianPhone ?? this.guardianPhone,
      targetPhonemes: targetPhonemes ?? this.targetPhonemes,
      clinicalNotes: clinicalNotes ?? this.clinicalNotes,
      status: status ?? this.status,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    if (specialistUid != null) 'specialist_uid': specialistUid,
    'child_name': childName,
    'age_years': ageYears,
    if (birthDate != null) 'birth_date': birthDate!.toIso8601String(),
    if (gender != null) 'gender': gender!.name,
    if (caseType != null) 'case_type': caseType!.name,
    if (caseTypeDetail != null) 'case_type_detail': caseTypeDetail,
    'guardian_phone': guardianPhone,
    'target_phonemes': targetPhonemes,
    'clinical_notes': clinicalNotes,
    'status': status.name,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  Map<String, dynamic> toFirestoreCreate(String ownerUid) => {
    'id': id,
    'specialist_uid': ownerUid,
    'child_name': childName,
    'age_years': ageYears,
    'birth_date': birthDate != null ? Timestamp.fromDate(birthDate!) : null,
    'gender': gender?.name,
    'case_type': caseType?.name,
    'case_type_detail': caseTypeDetail,
    'guardian_phone': guardianPhone,
    'target_phonemes': targetPhonemes,
    'clinical_notes': clinicalNotes,
    'status': status.name,
    'created_at': FieldValue.serverTimestamp(),
    'updated_at': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toFirestoreUpdate(String ownerUid) => {
    'id': id,
    'specialist_uid': ownerUid,
    'child_name': childName,
    'age_years': ageYears,
    'birth_date': birthDate != null ? Timestamp.fromDate(birthDate!) : null,
    'gender': gender?.name,
    'case_type': caseType?.name,
    'case_type_detail': caseTypeDetail,
    'guardian_phone': guardianPhone,
    'target_phonemes': targetPhonemes,
    'clinical_notes': clinicalNotes,
    'status': status.name,
    'updated_at': FieldValue.serverTimestamp(),
  };

  factory SpecialistCase.fromJson(
    Map<String, dynamic> json, {
    String? documentId,
  }) {
    final statusName = json['status'] as String? ?? CaseStatus.active.name;
    final parsedStatus = CaseStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => CaseStatus.active,
    );
    final genderName = json['gender'] as String?;
    final parsedGender = genderName == null
        ? null
        : CaseGender.values.where((g) => g.name == genderName).firstOrNull;
    final typeName = json['case_type'] as String?;
    final parsedType = typeName == null
        ? null
        : CaseClassification.values
              .where((t) => t.name == typeName)
              .firstOrNull;

    final created = _parseDateTime(json['created_at']);
    final updated = _parseDateTime(json['updated_at'], fallback: created);

    return SpecialistCase(
      id: (json['id'] as String?)?.isNotEmpty == true
          ? json['id'] as String
          : (documentId ?? ''),
      specialistUid: json['specialist_uid'] as String?,
      childName: json['child_name'] as String? ?? '',
      ageYears: (json['age_years'] as num?)?.toInt() ?? 0,
      birthDate: _parseOptionalDateTime(json['birth_date']),
      gender: parsedGender,
      caseType: parsedType,
      caseTypeDetail: json['case_type_detail'] as String?,
      guardianPhone: json['guardian_phone'] as String?,
      targetPhonemes: List<String>.from(
        (json['target_phonemes'] as List<dynamic>?) ?? const <String>[],
      ),
      clinicalNotes: json['clinical_notes'] as String? ?? '',
      status: parsedStatus,
      createdAt: created,
      updatedAt: updated,
    );
  }

  @override
  List<Object?> get props => [
    id,
    specialistUid,
    childName,
    ageYears,
    birthDate,
    gender,
    caseType,
    caseTypeDetail,
    guardianPhone,
    targetPhonemes,
    clinicalNotes,
    status,
    createdAt,
    updatedAt,
  ];
}

class SpecialistNoteEntry extends Equatable {
  final String id;
  final String caseId;
  final String content;
  final DateTime createdAt;

  const SpecialistNoteEntry({
    required this.id,
    required this.caseId,
    required this.content,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'case_id': caseId,
    'content': content,
    'created_at': createdAt.toIso8601String(),
  };

  factory SpecialistNoteEntry.fromJson(Map<String, dynamic> json) {
    return SpecialistNoteEntry(
      id: json['id'] as String? ?? '',
      caseId: json['case_id'] as String? ?? '',
      content: json['content'] as String? ?? '',
      createdAt: _parseDateTime(json['created_at']),
    );
  }

  @override
  List<Object?> get props => [id, caseId, content, createdAt];
}

class TrainingSessionRecord extends Equatable {
  final String id;
  final String caseId;
  final String title;
  final List<String> targetPhonemes;
  final String notes;
  final DateTime startedAt;
  final DateTime? completedAt;

  const TrainingSessionRecord({
    required this.id,
    required this.caseId,
    required this.title,
    required this.targetPhonemes,
    this.notes = '',
    required this.startedAt,
    this.completedAt,
  });

  TrainingSessionRecord copyWith({String? notes, DateTime? completedAt}) {
    return TrainingSessionRecord(
      id: id,
      caseId: caseId,
      title: title,
      targetPhonemes: targetPhonemes,
      notes: notes ?? this.notes,
      startedAt: startedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'case_id': caseId,
    'title': title,
    'target_phonemes': targetPhonemes,
    'notes': notes,
    'started_at': startedAt.toIso8601String(),
    'completed_at': completedAt?.toIso8601String(),
  };

  factory TrainingSessionRecord.fromJson(Map<String, dynamic> json) {
    return TrainingSessionRecord(
      id: json['id'] as String? ?? '',
      caseId: json['case_id'] as String? ?? '',
      title: json['title'] as String? ?? 'جلسة تدريب نطق',
      targetPhonemes: List<String>.from(
        (json['target_phonemes'] as List<dynamic>?) ?? const <String>[],
      ),
      notes: json['notes'] as String? ?? '',
      startedAt: _parseDateTime(json['started_at']),
      completedAt: _parseOptionalDateTime(json['completed_at']),
    );
  }

  @override
  List<Object?> get props => [
    id,
    caseId,
    title,
    targetPhonemes,
    notes,
    startedAt,
    completedAt,
  ];
}

/// Real recorded speech attempt linked to a [SpecialistCase] and [TrainingSessionRecord].
///
/// Note: [scoreIndicator] represents the automated acoustic alignment indicator
/// (0..100) for educational tracking, NOT a clinical medical diagnosis.
class PronunciationAttemptRecord extends Equatable {
  final String id;
  final String caseId;
  final String sessionId;
  final String wordId;
  final String wordArabic;
  final String targetPhoneme;
  final String recognizedTranscript;
  final double? scoreIndicator;
  final int stars;
  final String errorType;
  final bool passed;
  final DateTime timestamp;

  const PronunciationAttemptRecord({
    required this.id,
    required this.caseId,
    required this.sessionId,
    required this.wordId,
    required this.wordArabic,
    required this.targetPhoneme,
    required this.recognizedTranscript,
    required this.scoreIndicator,
    required this.stars,
    required this.errorType,
    required this.passed,
    required this.timestamp,
  });

  String get arabicOutcomeLabel => switch (errorType) {
    'correct' => 'مطابق للهدف',
    'substitution' => 'إبدال صوتي',
    'deletion' => 'حذف صوتي',
    'insertion' => 'إضافة صوت',
    'distortion' => 'عدم وضوح مخارج',
    'noSpeech' => 'لم يُلتقط كلام',
    'poorAudioQuality' => 'ضوضاء محيطة',
    'unrelatedWord' => 'كلمة مختلفة',
    'uncertain' => 'استدلال غير مؤكد',
    _ => 'محاولة غير مكتملة',
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'case_id': caseId,
    'session_id': sessionId,
    'word_id': wordId,
    'word_arabic': wordArabic,
    'target_phoneme': targetPhoneme,
    'recognized_transcript': recognizedTranscript,
    'score_indicator': scoreIndicator,
    'stars': stars,
    'error_type': errorType,
    'passed': passed,
    'timestamp': timestamp.toIso8601String(),
  };

  factory PronunciationAttemptRecord.fromJson(Map<String, dynamic> json) {
    return PronunciationAttemptRecord(
      id: json['id'] as String? ?? '',
      caseId: json['case_id'] as String? ?? '',
      sessionId: json['session_id'] as String? ?? '',
      wordId: json['word_id'] as String? ?? '',
      wordArabic: json['word_arabic'] as String? ?? '',
      targetPhoneme: json['target_phoneme'] as String? ?? '',
      recognizedTranscript: json['recognized_transcript'] as String? ?? '',
      scoreIndicator: (json['score_indicator'] as num?)?.toDouble(),
      stars: json['stars'] as int? ?? 0,
      errorType: json['error_type'] as String? ?? 'unrecognized',
      passed: json['passed'] as bool? ?? false,
      timestamp: _parseDateTime(json['timestamp']),
    );
  }

  @override
  List<Object?> get props => [
    id,
    caseId,
    sessionId,
    wordId,
    wordArabic,
    targetPhoneme,
    scoreIndicator,
    stars,
    errorType,
    passed,
    timestamp,
  ];
}

/// Real computed progress metrics derived strictly from recorded attempts.
class CaseProgressSummary extends Equatable {
  final int totalSessions;
  final int totalAttempts;
  final int scoredAttemptsCount;
  final int passedAttemptsCount;
  final double? averageScoreIndicator;
  final List<PronunciationAttemptRecord> scoredTrajectory;

  const CaseProgressSummary({
    required this.totalSessions,
    required this.totalAttempts,
    required this.scoredAttemptsCount,
    required this.passedAttemptsCount,
    required this.averageScoreIndicator,
    required this.scoredTrajectory,
  });

  factory CaseProgressSummary.compute({
    required List<TrainingSessionRecord> sessions,
    required List<PronunciationAttemptRecord> attempts,
  }) {
    final chronological = List<PronunciationAttemptRecord>.from(attempts)
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    final scored = chronological
        .where((a) => a.scoreIndicator != null)
        .toList();
    final passed = chronological.where((a) => a.passed).length;

    double? avg;
    if (scored.isNotEmpty) {
      final sum = scored.fold<double>(0.0, (acc, a) => acc + a.scoreIndicator!);
      avg = sum / scored.length;
    }

    return CaseProgressSummary(
      totalSessions: sessions.length,
      totalAttempts: attempts.length,
      scoredAttemptsCount: scored.length,
      passedAttemptsCount: passed,
      averageScoreIndicator: avg,
      scoredTrajectory: scored,
    );
  }

  @override
  List<Object?> get props => [
    totalSessions,
    totalAttempts,
    scoredAttemptsCount,
    passedAttemptsCount,
    averageScoreIndicator,
    scoredTrajectory,
  ];
}

/// Specialist-authored learning path assignment linked to a child profile.
class SpecialistActivityAssignment extends Equatable {
  final String id;
  final String caseId;
  final String childProfileId;
  final String title;
  final List<String> targetPhonemes;
  final int difficultyLevel;
  final String assignedRegionId;
  final List<String> assignedGameTypes;
  final bool isActive;
  final DateTime createdAt;

  const SpecialistActivityAssignment({
    required this.id,
    required this.caseId,
    this.childProfileId = 'profile_default',
    required this.title,
    required this.targetPhonemes,
    this.difficultyLevel = 1,
    this.assignedRegionId = 'sound_garden',
    this.assignedGameTypes = const [
      'discover_word',
      'listen_and_choose',
      'name_the_picture',
    ],
    this.isActive = true,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'case_id': caseId,
    'child_profile_id': childProfileId,
    'title': title,
    'target_phonemes': targetPhonemes,
    'difficulty_level': difficultyLevel,
    'assigned_region_id': assignedRegionId,
    'assigned_game_types': assignedGameTypes,
    'is_active': isActive,
    'created_at': createdAt.toIso8601String(),
  };

  factory SpecialistActivityAssignment.fromJson(Map<String, dynamic> json) {
    return SpecialistActivityAssignment(
      id: json['id'] as String? ?? '',
      caseId: json['case_id'] as String? ?? '',
      childProfileId: json['child_profile_id'] as String? ?? 'profile_default',
      title: json['title'] as String? ?? 'مسار تدريب مخصص',
      targetPhonemes: List<String>.from(
        (json['target_phonemes'] as List<dynamic>?) ?? const <String>[],
      ),
      difficultyLevel: (json['difficulty_level'] as num?)?.toInt() ?? 1,
      assignedRegionId: json['assigned_region_id'] as String? ?? 'sound_garden',
      assignedGameTypes: List<String>.from(
        (json['assigned_game_types'] as List<dynamic>?) ??
            const ['discover_word', 'listen_and_choose', 'name_the_picture'],
      ),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(json['created_at']),
    );
  }

  @override
  List<Object?> get props => [
    id,
    caseId,
    childProfileId,
    title,
    targetPhonemes,
    difficultyLevel,
    assignedRegionId,
    assignedGameTypes,
    isActive,
    createdAt,
  ];
}

enum PhonologicalSubscaleKey {
  wordRecognition(1, 'word_recognition', 'تعرف الكلمة وتمييز الأصوات'),
  syllableAwareness(2, 'syllable_awareness', 'الوعي بالمقاطع'),
  rhymeAlliteration(3, 'rhyme_alliteration', 'الوعي بالسجع والجناس'),
  phonemicAwareness(4, 'phonemic_awareness', 'الوعي الفونيمي');

  final int number;
  final String storageKey;
  final String arabicTitle;

  const PhonologicalSubscaleKey(this.number, this.storageKey, this.arabicTitle);
}

/// Row model for Section 1 (`القسم الأول: أداء الطفل على المقاييس الفرعية`).
///
/// Unavailable or uncompleted scores remain `null` and are never converted to `0`.
class SubscaleResultEntry extends Equatable {
  final PhonologicalSubscaleKey subscale;
  final int? rawScore;
  final String? percentileRank;
  final int? tScore;
  final int? weightedScore;

  const SubscaleResultEntry({
    required this.subscale,
    this.rawScore,
    this.percentileRank,
    this.tScore,
    this.weightedScore,
  });

  bool get hasAnyScore =>
      rawScore != null ||
      (percentileRank != null && percentileRank!.isNotEmpty) ||
      tScore != null ||
      weightedScore != null;

  static List<SubscaleResultEntry> emptyDefaults() => [
    for (final key in PhonologicalSubscaleKey.values)
      SubscaleResultEntry(subscale: key),
  ];

  Map<String, dynamic> toJson() => {
    'subscale_key': subscale.storageKey,
    'raw_score': rawScore,
    'percentile_rank': percentileRank,
    't_score': tScore,
    'weighted_score': weightedScore,
  };

  factory SubscaleResultEntry.fromJson(Map<String, dynamic> json) {
    final keyStr = json['subscale_key'] as String? ?? '';
    final matched = PhonologicalSubscaleKey.values.firstWhere(
      (k) => k.storageKey == keyStr,
      orElse: () => PhonologicalSubscaleKey.wordRecognition,
    );
    return SubscaleResultEntry(
      subscale: matched,
      rawScore: (json['raw_score'] as num?)?.toInt(),
      percentileRank: json['percentile_rank'] as String?,
      tScore: (json['t_score'] as num?)?.toInt(),
      weightedScore: (json['weighted_score'] as num?)?.toInt(),
    );
  }

  @override
  List<Object?> get props => [
    subscale,
    rawScore,
    percentileRank,
    tScore,
    weightedScore,
  ];
}

/// Section 2 (`القسم الثاني: الأداء المركب`) values.
///
/// Uncomputed values remain `null`; no derived composite calculation is assumed.
class CompositePerformanceResult extends Equatable {
  final Map<String, int?> subscaleWeightedScores;
  final int? sumWeightedScores;
  final String? percentileRank;
  final int? compositeAwarenessIndex;
  final String? masteryLevel;

  const CompositePerformanceResult({
    this.subscaleWeightedScores = const {},
    this.sumWeightedScores,
    this.percentileRank,
    this.compositeAwarenessIndex,
    this.masteryLevel,
  });

  bool get hasValidCompositeIndicator => compositeAwarenessIndex != null;

  Map<String, dynamic> toJson() => {
    'subscale_weighted_scores': {
      for (final k in PhonologicalSubscaleKey.values)
        k.storageKey: subscaleWeightedScores[k.storageKey],
    },
    'sum_weighted_scores': sumWeightedScores,
    'percentile_rank': percentileRank,
    'composite_awareness_index': compositeAwarenessIndex,
    'mastery_level': masteryLevel,
  };

  factory CompositePerformanceResult.fromJson(Map<String, dynamic> json) {
    final rawMap =
        json['subscale_weighted_scores'] as Map<String, dynamic>? ?? const {};
    return CompositePerformanceResult(
      subscaleWeightedScores: {
        for (final k in PhonologicalSubscaleKey.values)
          k.storageKey: (rawMap[k.storageKey] as num?)?.toInt(),
      },
      sumWeightedScores: (json['sum_weighted_scores'] as num?)?.toInt(),
      percentileRank: json['percentile_rank'] as String?,
      compositeAwarenessIndex: (json['composite_awareness_index'] as num?)
          ?.toInt(),
      masteryLevel: json['mastery_level'] as String?,
    );
  }

  @override
  List<Object?> get props => [
    subscaleWeightedScores,
    sumWeightedScores,
    percentileRank,
    compositeAwarenessIndex,
    masteryLevel,
  ];
}

class AwarenessInterpretationBand extends Equatable {
  final String indexRangeLabel;
  final String levelLabel;
  final String description;

  const AwarenessInterpretationBand({
    required this.indexRangeLabel,
    required this.levelLabel,
    required this.description,
  });

  @override
  List<Object?> get props => [indexRangeLabel, levelLabel, description];
}

/// Original Section 3 (`القسم الثالث: الدليل الإرشادي لتفسير الدرجات`).
const List<AwarenessInterpretationBand> kAwarenessInterpretationGuide = [
  AwarenessInterpretationBand(
    indexRangeLabel: 'أقل من 98',
    levelLabel: 'المستوى الأول (منخفض)',
    description: 'يتطلب دعمًا كبيرًا للغاية',
  ),
  AwarenessInterpretationBand(
    indexRangeLabel: '98- 110',
    levelLabel: 'المستوى الثاني (متوسط/ عادي)',
    description: 'يتطلب دعمًا أقل',
  ),
  AwarenessInterpretationBand(
    indexRangeLabel: '111 فأكثر',
    levelLabel: 'المستوى الثالث (مرتفع)',
    description: 'يتطلب حد أدنى من الدعم',
  ),
];

/// Evaluates the original interpretation band ONLY for a valid composite
/// awareness indicator (`مؤشر مستوى الوعي/ الدرجة المركبة`).
/// Returns `null` when [compositeAwarenessIndex] is `null`.
AwarenessInterpretationBand? interpretCompositeAwarenessIndex(
  int? compositeAwarenessIndex,
) {
  if (compositeAwarenessIndex == null) return null;
  if (compositeAwarenessIndex < 98) return kAwarenessInterpretationGuide[0];
  if (compositeAwarenessIndex <= 110) return kAwarenessInterpretationGuide[1];
  return kAwarenessInterpretationGuide[2];
}

/// Separate per-evaluation assessment record preserving intake metadata
/// as recorded at the time of that specific evaluation alongside result tables.
class AssessmentRecord extends Equatable {
  final String id;
  final String caseId;
  final String? specialistUid;
  final String caseName;
  final DateTime assessmentDate;
  final DateTime? birthDate;
  final ChronologicalAge? chronologicalAge;
  final CaseGender? gender;
  final CaseClassification? caseType;
  final String? caseTypeDetail;
  final String? respondentName;
  final String? respondentAddress;
  final int? relationshipDays;
  final int? relationshipMonths;
  final String? examinerName;
  final String? examinerAddress;
  final bool ageManuallyEdited;
  final String? contentVersion;
  final AssessmentCompletionStatus? completionStatus;
  final bool? familiarizationCompleted;
  final bool? trainingCompleted;
  final int? currentItemIndex;
  final List<SubscaleItemResponse>? trainingResponses;
  final List<SubscaleItemResponse>? itemResponses;
  final List<SubscaleResultEntry> subscaleResults;
  final CompositePerformanceResult compositeResult;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AssessmentRecord({
    required this.id,
    required this.caseId,
    this.specialistUid,
    required this.caseName,
    required this.assessmentDate,
    this.birthDate,
    this.chronologicalAge,
    this.gender,
    this.caseType,
    this.caseTypeDetail,
    this.respondentName,
    this.respondentAddress,
    this.relationshipDays,
    this.relationshipMonths,
    this.examinerName,
    this.examinerAddress,
    this.ageManuallyEdited = false,
    this.contentVersion,
    this.completionStatus,
    this.familiarizationCompleted,
    this.trainingCompleted,
    this.currentItemIndex,
    this.trainingResponses,
    this.itemResponses,
    List<SubscaleResultEntry>? subscaleResults,
    this.compositeResult = const CompositePerformanceResult(),
    required this.createdAt,
    required this.updatedAt,
  }) : subscaleResults = subscaleResults ?? const [];

  List<SubscaleResultEntry> get normalizedSubscaleResults {
    if (subscaleResults.isEmpty) return SubscaleResultEntry.emptyDefaults();
    final byKey = {for (final r in subscaleResults) r.subscale: r};
    return [
      for (final k in PhonologicalSubscaleKey.values)
        byKey[k] ?? SubscaleResultEntry(subscale: k),
    ];
  }

  AssessmentRecord copyWith({
    String? specialistUid,
    String? caseName,
    DateTime? assessmentDate,
    DateTime? birthDate,
    bool clearBirthDate = false,
    ChronologicalAge? chronologicalAge,
    bool clearChronologicalAge = false,
    CaseGender? gender,
    bool clearGender = false,
    CaseClassification? caseType,
    bool clearCaseType = false,
    String? caseTypeDetail,
    bool clearCaseTypeDetail = false,
    String? respondentName,
    String? respondentAddress,
    int? relationshipDays,
    bool clearRelationshipDays = false,
    int? relationshipMonths,
    bool clearRelationshipMonths = false,
    String? examinerName,
    String? examinerAddress,
    bool? ageManuallyEdited,
    String? contentVersion,
    AssessmentCompletionStatus? completionStatus,
    bool? familiarizationCompleted,
    bool? trainingCompleted,
    int? currentItemIndex,
    List<SubscaleItemResponse>? trainingResponses,
    List<SubscaleItemResponse>? itemResponses,
    List<SubscaleResultEntry>? subscaleResults,
    CompositePerformanceResult? compositeResult,
    DateTime? updatedAt,
  }) {
    return AssessmentRecord(
      id: id,
      caseId: caseId,
      specialistUid: specialistUid ?? this.specialistUid,
      caseName: caseName ?? this.caseName,
      assessmentDate: assessmentDate ?? this.assessmentDate,
      birthDate: clearBirthDate ? null : (birthDate ?? this.birthDate),
      chronologicalAge: clearChronologicalAge
          ? null
          : (chronologicalAge ?? this.chronologicalAge),
      gender: clearGender ? null : (gender ?? this.gender),
      caseType: clearCaseType ? null : (caseType ?? this.caseType),
      caseTypeDetail: clearCaseTypeDetail
          ? null
          : (caseTypeDetail ?? this.caseTypeDetail),
      respondentName: respondentName ?? this.respondentName,
      respondentAddress: respondentAddress ?? this.respondentAddress,
      relationshipDays: clearRelationshipDays
          ? null
          : (relationshipDays ?? this.relationshipDays),
      relationshipMonths: clearRelationshipMonths
          ? null
          : (relationshipMonths ?? this.relationshipMonths),
      examinerName: examinerName ?? this.examinerName,
      examinerAddress: examinerAddress ?? this.examinerAddress,
      ageManuallyEdited: ageManuallyEdited ?? this.ageManuallyEdited,
      contentVersion: contentVersion ?? this.contentVersion,
      completionStatus: completionStatus ?? this.completionStatus,
      familiarizationCompleted:
          familiarizationCompleted ?? this.familiarizationCompleted,
      trainingCompleted: trainingCompleted ?? this.trainingCompleted,
      currentItemIndex: currentItemIndex ?? this.currentItemIndex,
      trainingResponses: trainingResponses ?? this.trainingResponses,
      itemResponses: itemResponses ?? this.itemResponses,
      subscaleResults: subscaleResults ?? this.subscaleResults,
      compositeResult: compositeResult ?? this.compositeResult,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'case_id': caseId,
    if (specialistUid != null) 'specialist_uid': specialistUid,
    'case_name': caseName,
    'assessment_date': assessmentDate.toIso8601String(),
    'birth_date': birthDate?.toIso8601String(),
    'chronological_age': chronologicalAge?.toJson(),
    'gender': gender?.name,
    'case_type': caseType?.name,
    'case_type_detail': caseTypeDetail,
    'respondent_name': respondentName,
    'respondent_address': respondentAddress,
    'relationship_days': relationshipDays,
    'relationship_months': relationshipMonths,
    'examiner_name': examinerName,
    'examiner_address': examinerAddress,
    if (ageManuallyEdited) 'age_manually_edited': true,
    if (contentVersion != null) 'content_version': contentVersion,
    if (completionStatus != null) 'completion_status': completionStatus!.name,
    if (familiarizationCompleted != null)
      'familiarization_completed': familiarizationCompleted,
    if (trainingCompleted != null) 'training_completed': trainingCompleted,
    if (currentItemIndex != null) 'current_item_index': currentItemIndex,
    if (trainingResponses != null)
      'training_responses': trainingResponses!.map((e) => e.toJson()).toList(),
    if (itemResponses != null)
      'item_responses': itemResponses!.map((e) => e.toJson()).toList(),
    'subscale_results': normalizedSubscaleResults
        .map((e) => e.toJson())
        .toList(),
    'composite_result': compositeResult.toJson(),
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
  };

  Map<String, dynamic> _sharedFirestoreFields(String ownerUid) => {
    'id': id,
    'case_id': caseId,
    'specialist_uid': ownerUid,
    'case_name': caseName,
    'assessment_date': Timestamp.fromDate(assessmentDate),
    'birth_date': birthDate != null ? Timestamp.fromDate(birthDate!) : null,
    'chronological_age': chronologicalAge?.toJson(),
    'gender': gender?.name,
    'case_type': caseType?.name,
    'case_type_detail': caseTypeDetail,
    'respondent_name': respondentName,
    'respondent_address': respondentAddress,
    'relationship_days': relationshipDays,
    'relationship_months': relationshipMonths,
    'examiner_name': examinerName,
    'examiner_address': examinerAddress,
    if (ageManuallyEdited) 'age_manually_edited': true,
    if (contentVersion != null) 'content_version': contentVersion,
    if (completionStatus != null) 'completion_status': completionStatus!.name,
    if (familiarizationCompleted != null)
      'familiarization_completed': familiarizationCompleted,
    if (trainingCompleted != null) 'training_completed': trainingCompleted,
    if (currentItemIndex != null) 'current_item_index': currentItemIndex,
    if (trainingResponses != null)
      'training_responses': trainingResponses!.map((e) => e.toJson()).toList(),
    if (itemResponses != null)
      'item_responses': itemResponses!.map((e) => e.toJson()).toList(),
    'subscale_results': normalizedSubscaleResults
        .map((e) => e.toJson())
        .toList(),
    'composite_result': compositeResult.toJson(),
  };

  Map<String, dynamic> toFirestoreCreate(String ownerUid) => {
    ..._sharedFirestoreFields(ownerUid),
    'created_at': FieldValue.serverTimestamp(),
    'updated_at': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toFirestoreUpdate(String ownerUid) => {
    ..._sharedFirestoreFields(ownerUid),
    'updated_at': FieldValue.serverTimestamp(),
  };

  factory AssessmentRecord.fromJson(
    Map<String, dynamic> json, {
    String? documentId,
  }) {
    final genderName = json['gender'] as String?;
    final parsedGender = genderName == null
        ? null
        : CaseGender.values.where((g) => g.name == genderName).firstOrNull;
    final typeName = json['case_type'] as String?;
    final parsedType = typeName == null
        ? null
        : CaseClassification.values
              .where((t) => t.name == typeName)
              .firstOrNull;

    final rawAge = json['chronological_age'];
    final parsedAge = rawAge is Map<String, dynamic>
        ? ChronologicalAge.fromJson(rawAge)
        : null;

    final rawSubscales = json['subscale_results'] as List<dynamic>?;
    final parsedSubscales = rawSubscales
        ?.whereType<Map<String, dynamic>>()
        .map(SubscaleResultEntry.fromJson)
        .toList();

    final rawComposite = json['composite_result'];
    final parsedComposite = rawComposite is Map<String, dynamic>
        ? CompositePerformanceResult.fromJson(rawComposite)
        : const CompositePerformanceResult();

    final created = _parseDateTime(json['created_at']);
    final updated = _parseDateTime(json['updated_at'], fallback: created);

    final completionName = json['completion_status'] as String?;
    final parsedCompletion = completionName == null
        ? null
        : AssessmentCompletionStatus.values
              .where((s) => s.name == completionName)
              .firstOrNull;

    final rawTraining = json['training_responses'] as List<dynamic>?;
    final parsedTraining = rawTraining
        ?.whereType<Map<String, dynamic>>()
        .map(SubscaleItemResponse.fromJson)
        .toList();

    final rawItems = json['item_responses'] as List<dynamic>?;
    final parsedItems = rawItems
        ?.whereType<Map<String, dynamic>>()
        .map(SubscaleItemResponse.fromJson)
        .toList();

    return AssessmentRecord(
      id: (json['id'] as String?)?.isNotEmpty == true
          ? json['id'] as String
          : (documentId ?? ''),
      caseId: json['case_id'] as String? ?? '',
      specialistUid: json['specialist_uid'] as String?,
      caseName: json['case_name'] as String? ?? '',
      assessmentDate: _parseDateTime(
        json['assessment_date'],
        fallback: created,
      ),
      birthDate: _parseOptionalDateTime(json['birth_date']),
      chronologicalAge: parsedAge,
      gender: parsedGender,
      caseType: parsedType,
      caseTypeDetail: json['case_type_detail'] as String?,
      respondentName: json['respondent_name'] as String?,
      respondentAddress: json['respondent_address'] as String?,
      relationshipDays: (json['relationship_days'] as num?)?.toInt(),
      relationshipMonths: (json['relationship_months'] as num?)?.toInt(),
      examinerName: json['examiner_name'] as String?,
      examinerAddress: json['examiner_address'] as String?,
      ageManuallyEdited: json['age_manually_edited'] as bool? ?? false,
      contentVersion: json['content_version'] as String?,
      completionStatus: parsedCompletion,
      familiarizationCompleted: json['familiarization_completed'] as bool?,
      trainingCompleted: json['training_completed'] as bool?,
      currentItemIndex: (json['current_item_index'] as num?)?.toInt(),
      trainingResponses: parsedTraining,
      itemResponses: parsedItems,
      subscaleResults: parsedSubscales,
      compositeResult: parsedComposite,
      createdAt: created,
      updatedAt: updated,
    );
  }

  @override
  List<Object?> get props => [
    id,
    caseId,
    specialistUid,
    caseName,
    assessmentDate,
    birthDate,
    chronologicalAge,
    gender,
    caseType,
    caseTypeDetail,
    respondentName,
    respondentAddress,
    relationshipDays,
    relationshipMonths,
    examinerName,
    examinerAddress,
    ageManuallyEdited,
    contentVersion,
    completionStatus,
    familiarizationCompleted,
    trainingCompleted,
    currentItemIndex,
    trainingResponses,
    itemResponses,
    subscaleResults,
    compositeResult,
    createdAt,
    updatedAt,
  ];
}
