import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../specialist/data/models/specialist_models.dart';
import '../../../specialist/presentation/cubits/specialist_cubit.dart';
import '../../data/subscale1_ai_evaluator.dart';
import '../../data/subscale1_catalog.dart';
import '../../data/subscale1_scoring.dart';

enum Subscale1Phase {
  familiarization,
  stageHub,
  stageIntro,
  training,
  scored,
  stageResult,
  summary,
}

typedef BlindAcousticObserver =
    Future<String?> Function(Subscale1ItemSpec item);

typedef Subscale1RecordingStarter =
    Future<void> Function(Subscale1ItemSpec item);
typedef Subscale1RecordingStopper =
    Future<String?> Function(Subscale1ItemSpec item);
typedef Subscale1AiRecordingEvaluator =
    Future<Subscale1AiEvaluationResult> Function(
      Subscale1ItemSpec item,
      String? currentSelectedChoice,
    );
typedef Subscale1RecordingCanceller = Future<void> Function();

class Subscale1State extends Equatable {
  final AssessmentRecord assessment;
  final Subscale1Phase phase;
  final Subscale1DimensionId activeDimension;
  final int trainingIndex;
  final int scoredIndex;
  final bool familiarizationCompleted;
  final bool trainingCompleted;
  final Map<String, SubscaleItemResponse> responsesById;
  final bool isRecordingAudio;
  final bool isObservingAudio;
  final AssessmentSyncState syncState;
  final String? statusBannerMessage;

  const Subscale1State({
    required this.assessment,
    this.phase = Subscale1Phase.familiarization,
    this.activeDimension = Subscale1DimensionId.attentionToWords,
    this.trainingIndex = 0,
    this.scoredIndex = 0,
    this.familiarizationCompleted = false,
    this.trainingCompleted = false,
    this.responsesById = const {},
    this.isRecordingAudio = false,
    this.isObservingAudio = false,
    this.syncState = AssessmentSyncState.cloudConfirmed,
    this.statusBannerMessage,
  });

  Subscale1ItemSpec get currentItem => phase == Subscale1Phase.training
      ? Subscale1Catalog.trainingItems[trainingIndex]
      : Subscale1Catalog.scoredItems[scoredIndex];

  SubscaleItemResponse? responseFor(String itemId) => responsesById[itemId];

  List<SubscaleItemResponse> get trainingResponses => [
    for (final t in Subscale1Catalog.trainingItems)
      if (responsesById.containsKey(t.itemId)) responsesById[t.itemId]!,
  ];

  List<SubscaleItemResponse> get scoredResponses => [
    for (final s in Subscale1Catalog.scoredItems)
      if (responsesById.containsKey(s.itemId)) responsesById[s.itemId]!,
  ];

  Subscale1ScoreSummary get summary =>
      Subscale1Scoring.computeSummary(scoredResponses);

  bool isDimensionCompleted(Subscale1DimensionId dim) {
    final items = Subscale1Catalog.itemsForDimension(dim);
    return items.every(
      (item) => responseFor(item.itemId)?.isConfirmedScored ?? false,
    );
  }

  int dimensionConfirmedCount(Subscale1DimensionId dim) {
    return Subscale1Catalog.itemsForDimension(dim)
        .where((item) => responseFor(item.itemId)?.isConfirmedScored ?? false)
        .length;
  }

  Subscale1State copyWith({
    AssessmentRecord? assessment,
    Subscale1Phase? phase,
    Subscale1DimensionId? activeDimension,
    int? trainingIndex,
    int? scoredIndex,
    bool? familiarizationCompleted,
    bool? trainingCompleted,
    Map<String, SubscaleItemResponse>? responsesById,
    bool? isRecordingAudio,
    bool? isObservingAudio,
    AssessmentSyncState? syncState,
    String? statusBannerMessage,
    bool clearStatusBanner = false,
  }) {
    return Subscale1State(
      assessment: assessment ?? this.assessment,
      phase: phase ?? this.phase,
      activeDimension: activeDimension ?? this.activeDimension,
      trainingIndex: trainingIndex ?? this.trainingIndex,
      scoredIndex: scoredIndex ?? this.scoredIndex,
      familiarizationCompleted:
          familiarizationCompleted ?? this.familiarizationCompleted,
      trainingCompleted: trainingCompleted ?? this.trainingCompleted,
      responsesById: responsesById ?? this.responsesById,
      isRecordingAudio: isRecordingAudio ?? this.isRecordingAudio,
      isObservingAudio: isObservingAudio ?? this.isObservingAudio,
      syncState: syncState ?? this.syncState,
      statusBannerMessage: clearStatusBanner
          ? null
          : (statusBannerMessage ?? this.statusBannerMessage),
    );
  }

