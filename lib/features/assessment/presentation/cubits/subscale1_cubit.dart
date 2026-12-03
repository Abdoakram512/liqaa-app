import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../specialist/data/models/specialist_models.dart';
import '../../../specialist/presentation/cubits/specialist_cubit.dart';
import '../../data/subscale1_catalog.dart';
import '../../data/subscale1_scoring.dart';

enum Subscale1Phase { familiarization, training, scored, summary }

typedef BlindAcousticObserver =
    Future<String?> Function(Subscale1ItemSpec item);

class Subscale1State extends Equatable {
  final AssessmentRecord assessment;
  final Subscale1Phase phase;
  final int trainingIndex;
  final int scoredIndex;
  final bool familiarizationCompleted;
  final bool trainingCompleted;
  final Map<String, SubscaleItemResponse> responsesById;
  final bool isObservingAudio;
  final AssessmentSyncState syncState;
  final String? statusBannerMessage;

  const Subscale1State({
    required this.assessment,
    this.phase = Subscale1Phase.familiarization,
    this.trainingIndex = 0,
    this.scoredIndex = 0,
    this.familiarizationCompleted = false,
    this.trainingCompleted = false,
    this.responsesById = const {},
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

  Subscale1State copyWith({
    AssessmentRecord? assessment,
    Subscale1Phase? phase,
    int? trainingIndex,
    int? scoredIndex,
    bool? familiarizationCompleted,
    bool? trainingCompleted,
    Map<String, SubscaleItemResponse>? responsesById,
    bool? isObservingAudio,
    AssessmentSyncState? syncState,
    String? statusBannerMessage,
    bool clearStatusBanner = false,
  }) {
    return Subscale1State(
      assessment: assessment ?? this.assessment,
      phase: phase ?? this.phase,
      trainingIndex: trainingIndex ?? this.trainingIndex,
      scoredIndex: scoredIndex ?? this.scoredIndex,
      familiarizationCompleted:
          familiarizationCompleted ?? this.familiarizationCompleted,
      trainingCompleted: trainingCompleted ?? this.trainingCompleted,
      responsesById: responsesById ?? this.responsesById,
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
    trainingIndex,
    scoredIndex,
    familiarizationCompleted,
    trainingCompleted,
    responsesById,
    isObservingAudio,
    syncState,
    statusBannerMessage,
  ];
}

class Subscale1Cubit extends Cubit<Subscale1State> {
  final SpecialistCubit? _specialistCubit;
  final BlindAcousticObserver? _acousticObserver;

  Subscale1Cubit({
    required AssessmentRecord initialAssessment,
    SpecialistCubit? specialistCubit,
    BlindAcousticObserver? acousticObserver,
  }) : _specialistCubit = specialistCubit,
       _acousticObserver = acousticObserver,
       super(_restoreInitialState(initialAssessment, specialistCubit));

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

    final Subscale1Phase initialPhase;
    if (assessment.completionStatus == AssessmentCompletionStatus.completed) {
      initialPhase = Subscale1Phase.summary;
    } else if (trainDone) {
      initialPhase = Subscale1Phase.scored;
    } else if (famDone) {
      initialPhase = Subscale1Phase.training;
    } else {
      initialPhase = Subscale1Phase.familiarization;
    }

    final initialSync =
        specialistCubit?.state.syncStateForAssessment(assessment.id) ??
        AssessmentSyncState.cloudConfirmed;

    return Subscale1State(
      assessment: assessment,
      phase: initialPhase,
      scoredIndex: itemIdx,
      familiarizationCompleted: famDone,
      trainingCompleted: trainDone,
      responsesById: map,
      syncState: initialSync,
    );
  }

  Future<void> completeFamiliarization({bool skipped = false}) async {
    emit(
      state.copyWith(
        familiarizationCompleted: true,
        phase: Subscale1Phase.training,
        trainingIndex: 0,
        statusBannerMessage: skipped ? 'تم تخطي التهيئة الأولية.' : null,
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> goToTrainingIndex(int index) async {
    final clamped = index.clamp(0, Subscale1Catalog.trainingItems.length - 1);
    emit(
      state.copyWith(
        phase: Subscale1Phase.training,
        trainingIndex: clamped,
        clearStatusBanner: true,
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> startScoredItems({int index = 0}) async {
    final clamped = index.clamp(0, Subscale1Catalog.scoredItems.length - 1);
    emit(
      state.copyWith(
        trainingCompleted: true,
        phase: Subscale1Phase.scored,
        scoredIndex: clamped,
        clearStatusBanner: true,
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> jumpToScoredItem(int index) async {
    final clamped = index.clamp(0, Subscale1Catalog.scoredItems.length - 1);
    emit(
      state.copyWith(
        trainingCompleted: true,
        phase: Subscale1Phase.scored,
        scoredIndex: clamped,
        clearStatusBanner: true,
      ),
    );
    await _persistCheckpoint();
  }

  Future<void> setSelectedChoice(String? choice) async {
    final item = state.currentItem;
    final prev = state.responsesById[item.itemId];
    final updated = SubscaleItemResponse(
      itemId: item.itemId,
      dimensionId: item.dimension.id,
      isTraining: item.isTraining,
      selectedChoice: choice,
      examinerScore: prev?.examinerScore,
      acousticSummary: prev?.acousticSummary,
      isTechnicalRetry: prev?.isTechnicalRetry ?? false,
      notes: prev?.notes,
      updatedAt: DateTime.now(),
    );
    _updateResponse(updated);
    await _persistCheckpoint();
  }

  Future<void> setExaminerScore(int? score) async {
    final item = state.currentItem;
    final prev = state.responsesById[item.itemId];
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
    );
    _updateResponse(updated);
    await _persistCheckpoint();
  }

  Future<void> runBlindAcousticObservation() async {
    if (state.isObservingAudio) return;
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
              'تعذّر الرصد الصوتي ($e). يظل قرار الفاحص متاحًا.',
        ),
      );
    }
  }

  Future<void> nextStep() async {
    if (state.phase == Subscale1Phase.training) {
      if (state.trainingIndex < Subscale1Catalog.trainingItems.length - 1) {
        await goToTrainingIndex(state.trainingIndex + 1);
      } else {
        await startScoredItems(index: 0);
      }
      return;
    }

    if (state.phase == Subscale1Phase.scored) {
      if (state.scoredIndex < Subscale1Catalog.scoredItems.length - 1) {
        await jumpToScoredItem(state.scoredIndex + 1);
      } else {
        await openSummary();
      }
    }
  }

  Future<void> previousStep() async {
    if (state.phase == Subscale1Phase.summary) {
      await jumpToScoredItem(Subscale1Catalog.scoredItems.length - 1);
      return;
    }
    if (state.phase == Subscale1Phase.scored) {
      if (state.scoredIndex > 0) {
        await jumpToScoredItem(state.scoredIndex - 1);
      } else {
        await goToTrainingIndex(Subscale1Catalog.trainingItems.length - 1);
      }
      return;
    }
    if (state.phase == Subscale1Phase.training && state.trainingIndex > 0) {
      await goToTrainingIndex(state.trainingIndex - 1);
    }
  }

  Future<void> openSummary() async {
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
}
