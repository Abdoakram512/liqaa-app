import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_interaction_engine.dart';
import 'package:liqaa_app/core/widgets/yasser_avatar.dart';
import 'package:liqaa_app/core/widgets/yasser_character.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/assessment/presentation/cubits/subscale1_cubit.dart';
import 'package:liqaa_app/features/assessment/presentation/views/subscale1_assessment_view.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    YasserCharacter.enableRiveRuntime = false;
    YasserAvatar.enableRepeatingAnimations = false;
    YasserInteractionEngine.enableBlinkTimer = false;
  });

  tearDown(() {
    YasserCharacter.enableRiveRuntime = true;
    YasserAvatar.enableRepeatingAnimations = true;
    YasserInteractionEngine.enableBlinkTimer = true;
  });
  test(
    'subscale1 audio manifest references real WAV files with zero unscored/spoiler policy violations',
    () {
      final manifestFile = File(
        'assets/assessment/subscale1_audio_manifest.json',
      );
      expect(manifestFile.existsSync(), isTrue);

      final decoded =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      final policy = decoded['policy'] as Map<String, dynamic>;
      expect(policy['no_scored_word_spoilers_in_d1_d2'], isTrue);
      expect(
        policy['isolated_phoneme_tts_prohibited_without_specialist_validation'],
        isTrue,
      );
      expect(policy['on_device_recording_only_no_cloud_upload'], isTrue);

      final assets = (decoded['assets'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(assets.length, 57);
      const allowedStatuses = {
        'validated_non_scored_narration',
        'bundled_verified_v4_specialist_reviewable',
      };
      for (final a in assets) {
        expect(File(a['file_path'] as String).existsSync(), isTrue);
        expect(allowedStatuses.contains(a['validation_status']), isTrue);
      }
    },
  );

  test(
    'interactive recording handles consecutive attempts, stop/restart, permission denial, empty failure recovery & preserves examiner score',
    () async {
      var startCalls = 0;
      var stopCalls = 0;
      var cancelCalls = 0;
      var failNextStart = false;
      var failNextStop = false;

      final assessment = AssessmentRecord(
        id: 'assess_audio',
        caseId: 'case_audio',
        caseName: 'يوسف',
        assessmentDate: DateTime(2026, 12, 3),
        subscaleResults: SubscaleResultEntry.emptyDefaults(),
        createdAt: DateTime(2026, 12, 3),
        updatedAt: DateTime(2026, 12, 3),
      );

      final cubit = Subscale1Cubit(
        initialAssessment: assessment,
        recordingStarter: (item) async {
          startCalls++;
          if (failNextStart) {
            failNextStart = false;
            throw StateError('Microphone permission denied');
          }
        },
        recordingStopper: (item) async {
          stopCalls++;
          if (failNextStop) {
            failNextStop = false;
            throw StateError('Empty WAV capture');
          }
          return 'رصد أعمى: /x i j aː r/ • 0.50 ثانية';
        },
        recordingCanceller: () async {
          cancelCalls++;
        },
      );

      await cubit.jumpToScoredItem(0);

      // 1. Permission denial leaves state non-recording with error banner
      failNextStart = true;
      await cubit.startInteractiveRecording();
      expect(cubit.state.isRecordingAudio, isFalse);
      expect(
        cubit.state.statusBannerMessage,
        contains('Microphone permission denied'),
      );

      // 2. Clean Start -> Stop & Analyze -> sets advisory summary, NEVER touches score
      await cubit.startInteractiveRecording();
      expect(cubit.state.isRecordingAudio, isTrue);
      await cubit.stopInteractiveRecordingAndAnalyze();
      expect(cubit.state.isRecordingAudio, isFalse);
      expect(cubit.state.isObservingAudio, isFalse);
      expect(
        cubit.state.responseFor('s1_d1_01')?.acousticSummary,
        contains('/x i j aː r/'),
      );
      expect(cubit.state.responseFor('s1_d1_01')?.examinerScore, isNull);

      // 3. Examiner sets score = 0; subsequent empty WAV stop error MUST preserve score = 0
      await cubit.setExaminerScore(0);
      failNextStop = true;
      await cubit.startInteractiveRecording();
      await cubit.stopInteractiveRecordingAndAnalyze();
      expect(cubit.state.isRecordingAudio, isFalse);
      expect(cubit.state.responseFor('s1_d1_01')?.examinerScore, 0);

      // 4. Switching item while recording cancels active capture cleanly
      await cubit.startInteractiveRecording();
      expect(cubit.state.isRecordingAudio, isTrue);
      await cubit.jumpToScoredItem(1);
      expect(cubit.state.isRecordingAudio, isFalse);
      expect(cancelCalls, greaterThanOrEqualTo(1));

      // 5. Closing cubit while recording cancels active capture cleanly
      await cubit.startInteractiveRecording();
      expect(cubit.state.isRecordingAudio, isTrue);
      await cubit.close();
      expect(startCalls, 5);
      expect(stopCalls, 2);
      expect(cancelCalls, greaterThanOrEqualTo(2));
    },
  );

  testWidgets(
    'app pause / widget disposal cancels active interactive recording cleanly',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      var cancelledOnPauseOrDispose = 0;

      final assessment = AssessmentRecord(
        id: 'assess_lifecycle',
        caseId: 'case_lifecycle',
        caseName: 'سلمى',
        assessmentDate: DateTime(2026, 12, 3),
        subscaleResults: SubscaleResultEntry.emptyDefaults(),
        createdAt: DateTime(2026, 12, 3),
        updatedAt: DateTime(2026, 12, 3),
      );

      final cubit = Subscale1Cubit(
        initialAssessment: assessment,
        recordingStarter: (_) async {},
        recordingStopper: (_) async => 'OK',
        recordingCanceller: () async {
          cancelledOnPauseOrDispose++;
        },
      );
      addTearDown(cubit.close);

      await cubit.jumpToScoredItem(0);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: BlocProvider<Subscale1Cubit>.value(
              value: cubit,
              child: const Subscale1AssessmentView(
                caseId: 'case_lifecycle',
                caseName: 'سلمى',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('تسجيل الصوت'));
      await tester.tap(find.text('تسجيل الصوت'));
      await tester.pump();
      expect(cubit.state.isRecordingAudio, isTrue);

      // Simulate app entering background
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      expect(cubit.state.isRecordingAudio, isFalse);
      expect(cancelledOnPauseOrDispose, 1);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      // Start again, then navigate away (dispose widget tree)
      await tester.tap(find.text('تسجيل الصوت'));
      await tester.pump();
      expect(cubit.state.isRecordingAudio, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(cubit.state.isRecordingAudio, isFalse);
      expect(cancelledOnPauseOrDispose, 2);
      expect(Subscale1Catalog.scoredItems.length, 18);
    },
  );
}