  @override
  List<Object?> get props => [
    assessment,
    phase,
    activeDimension,
    trainingIndex,
    scoredIndex,
    familiarizationCompleted,
    trainingCompleted,
    responsesById,
    isRecordingAudio,
    isObservingAudio,
    syncState,
    statusBannerMessage,
  ];
}

class Subscale1Cubit extends Cubit<Subscale1State> {
  final SpecialistCubit? _specialistCubit;
  final BlindAcousticObserver? _acousticObserver;
  final Subscale1RecordingStarter? _recordingStarter;
  final Subscale1RecordingStopper? _recordingStopper;
  final Subscale1AiRecordingEvaluator? _aiRecordingEvaluator;
  final Subscale1RecordingCanceller? _recordingCanceller;

  Subscale1Cubit({
    required AssessmentRecord initialAssessment,
    SpecialistCubit? specialistCubit,
    BlindAcousticObserver? acousticObserver,
    Subscale1RecordingStarter? recordingStarter,
    Subscale1RecordingStopper? recordingStopper,
    Subscale1AiRecordingEvaluator? aiRecordingEvaluator,
    Subscale1RecordingCanceller? recordingCanceller,
  }) : _specialistCubit = specialistCubit,
       _acousticObserver = acousticObserver,
       _recordingStarter = recordingStarter,
       _recordingStopper = recordingStopper,
       _aiRecordingEvaluator = aiRecordingEvaluator,
       _recordingCanceller = recordingCanceller,
       super(_restoreInitialState(initialAssessment, specialistCubit));

  bool get supportsInteractiveRecording =>
      _recordingStarter != null &&
      (_aiRecordingEvaluator != null || _recordingStopper != null);

  static Subscale1State _restoreInitialState(
    AssessmentRecord assessment,
    SpecialistCubit? specialistCubit,
  ) {
    final map = <String, SubscaleItemResponse>{
      for (final r
          in assessment.trainingResponses ?? const <SubscaleItemResponse>[])
        r.itemId: r,
      for (final r
          in assessment.itemResponses ?? const <SubscaleItemResponse>[])
        r.itemId: r,
    };

    final famDone = assessment.familiarizationCompleted ?? false;
    final trainDone = assessment.trainingCompleted ?? false;
    final itemIdx = (assessment.currentItemIndex ?? 0).clamp(
      0,
      Subscale1Catalog.scoredItems.length - 1,
    );
    final restoredDim = Subscale1Catalog.scoredItems[itemIdx].dimension;

    final Subscale1Phase initialPhase;
    if (assessment.completionStatus == AssessmentCompletionStatus.completed) {
      initialPhase = Subscale1Phase.summary;
    } else if (trainDone || map.isNotEmpty) {
      initialPhase = Subscale1Phase.stageHub;
    } else if (famDone) {
      initialPhase = Subscale1Phase.stageHub;
    } else {
      initialPhase = Subscale1Phase.familiarization;
    }

    final initialSync =
        specialistCubit?.state.syncStateForAssessment(assessment.id) ??
        AssessmentSyncState.cloudConfirmed;

    return Subscale1State(
      assessment: assessment,
      phase: initialPhase,
      activeDimension: restoredDim,
      scoredIndex: itemIdx,
      familiarizationCompleted: famDone,
      trainingCompleted: trainDone,
      responsesById: map,
      syncState: initialSync,
    );
  }

