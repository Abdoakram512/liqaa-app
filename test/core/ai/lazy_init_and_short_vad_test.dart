import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/ai/pronunciation_repository.dart';
import 'package:liqaa_app/core/ai/silero_vad_engine.dart';
import 'package:liqaa_app/features/pronunciation_game/models/yasser_prompt.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'new ElevenLabs map & transition audio prompts resolve and exist on disk',
    () {
      for (final alias in const [
        'map_welcome_word_awareness',
        'map_coming_soon_cue',
        's1_intro_friendly',
        's1_training_to_scored',
        's1_completion_praise',
        'paps2_welcome_scale',
        's1_stage_b_intro',
        's1_stage_c_intro',
        's1_stage_d_intro',
        'yasser_mic_prompt',
        's1_stage_complete_praise',
        'onboarding_paps_welcome',
        'onboarding_paps_explore',
        'onboarding_paps_ready',
        'yasser_praise_1',
        'yasser_praise_2',
        'yasser_praise_3',
        'yasser_praise_4',
        'yasser_retry_1',
        'yasser_retry_2',
        'yasser_tap_1',
        'yasser_tap_2',
      ]) {
        final relPath = YasserPrompt.bundledAssetPathForScript(alias);
        expect(relPath, isNotNull, reason: 'Missing alias $alias');
        expect(File('assets/$relPath').existsSync(), true);
        final resolved = YasserPrompt.resolvePrompt(
          scriptId: alias,
          arabicText: 'أهلاً بك',
        );
        expect(resolved, isNotNull);
        expect(resolved!.cues.length, greaterThan(1));
      }
    },
  );

  test(
    'SileroVadEngine preserves word 80ms default & detects >=60ms isolated bursts while rejecting silence',
    () async {
      final vad = SileroVadEngine();
      expect(vad.minSpeechDurationMs, 80);
      await vad.initialize();

      // Digital silence -> rejected
      final silence = Float32List(16000);
      expect(vad.analyzeForShortPhoneme(silence).speechDetected, false);

      // Brief 65 ms (1040-sample) isolated consonant/voiced burst inside 1s buffer -> preserved
      final burst = Float32List(16000);
      for (int i = 4000; i < 5040; i++) {
        burst[i] = 0.25 * math.sin(2 * math.pi * 240.0 * i / 16000.0);
      }
      final shortRes = vad.analyzeForShortPhoneme(burst);
      expect(shortRes.speechDetected, true);
      expect(shortRes.trimmedSamples, isNotNull);
    },
  );

  test(
    'PronunciationRepository lazy speech-analysis skips Whisper Tiny & observes blind IPA',
    () async {
      final repo = PronunciationRepository(useBackgroundWorker: false);
      await repo.initializeForSpeechAnalysis();

      expect(repo.isSpeechAnalysisReady, true);
      expect(
        repo.sttEngine.isInitialized,
        false,
        reason: 'Speech/phoneme analysis must not preload Whisper Tiny',
      );
      expect(repo.phonemeEngine.isNativeAvailable, true);

      final wavBytes = File(
        'assets/pronunciation/prompts/kora.wav',
      ).readAsBytesSync();
      final obs = await repo.observeAcousticUtterance(rawAudioBytes: wavBytes);
      expect(obs.errorMessage, isNull);
      expect(obs.speechDetected, true);
      expect(obs.recognizedIpaTokens, isNotEmpty);
      expect(obs.displaySummaryAr, contains('رصد أعمى:'));
    },
  );
}
