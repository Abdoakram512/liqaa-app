import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/ai/audio_preprocessor.dart';
import 'package:liqaa_app/core/ai/phoneme_recognition_engine.dart';
import 'package:liqaa_app/core/ai/pronunciation_repository.dart';
import 'package:liqaa_app/core/ai/rnnoise_denoiser_engine.dart';
import 'package:liqaa_app/core/ai/silero_vad_engine.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_ai_evaluator.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/pronunciation_game/models/yasser_prompt.dart';

/// Runs bundled recordings through the same path the Subscale 1 screen uses
/// (Silero VAD → GTCRN → wav2vec2 → Subscale1AiEvaluator).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const preprocessor = AudioPreprocessor();
  late PronunciationRepository repo;

  setUpAll(() async {
    repo = PronunciationRepository(
      preprocessor: preprocessor,
      vadEngine: SileroVadEngine(
        modelPathOverride: 'assets/ai_models/silero/silero_vad.onnx',
      ),
      denoiserEngine: RnnoiseDenoiserEngine(
        preprocessor: preprocessor,
        modelPathOverride: 'assets/ai_models/gtcrn/gtcrn_simple.onnx',
      ),
      phonemeEngine: PhonemeRecognitionEngine(
        preprocessor: preprocessor,
        modelPathOverride: 'assets/ai_models/wav2vec2_espeak/model_q4f16.onnx',
        vocabPathOverride: 'assets/ai_models/wav2vec2_espeak/vocab.json',
      ),
    );
    await repo.initializeForSpeechAnalysis();
  });

  tearDownAll(() async {
    await repo.disposeWorker();
    repo.vadEngine.dispose();
    repo.denoiserEngine.dispose();
    repo.phonemeEngine.dispose();
  });

  Subscale1ItemSpec item(String id) =>
      Subscale1Catalog.scoredItems.firstWhere((i) => i.itemId == id);

  Future<Subscale1AiEvaluationResult> evaluate(
    String itemId,
    String wavPath,
  ) async {
    final obs = await repo.observeAcousticUtterance(
      rawAudioBytes: Uint8List.fromList(File(wavPath).readAsBytesSync()),
    );
    final result = Subscale1AiEvaluator.evaluateAcousticObservation(
      item: item(itemId),
      observation: obs,
    );
    // ignore: avoid_print
    print(
      '[S1 AUDIO] $itemId ← ${wavPath.split('/').last}: '
      'speech=${obs.speechDetected} ipa=${obs.recognizedIpaTokens.join()} '
      'score=${result.evaluatedScore} retry=${result.isTechnicalRetry}',
    );
    return result;
  }

  String prompt(String id) => 'assets/pronunciation/prompts/$id.wav';
  String phoneme(Subscale1ItemSpec spec) =>
      prompt(YasserPrompt.scriptIdForPhoneme(spec.targetPhonemeDisplay!)!);

  test(
    'silence and noise are technical retries, never a zero',
    () async {
      for (final clip in ['silence', 'white_noise']) {
        final r = await evaluate('s1_d1_01', 'assets/audio_samples/$clip.wav');
        expect(r.isTechnicalRetry, isTrue, reason: clip);
        expect(r.evaluatedScore, isNull, reason: clip);
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'Stage A: naming the pictured word scores 1, another word 0',
    () async {
      const words = {
        's1_d1_01': 's1w_cucumber',
        's1_d1_02': 's1w_tuktuk',
        's1_d1_03': 's1w_door',
        's1_d1_04': 's1w_apples',
      };
      for (final MapEntry(key: id, value: word) in words.entries) {
        expect(
          (await evaluate(id, prompt(word))).evaluatedScore,
          1,
          reason: id,
        );
      }
      // «باب» said for the cucumber picture.
      expect(
        (await evaluate('s1_d1_01', prompt('s1w_door'))).evaluatedScore,
        0,
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'Stage C: the spoken matching picture scores 1',
    () async {
      const words = {
        's1_d3_01': 's1w_cup',
        's1_d3_02': 's1w_shirt',
        's1_d3_03': 's1w_ship',
        's1_d3_04': 's1w_duck',
      };
      for (final MapEntry(key: id, value: word) in words.entries) {
        expect(
          (await evaluate(id, prompt(word))).evaluatedScore,
          1,
          reason: id,
        );
      }
      // «بطة» said for the /ك/ item.
      expect(
        (await evaluate('s1_d3_01', prompt('s1w_duck'))).evaluatedScore,
        0,
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'Stage D: an isolated target sound scores 1, the whole word 0',
    () async {
      // Isolated sound → 1. /م/ (heard as «yn»), /ف/ and /ش/ (no tokens) are
      // left out: the recognizer does not resolve them in isolation, so they
      // fall to the specialist (/ف/ and /ش/ come back as technical retries).
      for (final id in ['s1_d4_02', 's1_d4_03', 's1_d4_04']) {
        expect(
          (await evaluate(id, phoneme(item(id)))).evaluatedScore,
          1,
          reason: id,
        );
      }
      for (final id in ['s1_d4_05', 's1_d4_06']) {
        expect(
          (await evaluate(id, phoneme(item(id)))).isTechnicalRetry,
          isTrue,
          reason: id,
        );
      }
      // Whole word (figure not separated from ground) → 0. «فيل» is left out:
      // the recognizer drops its /l/, so it is indistinguishable from /ف/.
      const wholeWords = {
        's1_d4_01': 's1w_comb',
        's1_d4_02': 's1w_dog',
        's1_d4_03': 's1w_duck',
        's1_d4_04': 's1w_pyramid',
        's1_d4_06': 's1w_fork',
      };
      for (final MapEntry(key: id, value: word) in wholeWords.entries) {
        expect(
          (await evaluate(id, prompt(word))).evaluatedScore,
          0,
          reason: id,
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
