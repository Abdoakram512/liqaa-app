import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/assessment/presentation/cubits/subscale1_cubit.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Repository with a network-like round trip on every assessment save.
class _SlowRepository extends SpecialistLocalRepository {
  _SlowRepository(super.prefs) : super(accountId: 'spec1');

  @override
  Future<AssessmentRecord> saveAssessment(AssessmentRecord assessment) async {
    await Future<void>.delayed(const Duration(milliseconds: 30));
    return super.saveAssessment(assessment);
  }
}

void main() {
  late _SlowRepository repo;
  late SpecialistCubit specialistCubit;
  late AssessmentRecord assessment;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    repo = _SlowRepository(prefs);
    specialistCubit = SpecialistCubit(
      repo,
      localDraftStore: SpecialistLocalRepository(prefs, accountId: 'spec1'),
    );
    assessment = AssessmentRecord(
      id: 'assess_1',
      caseId: 'case_1',
      caseName: 'حمزة',
      assessmentDate: DateTime(2026, 12, 5),
      subscaleResults: SubscaleResultEntry.emptyDefaults(),
      createdAt: DateTime(2026, 12, 5),
      updatedAt: DateTime(2026, 12, 5),
    );
    await repo.saveAssessment(assessment);
  });

  tearDown(() => specialistCubit.close());

  Future<AssessmentRecord> stored() async =>
      (await repo.getAssessments(caseId: 'case_1')).single;

  /// Walks the real stage flow: familiarization → 4 stages (intro, training
  /// for stage A, every scored item, stage result) → summary.
  Future<Subscale1Cubit> runJourney({
    required int Function(Subscale1ItemSpec item) scoreFor,
    String? skipItemId,
  }) async {
    final cubit = Subscale1Cubit(
      initialAssessment: assessment,
      specialistCubit: specialistCubit,
    );
    await cubit.completeFamiliarization();
    for (final dim in Subscale1DimensionId.values) {
      await cubit.enterStage(dim);
      expect(cubit.state.phase, Subscale1Phase.stageIntro);
      await cubit.nextStep();
      while (cubit.state.phase == Subscale1Phase.training) {
        await cubit.nextStep();
      }
      while (cubit.state.phase == Subscale1Phase.scored) {
        final item = cubit.state.currentItem;
        expect(item.dimension, dim);
        if (item.itemId != skipItemId) {
          await cubit.setExaminerScore(scoreFor(item));
        }
        await cubit.nextStep();
      }
      expect(cubit.state.phase, Subscale1Phase.stageResult);
      expect(cubit.state.activeDimension, dim);
    }
    await cubit.continueToNextStageOrSummary();
    expect(cubit.state.phase, Subscale1Phase.summary);
    return cubit;
  }

  test(
    'finishing all four stages completes and scores the assessment',
    () async {
      final cubit = await runJourney(
        scoreFor: (item) => item.itemId == 's1_d2_04' ? 0 : 1,
      );
      addTearDown(cubit.close);

      final summary = cubit.state.summary;
      expect(summary.isComplete, isTrue);
      expect(summary.confirmedScoredCount, 18);
      expect(summary.totalRawScore, 17);
      expect(summary.conversionLookup?.percentileLabel, '85');

      final saved = await stored();
      expect(saved.completionStatus, AssessmentCompletionStatus.completed);
      final entry = saved.normalizedSubscaleResults.firstWhere(
        (e) => e.subscale == PhonologicalSubscaleKey.wordRecognition,
      );
      expect(entry.rawScore, 17);
      expect(entry.percentileRank, '85');
      expect(entry.weightedScore, 9);
      expect(saved.itemResponses, hasLength(18));

      // Reopening a completed assessment lands on its result.
      final reopened = Subscale1Cubit(initialAssessment: saved);
      addTearDown(reopened.close);
      expect(reopened.state.phase, Subscale1Phase.summary);
      expect(reopened.state.summary.totalRawScore, 17);
    },
  );

  test(
    'an unscored item keeps the assessment in progress without a score',
    () async {
      final cubit = await runJourney(
        scoreFor: (_) => 1,
        skipItemId: 's1_d3_02',
      );
      addTearDown(cubit.close);

      expect(cubit.state.summary.isComplete, isFalse);
      expect(cubit.state.summary.pendingCount, 1);
      final saved = await stored();
      expect(saved.completionStatus, AssessmentCompletionStatus.inProgress);
      expect(
        saved.normalizedSubscaleResults
            .firstWhere(
              (e) => e.subscale == PhonologicalSubscaleKey.wordRecognition,
            )
            .rawScore,
        isNull,
      );
    },
  );

  test(
    'a fast final tap while a save is in flight still stores the result',
    () async {
      final cubit = Subscale1Cubit(
        initialAssessment: assessment,
        specialistCubit: specialistCubit,
      );
      addTearDown(cubit.close);
      final last = Subscale1Catalog.scoredItems.length - 1;
      for (int i = 0; i < last; i++) {
        await cubit.jumpToScoredItem(i);
        await cubit.setExaminerScore(1);
      }
      // The examiner moves to the last item and scores it before the
      // navigation checkpoint has reached the server.
      final navigation = cubit.jumpToScoredItem(last);
      await cubit.stream.firstWhere((s) => s.scoredIndex == last);
      final lastScore = cubit.setExaminerScore(1);
      await Future.wait([navigation, lastScore]);
      await specialistCubit.stream
          .firstWhere(
            (s) =>
                s.syncStateForAssessment('assess_1') !=
                AssessmentSyncState.localRetained,
          )
          .timeout(
            const Duration(seconds: 2),
            onTimeout: () => specialistCubit.state,
          );

      expect(cubit.state.summary.isComplete, isTrue);
      final saved = await stored();
      expect(saved.itemResponses, hasLength(18));
      expect(saved.completionStatus, AssessmentCompletionStatus.completed);
    },
  );
}
