import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/ai/pronunciation_repository.dart';
import 'package:liqaa_app/features/assessment/presentation/cubits/subscale1_cubit.dart';
import 'package:liqaa_app/features/assessment/presentation/views/subscale1_assessment_view.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/world/data/child_world_repository.dart';
import 'package:liqaa_app/features/world/presentation/cubits/child_world_cubit.dart';
import 'package:liqaa_app/features/world/presentation/views/world_map_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ONNX lazy init, cold/warm Wav2Vec2 inference & 10-cycle stability benchmark',
    () async {
      final rssBefore = ProcessInfo.currentRss;
      final swLazy = Stopwatch()..start();
      final repo = PronunciationRepository(useBackgroundWorker: false);
      await repo.initializeForSpeechAnalysis();
      swLazy.stop();

      final koraWav = File(
        'assets/pronunciation/prompts/kora.wav',
      ).readAsBytesSync();
      final targetWord = repo.vocabulary.firstWhere((w) => w.id == 'word_kora');

      final swCold = Stopwatch()..start();
      final coldRes = await repo.evaluateAudio(
        rawAudioBytes: koraWav,
        targetWord: targetWord,
      );
      swCold.stop();
      expect(coldRes.recognizedPhonemes, isNotEmpty);

      final warmLatencies = <int>[];
      for (int i = 0; i < 10; i++) {
        final swWarm = Stopwatch()..start();
        final res = await repo.evaluateAudio(
          rawAudioBytes: koraWav,
          targetWord: targetWord,
        );
        swWarm.stop();
        warmLatencies.add(swWarm.elapsedMilliseconds);
        expect(res.recognizedPhonemes, isNotEmpty);
      }

      final rssAfterSpeechInit = ProcessInfo.currentRss;
      final warmMeanMs =
          warmLatencies.reduce((a, b) => a + b) / warmLatencies.length;
      warmLatencies.sort();
      final warmMedianMs = warmLatencies[warmLatencies.length ~/ 2];

      debugPrint(
        '[BENCHMARK_ONNX] lazyInitMs=${swLazy.elapsedMilliseconds} '
        'coldEvalMs=${swCold.elapsedMilliseconds} '
        'warmMeanMs=${warmMeanMs.toStringAsFixed(1)} '
        'warmMedianMs=$warmMedianMs '
        'rssBeforeMB=${(rssBefore / (1024 * 1024)).toStringAsFixed(1)} '
        'rssAfterMB=${(rssAfterSpeechInit / (1024 * 1024)).toStringAsFixed(1)} '
        'whisperLoaded=${repo.sttEngine.isInitialized}',
      );
      expect(repo.sttEngine.isInitialized, false);
    },
  );

  testWidgets(
    'WorldMapView and Subscale1AssessmentView build & frame timings',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final worldCubit = ChildWorldCubit(ChildWorldRepository(prefs));
      addTearDown(worldCubit.close);

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);

      final swMap = Stopwatch()..start();
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: BlocProvider<ChildWorldCubit>.value(
                value: worldCubit,
                child: const MediaQuery(
                  data: MediaQueryData(
                    size: Size(390, 844),
                    disableAnimations: true,
                  ),
                  child: Scaffold(body: WorldMapView()),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      swMap.stop();

      final s1Cubit = Subscale1Cubit(
        initialAssessment: AssessmentRecord(
          id: 'bench_a',
          caseId: 'bench_c',
          caseName: 'حالة قياس',
          assessmentDate: DateTime(2026, 12, 3),
          subscaleResults: SubscaleResultEntry.emptyDefaults(),
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      addTearDown(s1Cubit.close);

      final swSub1 = Stopwatch()..start();
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: BlocProvider<Subscale1Cubit>.value(
              value: s1Cubit,
              child: const Subscale1AssessmentView(caseId: 'bench_c'),
            ),
          ),
        ),
      );
      await tester.pump();
      swSub1.stop();

      debugPrint(
        '[BENCHMARK_UI] worldMapFirstFrameMs=${swMap.elapsedMilliseconds} '
        'subscale1FirstFrameMs=${swSub1.elapsedMilliseconds}',
      );
    },
  );
}
