import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/ai/pronunciation_repository.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_ai_evaluator.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/assessment/presentation/cubits/subscale1_cubit.dart';
import 'package:liqaa_app/features/pronunciation_game/models/yasser_prompt.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';

void main() {
  Subscale1ItemSpec itemById(String id) => [
    ...Subscale1Catalog.trainingItems,
    ...Subscale1Catalog.scoredItems,
  ].firstWhere((e) => e.itemId == id);

  AssessmentRecord makeAssessment() => AssessmentRecord(
    id: 'assess_ai_test',
    caseId: 'case_ai_test',
    caseName: 'آدم',
    assessmentDate: DateTime(2026, 12, 4),
    subscaleResults: SubscaleResultEntry.emptyDefaults(),
    createdAt: DateTime(2026, 12, 4),
    updatedAt: DateTime(2026, 12, 4),
  );

  group('Subscale1AiEvaluator — clinical scoring rules', () {
    test(
      'Stage A picture naming scores 1 on match, 0 on mismatch, retry on silence/low confidence',
      () {
        final item = itemById('s1_d1_01'); // خيار

        final passResult = Subscale1AiEvaluator.evaluateAcousticObservation(
          item: item,
          observation: const BlindAcousticObservation(
            speechDetected: true,
            speechDurationMs: 420,
            recognizedIpaTokens: ['x', 'i', 'j', 'aː', 'r'],
            averageConfidence: 0.88,
          ),
        );
        expect(passResult.evaluatedScore, 1);
        expect(passResult.isTechnicalRetry, isFalse);

        final failResult = Subscale1AiEvaluator.evaluateAcousticObservation(
          item: item,
          observation: const BlindAcousticObservation(
            speechDetected: true,
            speechDurationMs: 450,
            recognizedIpaTokens: ['b', 'aː', 'b'],
            averageConfidence: 0.84,
          ),
        );
        expect(failResult.evaluatedScore, 0);
        expect(failResult.isTechnicalRetry, isFalse);

        final silenceResult = Subscale1AiEvaluator.evaluateAcousticObservation(
          item: item,
          observation: const BlindAcousticObservation(
            speechDetected: false,
            speechDurationMs: 0,
            recognizedIpaTokens: [],
            averageConfidence: 0.0,
          ),
        );
        expect(silenceResult.evaluatedScore, isNull);
        expect(silenceResult.isTechnicalRetry, isTrue);

        final lowConfResult = Subscale1AiEvaluator.evaluateAcousticObservation(
          item: item,
          observation: const BlindAcousticObservation(
            speechDetected: true,
            speechDurationMs: 180,
            recognizedIpaTokens: ['x', 'r'],
            averageConfidence: 0.15,
          ),
        );
        expect(lowConfResult.evaluatedScore, isNull);
        expect(lowConfResult.isTechnicalRetry, isTrue);
      },
    );

    test(
      'Stage B pair selection evaluates all 4 rules using "+" delimiter',
      () {
        // d2_01: same start (فانوس + فأر -> /ف/)
        final sameStartOk = Subscale1AiEvaluator.evaluateSelectionChoice(
          item: itemById('s1_d2_01'),
          selectedChoice: 'd2_lantern+d2_mouse',
        );
        expect(sameStartOk?.evaluatedScore, 1);

        final sameStartFail = Subscale1AiEvaluator.evaluateSelectionChoice(
          item: itemById('s1_d2_01'),
          selectedChoice: 'd2_car+d2_dates',
        );
        expect(sameStartFail?.evaluatedScore, 0);

        // d2_02: same end (عربية + طيارة -> /ة/)
        final sameEndOk = Subscale1AiEvaluator.evaluateSelectionChoice(
          item: itemById('s1_d2_02'),
          selectedChoice: 'd2_car+d2_plane',
        );
        expect(sameEndOk?.evaluatedScore, 1);

        // d2_03: different start (سمكة + بنت)
        final diffStartOk = Subscale1AiEvaluator.evaluateSelectionChoice(
          item: itemById('s1_d2_03'),
          selectedChoice: 'd2_fish+d2_girl',
        );
        expect(diffStartOk?.evaluatedScore, 1);

        // d2_04: different end (فانوس + بلح)
        final diffEndOk = Subscale1AiEvaluator.evaluateSelectionChoice(
          item: itemById('s1_d2_04'),
          selectedChoice: 'd2_lantern+d2_dates',
        );
        expect(diffEndOk?.evaluatedScore, 1);
      },
    );

    test('Stage C 4-card sound match and ship inside-word probe', () {
      final cupOk = Subscale1AiEvaluator.evaluateSelectionChoice(
        item: itemById('s1_d3_01'),
        selectedChoice: 'd3_cup',
      );
      expect(cupOk?.evaluatedScore, 1);

      final cupWrong = Subscale1AiEvaluator.evaluateSelectionChoice(
        item: itemById('s1_d3_01'),
        selectedChoice: 'd3_shirt',
      );
      expect(cupWrong?.evaluatedScore, 0);

      final shipSpoken = Subscale1AiEvaluator.evaluateAcousticObservation(
        item: itemById('s1_d3_03'),
        observation: const BlindAcousticObservation(
          speechDetected: true,
          speechDurationMs: 320,
          recognizedIpaTokens: ['x'],
          averageConfidence: 0.90,
        ),
      );
      expect(shipSpoken.evaluatedScore, 1);
      expect(shipSpoken.matchedChoiceId, 'ship_baakhira_yes');
    });

    test(
      'Stage D figure-ground rewards isolated phoneme and rejects full unisolated word',
      () {
        final dogItem = itemById('s1_d4_02'); // كلب -> /ك/

        final isolated = Subscale1AiEvaluator.evaluateAcousticObservation(
          item: dogItem,
          observation: const BlindAcousticObservation(
            speechDetected: true,
            speechDurationMs: 260,
            recognizedIpaTokens: ['k'],
            averageConfidence: 0.89,
          ),
        );
        expect(isolated.evaluatedScore, 1);

        final fullWordNotIsolated =
            Subscale1AiEvaluator.evaluateAcousticObservation(
              item: dogItem,
              observation: const BlindAcousticObservation(
                speechDetected: true,
                speechDurationMs: 520,
                recognizedIpaTokens: ['k', 'a', 'l', 'b'],
                averageConfidence: 0.91,
              ),
            );
        expect(fullWordNotIsolated.evaluatedScore, 0);
      },
    );
  });

  group(
    'Subscale1Cubit — Primary AI Evaluation + Specialist Override (Human-in-the-Loop)',
    () {
      test(
        'AI primary evaluation populates score, and Specialist override flags specialistOverridden',
        () async {
          final cubit = Subscale1Cubit(
            initialAssessment: makeAssessment(),
            recordingStarter: (_) async {},
            aiRecordingEvaluator: (item, currentChoice) async =>
                const Subscale1AiEvaluationResult(
                  evaluatedScore: 0,
                  isTechnicalRetry: false,
                  confidence: 0.78,
                  summaryAr: 'اقتراح الذكاء الاصطناعي: خطأ (0)',
                  rationaleAr: 'لم يتطابق النطق مع الهدف',
                ),
          );
          addTearDown(cubit.close);

          await cubit.jumpToScoredItem(0); // s1_d1_01
          await cubit.startInteractiveRecording();
          await cubit.stopInteractiveRecordingAndAnalyze();

          final afterAi = cubit.state.responseFor('s1_d1_01')!;
          expect(afterAi.aiEvaluatedScore, 0);
          expect(afterAi.examinerScore, 0);
          expect(afterAi.specialistOverridden, isFalse);
          expect(cubit.state.summary.confirmedScoredCount, 1);

          // Specialist reviews and overrides AI score from 0 -> 1
          await cubit.setExaminerScore(1);
          final afterOverride = cubit.state.responseFor('s1_d1_01')!;
          expect(afterOverride.aiEvaluatedScore, 0);
          expect(afterOverride.examinerScore, 1);
          expect(afterOverride.specialistOverridden, isTrue);
          expect(cubit.state.summary.totalRawScore, 1);

          // Specialist reverts back to AI score 0 -> specialistOverridden becomes false
          await cubit.setExaminerScore(0);
          expect(
            cubit.state.responseFor('s1_d1_01')!.specialistOverridden,
            isFalse,
          );
        },
      );

      test('a failed take keeps the score the specialist confirmed', () async {
        var take = 0;
        final cubit = Subscale1Cubit(
          initialAssessment: makeAssessment(),
          recordingStarter: (_) async {},
          aiRecordingEvaluator: (item, currentChoice) async => take++ == 0
              ? const Subscale1AiEvaluationResult(
                  evaluatedScore: 0,
                  isTechnicalRetry: false,
                  confidence: 0.7,
                  summaryAr: 'خطأ (0)',
                  rationaleAr: 'لم يتطابق النطق',
                )
              : const Subscale1AiEvaluationResult(
                  evaluatedScore: null,
                  isTechnicalRetry: true,
                  confidence: 0.0,
                  summaryAr: 'لم يُكتشف صوت',
                  rationaleAr: 'لم يُكتشف صوت كلام واضح',
                ),
        );
        addTearDown(cubit.close);

        await cubit.jumpToScoredItem(0);
        await cubit.startInteractiveRecording();
        await cubit.stopInteractiveRecordingAndAnalyze();
        await cubit.setExaminerScore(1);

        await cubit.startInteractiveRecording();
        await cubit.stopInteractiveRecordingAndAnalyze();
        final kept = cubit.state.responseFor('s1_d1_01')!;
        expect(kept.examinerScore, 1);
        expect(kept.specialistOverridden, isTrue);
        expect(kept.isTechnicalRetry, isFalse);
        expect(cubit.state.statusBannerMessage, contains('بقيت الدرجة'));
      });

      test(
        'Stage B selection auto-scores via AI rules and remains overridable by Specialist',
        () async {
          final cubit = Subscale1Cubit(initialAssessment: makeAssessment());
          addTearDown(cubit.close);

          final d2Index = Subscale1Catalog.scoredItems.indexWhere(
            (i) => i.itemId == 's1_d2_01',
          );
          await cubit.jumpToScoredItem(d2Index);
          await cubit.setSelectedChoice('d2_lantern+d2_mouse');

          final resp = cubit.state.responseFor('s1_d2_01')!;
          expect(resp.aiEvaluatedScore, 1);
          expect(resp.examinerScore, 1);
          expect(resp.specialistOverridden, isFalse);

          // Specialist overrides to 0
          await cubit.setExaminerScore(0);
          expect(cubit.state.responseFor('s1_d2_01')!.examinerScore, 0);
          expect(
            cubit.state.responseFor('s1_d2_01')!.specialistOverridden,
            isTrue,
          );
        },
      );
    },
  );

  group('Bundled Subscale 1 Words & Isolated Phonemes Audio Coverage', () {
    test(
      'all 24 Subscale 1 words and 22 isolated phonemes exist on disk and resolve cleanly',
      () {
        const subscaleWordScriptIds = [
          's1w_cap',
          's1w_eggs',
          's1w_cucumber',
          's1w_tuktuk',
          's1w_door',
          's1w_apples',
          's1w_car',
          's1w_lantern',
          's1w_mouse',
          's1w_plane',
          's1w_fish',
          's1w_girl',
          's1w_dates',
          's1w_book',
          's1w_cup',
          's1w_shirt',
          's1w_ship',
          's1w_safeena',
          's1w_duck',
          's1w_comb',
          's1w_dog',
          's1w_pyramid',
          's1w_elephant',
          's1w_fork',
        ];
        for (final id in subscaleWordScriptIds) {
          expect(
            File('assets/pronunciation/prompts/$id.wav').existsSync(),
            isTrue,
            reason: 'Missing WAV for $id',
          );
          final resolved = YasserPrompt.resolvePrompt(
            scriptId: id,
            arabicText: id,
          );
          expect(resolved?.assetPath, 'pronunciation/prompts/$id.wav');
        }

        const appPhonemes = [
          'ك',
          'ص',
          'خ',
          'ف',
          'ط',
          'م',
          'ب',
          'هـ',
          'ش',
          'س',
          'ر',
          'ق',
          'ل',
          'ج',
          'ز',
          'ت',
          'د',
          'ن',
          'ض',
          'ع',
          'ح',
          'ث',
        ];
        for (final ph in appPhonemes) {
          final scriptId = YasserPrompt.scriptIdForPhoneme('/$ph/');
          expect(scriptId, isNotNull, reason: 'No scriptId for phoneme $ph');
          expect(
            File('assets/pronunciation/prompts/$scriptId.wav').existsSync(),
            isTrue,
            reason: 'Missing phoneme WAV for $ph ($scriptId)',
          );
        }
      },
    );
  });
}