  Future<void> completeFamiliarization({bool skipped = false}) async {
    await cancelInteractiveRecordingIfActive();
    emit(
      state.copyWith(
        familiarizationCompleted: true,
        phase: Subscale1Phase.stageHub,
        activeDimension: Subscale1DimensionId.attentionToWords,
        statusBannerMessage: skipped ? 'تم تخطي التهيئة الأولية.' : null,
        clearStatusBanner: !skipped,
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> openStageHub() async {
    await cancelInteractiveRecordingIfActive();
    emit(
      state.copyWith(phase: Subscale1Phase.stageHub, clearStatusBanner: true),
    );
  }

  Future<void> enterStage(Subscale1DimensionId dimension) async {
    await cancelInteractiveRecordingIfActive();
    emit(
      state.copyWith(
        phase: Subscale1Phase.stageIntro,
        activeDimension: dimension,
        clearStatusBanner: true,
      ),
    );
  }

  Future<void> beginStageTasks({bool skipTrainingIfDone = false}) async {
    await cancelInteractiveRecordingIfActive();
    final dim = state.activeDimension;
    if (dim == Subscale1DimensionId.attentionToWords &&
        (!skipTrainingIfDone || !state.trainingCompleted)) {
      await goToTrainingIndex(0);
      return;
    }
    final firstIdx = Subscale1Catalog.scoredItems.indexWhere(
      (i) => i.dimension == dim,
    );
    await jumpToScoredItem(firstIdx < 0 ? 0 : firstIdx);
  }

  Future<void> goToTrainingIndex(int index) async {
    await cancelInteractiveRecordingIfActive();
    final clamped = index.clamp(0, Subscale1Catalog.trainingItems.length - 1);
    emit(
      state.copyWith(
        phase: Subscale1Phase.training,
        activeDimension: Subscale1DimensionId.attentionToWords,
        trainingIndex: clamped,
        clearStatusBanner: true,
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> startScoredItems({int index = 0}) async {
    await jumpToScoredItem(index);
  }

  Future<void> jumpToScoredItem(int index) async {
    await cancelInteractiveRecordingIfActive();
    final clamped = index.clamp(0, Subscale1Catalog.scoredItems.length - 1);
    final dim = Subscale1Catalog.scoredItems[clamped].dimension;
    emit(
      state.copyWith(
        trainingCompleted: true,
        familiarizationCompleted: true,
        phase: Subscale1Phase.scored,
        activeDimension: dim,
        scoredIndex: clamped,
        clearStatusBanner: true,
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> setSelectedChoice(String? choice) async {
    final item = state.currentItem;
    final prev = state.responsesById[item.itemId];
    final autoEval = Subscale1AiEvaluator.evaluateSelectionChoice(
      item: item,
      selectedChoice: choice,
    );
    final bool keepOverride = prev?.specialistOverridden == true;
    final int? nextScore = keepOverride
        ? prev?.examinerScore
        : (autoEval != null ? autoEval.evaluatedScore : prev?.examinerScore);

    final updated = SubscaleItemResponse(
      itemId: item.itemId,
      dimensionId: item.dimension.id,
      isTraining: item.isTraining,
      selectedChoice: choice,
      examinerScore: item.isTraining ? null : nextScore,
      acousticSummary: autoEval?.summaryAr ?? prev?.acousticSummary,
      isTechnicalRetry: autoEval != null
          ? false
          : (prev?.isTechnicalRetry ?? false),
      notes: prev?.notes,
      updatedAt: DateTime.now(),
      aiEvaluatedScore: autoEval?.evaluatedScore ?? prev?.aiEvaluatedScore,
      aiConfidence: autoEval?.confidence ?? prev?.aiConfidence,
      aiRationaleAr: autoEval?.rationaleAr ?? prev?.aiRationaleAr,
      specialistOverridden: keepOverride,
    );
    _updateResponse(updated);
    await _persistCheckpoint();
  }

  Future<void> setExaminerScore(int? score) async {
    final item = state.currentItem;
    final prev = state.responsesById[item.itemId];
    final bool overridden =
        prev?.aiEvaluatedScore != null && prev?.aiEvaluatedScore != score;
    final updated = SubscaleItemResponse(
      itemId: item.itemId,
      dimensionId: item.dimension.id,
      isTraining: item.isTraining,
      selectedChoice: prev?.selectedChoice,
      examinerScore: item.isTraining ? null : score,
      acousticSummary: prev?.acousticSummary,
      isTechnicalRetry: false,
      notes: prev?.notes,
      updatedAt: DateTime.now(),
      aiEvaluatedScore: prev?.aiEvaluatedScore,
      aiConfidence: prev?.aiConfidence,
      aiRationaleAr: prev?.aiRationaleAr,
      specialistOverridden: overridden,
    );
    _updateResponse(updated);
    await _persistCheckpoint();
  }

  Future<void> markTechnicalRetry() async {
    final item = state.currentItem;
    final prev = state.responsesById[item.itemId];
    final updated = SubscaleItemResponse(
      itemId: item.itemId,
      dimensionId: item.dimension.id,
      isTraining: item.isTraining,
      selectedChoice: prev?.selectedChoice,
      examinerScore: null,
      acousticSummary: prev?.acousticSummary,
      isTechnicalRetry: true,
      notes: prev?.notes,
      updatedAt: DateTime.now(),
      aiEvaluatedScore: prev?.aiEvaluatedScore,
      aiConfidence: prev?.aiConfidence,
      aiRationaleAr: prev?.aiRationaleAr,
      specialistOverridden: prev?.aiEvaluatedScore != null,
    );
    _updateResponse(updated);
    emit(
      state.copyWith(
        statusBannerMessage:
            'تم تسجيل «إعادة تقنية» دون احتساب صفر؛ يمكنك إعادة تنفيذ المهمة متى شئت.',
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> setItemNotes(String notes) async {
    final item = state.currentItem;
    final prev = state.responsesById[item.itemId];
    final trimmed = notes.trim();
    final updated = SubscaleItemResponse(
      itemId: item.itemId,
      dimensionId: item.dimension.id,
      isTraining: item.isTraining,
      selectedChoice: prev?.selectedChoice,
      examinerScore: prev?.examinerScore,
      acousticSummary: prev?.acousticSummary,
      isTechnicalRetry: prev?.isTechnicalRetry ?? false,
      notes: trimmed.isEmpty ? null : trimmed,
      updatedAt: DateTime.now(),
      aiEvaluatedScore: prev?.aiEvaluatedScore,
      aiConfidence: prev?.aiConfidence,
      aiRationaleAr: prev?.aiRationaleAr,
      specialistOverridden: prev?.specialistOverridden ?? false,
    );
    _updateResponse(updated);
    await _persistCheckpoint();
  }

  Future<void> startInteractiveRecording() async {
    if (state.isRecordingAudio || state.isObservingAudio) return;
    final starter = _recordingStarter;
    if (starter == null) {
      await runBlindAcousticObservation();
      return;
    }

    final item = state.currentItem;
    emit(state.copyWith(isRecordingAudio: true, clearStatusBanner: true));
    try {
      await starter(item);
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isRecordingAudio: false,
          statusBannerMessage:
              'تعذّر بدء تسجيل الصوت ($e). يظل تقييم الأخصائي متاحًا.',
        ),
      );
    }
  }

  Future<void> stopInteractiveRecordingAndAnalyze() async {
    if (!state.isRecordingAudio ||
        (_aiRecordingEvaluator == null && _recordingStopper == null)) {
      return;
    }
    final item = state.currentItem;
    emit(
      state.copyWith(
        isRecordingAudio: false,
        isObservingAudio: true,
        clearStatusBanner: true,
      ),
    );
    try {
      final prev = state.responsesById[item.itemId];
      if (_aiRecordingEvaluator != null) {
        final aiResult = await _aiRecordingEvaluator(
          item,
          prev?.selectedChoice,
        );
        if (isClosed) return;
        // A failed take carries no evidence: it must not erase a score the
        // specialist (or an earlier valid take) already confirmed.
        if (aiResult.isTechnicalRetry && prev?.examinerScore != null) {
          emit(
            state.copyWith(
              isObservingAudio: false,
              statusBannerMessage:
                  '${aiResult.rationaleAr} (بقيت الدرجة المسجلة سابقًا كما هي.)',
            ),
          );
          return;
        }
        final updated = SubscaleItemResponse(
          itemId: item.itemId,
          dimensionId: item.dimension.id,
          isTraining: item.isTraining,
          selectedChoice: aiResult.matchedChoiceId ?? prev?.selectedChoice,
          examinerScore: aiResult.isTechnicalRetry || item.isTraining
              ? null
              : aiResult.evaluatedScore,
          acousticSummary: aiResult.summaryAr,
          isTechnicalRetry: aiResult.isTechnicalRetry,
          notes: prev?.notes,
          updatedAt: DateTime.now(),
          aiEvaluatedScore: aiResult.isTechnicalRetry
              ? null
              : aiResult.evaluatedScore,
          aiConfidence: aiResult.confidence,
          aiRationaleAr: aiResult.rationaleAr,
          specialistOverridden: false,
        );
        _updateResponse(updated);
        emit(
          state.copyWith(
            isObservingAudio: false,
            statusBannerMessage: aiResult.isTechnicalRetry
                ? aiResult.rationaleAr
                : null,
            clearStatusBanner: !aiResult.isTechnicalRetry,
          ),
        );
        await _persistCheckpoint();
        return;
      }

      final resultSummary = await _recordingStopper!(item);
      if (isClosed) return;
      final updated = SubscaleItemResponse(
        itemId: item.itemId,
        dimensionId: item.dimension.id,
        isTraining: item.isTraining,
        selectedChoice: prev?.selectedChoice,
        examinerScore: prev?.examinerScore,
        acousticSummary: resultSummary,
        isTechnicalRetry: prev?.isTechnicalRetry ?? false,
        notes: prev?.notes,
        updatedAt: DateTime.now(),
        aiEvaluatedScore: prev?.aiEvaluatedScore,
        aiConfidence: prev?.aiConfidence,
        aiRationaleAr: prev?.aiRationaleAr,
        specialistOverridden: prev?.specialistOverridden ?? false,
      );
      _updateResponse(updated);
      emit(state.copyWith(isObservingAudio: false));
      await _persistCheckpoint();
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isRecordingAudio: false,
          isObservingAudio: false,
          statusBannerMessage:
              'تعذّر تحليل التسجيل ($e). يظل تقييم الأخصائي متاحًا.',
        ),
      );
    }
  }

  Future<void> cancelInteractiveRecordingIfActive() async {
    if (!state.isRecordingAudio) return;
    emit(state.copyWith(isRecordingAudio: false, clearStatusBanner: true));
    try {
      await _recordingCanceller?.call();
    } catch (_) {}
  }

  Future<void> runBlindAcousticObservation() async {
    if (state.isObservingAudio) return;
    if (_recordingStarter != null && !state.isRecordingAudio) {
      await startInteractiveRecording();
      return;
    }
    if (state.isRecordingAudio) {
      await stopInteractiveRecordingAndAnalyze();
      return;
    }
    final observer = _acousticObserver;
    if (observer == null) {
      emit(
        state.copyWith(
          statusBannerMessage: 'المحلل الصوتي غير متاح حاليًا في هذه البيئة.',
        ),
      );
      return;
    }

    final item = state.currentItem;
    emit(state.copyWith(isObservingAudio: true, clearStatusBanner: true));
    try {
      final resultSummary = await observer(item);
      if (isClosed) return;
      final prev = state.responsesById[item.itemId];
      final updated = SubscaleItemResponse(
        itemId: item.itemId,
        dimensionId: item.dimension.id,
        isTraining: item.isTraining,
        selectedChoice: prev?.selectedChoice,
        examinerScore: prev?.examinerScore,
        acousticSummary: resultSummary,
        isTechnicalRetry: prev?.isTechnicalRetry ?? false,
        notes: prev?.notes,
        updatedAt: DateTime.now(),
      );
      _updateResponse(updated);
      emit(state.copyWith(isObservingAudio: false));
      await _persistCheckpoint();
    } catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isObservingAudio: false,
          statusBannerMessage:
              'تعذّر التقييم الصوتي ($e). يظل قرار الأخصائي متاحًا.',
        ),
      );
    }
  }

  Future<void> nextStep() async {
    await cancelInteractiveRecordingIfActive();
    if (state.phase == Subscale1Phase.stageIntro) {
      await beginStageTasks();
      return;
    }

    if (state.phase == Subscale1Phase.training) {
      if (state.trainingIndex < Subscale1Catalog.trainingItems.length - 1) {
        await goToTrainingIndex(state.trainingIndex + 1);
      } else {
        await startScoredItems(index: 0);
      }
      return;
    }

    if (state.phase == Subscale1Phase.scored) {
      final currItem = state.currentItem;
      final isLastInDimension =
          state.scoredIndex == Subscale1Catalog.scoredItems.length - 1 ||
          Subscale1Catalog.scoredItems[state.scoredIndex + 1].dimension !=
              currItem.dimension;
      if (isLastInDimension) {
        emit(
          state.copyWith(
            phase: Subscale1Phase.stageResult,
            activeDimension: currItem.dimension,
            clearStatusBanner: true,
          ),
        );
        await _persistCheckpoint();
      } else {
        await jumpToScoredItem(state.scoredIndex + 1);
      }
      return;
    }

    if (state.phase == Subscale1Phase.stageResult) {
      await continueToNextStageOrSummary();
    }
  }

  Future<void> continueToNextStageOrSummary() async {
    await cancelInteractiveRecordingIfActive();
    const dims = Subscale1DimensionId.values;
    final idx = dims.indexOf(state.activeDimension);
    if (idx >= 0 && idx < dims.length - 1) {
      await enterStage(dims[idx + 1]);
    } else {
      await openSummary();
    }
  }

  Future<void> previousStep() async {
    await cancelInteractiveRecordingIfActive();
    if (state.phase == Subscale1Phase.summary) {
      emit(
        state.copyWith(
          phase: Subscale1Phase.stageResult,
          activeDimension: Subscale1DimensionId.figureGround,
          clearStatusBanner: true,
        ),
      );
      return;
    }
    if (state.phase == Subscale1Phase.stageResult) {
      final lastDimIdx = Subscale1Catalog.scoredItems.lastIndexWhere(
        (i) => i.dimension == state.activeDimension,
      );
      await jumpToScoredItem(lastDimIdx < 0 ? 0 : lastDimIdx);
      return;
    }
    if (state.phase == Subscale1Phase.scored) {
      final currDim = state.currentItem.dimension;
      final prevIsSameDim =
          state.scoredIndex > 0 &&
          Subscale1Catalog.scoredItems[state.scoredIndex - 1].dimension ==
              currDim;
      if (prevIsSameDim) {
        await jumpToScoredItem(state.scoredIndex - 1);
      } else if (currDim == Subscale1DimensionId.attentionToWords) {
        await goToTrainingIndex(Subscale1Catalog.trainingItems.length - 1);
      } else {
        await enterStage(currDim);
      }
      return;
    }
    if (state.phase == Subscale1Phase.training) {
      if (state.trainingIndex > 0) {
        await goToTrainingIndex(state.trainingIndex - 1);
      } else {
        await enterStage(Subscale1DimensionId.attentionToWords);
      }
      return;
    }
    if (state.phase == Subscale1Phase.stageIntro) {
      await openStageHub();
    }
  }

  Future<void> openSummary() async {
    await cancelInteractiveRecordingIfActive();
    emit(
      state.copyWith(phase: Subscale1Phase.summary, clearStatusBanner: true),
    );
    await _persistCheckpoint();
  }

  void _updateResponse(SubscaleItemResponse response) {
    final nextMap = Map<String, SubscaleItemResponse>.from(state.responsesById)
      ..[response.itemId] = response;
    emit(state.copyWith(responsesById: nextMap));
  }

  Future<AssessmentSyncState> _persistCheckpoint() async {
    final summary = state.summary;
    final nextSubscales = Subscale1Scoring.mergeSubscale1Result(
      state.assessment.normalizedSubscaleResults,
      summary.subscaleResultEntry,
    );
    final completion = summary.isComplete
        ? AssessmentCompletionStatus.completed
        : AssessmentCompletionStatus.inProgress;

    final updatedRecord = state.assessment.copyWith(
      contentVersion: kSubscale1ContentVersion,
      completionStatus: completion,
      familiarizationCompleted: state.familiarizationCompleted,
      trainingCompleted: state.trainingCompleted,
      currentItemIndex: state.scoredIndex,
      trainingResponses: state.trainingResponses,
      itemResponses: state.scoredResponses,
      subscaleResults: nextSubscales,
      updatedAt: DateTime.now(),
    );

    if (isClosed) return state.syncState;
    emit(state.copyWith(assessment: updatedRecord));

    final cubit = _specialistCubit;
    if (cubit == null) return AssessmentSyncState.localOnly;

    final sync = await cubit.saveAssessmentProgress(updatedRecord);
    if (!isClosed) {
      emit(state.copyWith(syncState: sync));
    }
    return sync;
  }

  @override
  Future<void> close() async {
    await cancelInteractiveRecordingIfActive();
    return super.close();
  }
}
