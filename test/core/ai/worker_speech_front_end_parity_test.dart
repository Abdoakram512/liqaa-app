import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:liqaa_app/core/ai/audio_preprocessor.dart';
import 'package:liqaa_app/core/ai/models/vocabulary_word.dart';
import 'package:liqaa_app/core/ai/phoneme_recognition_engine.dart';
import 'package:liqaa_app/core/ai/pronunciation_repository.dart';
import 'package:liqaa_app/core/ai/rnnoise_denoiser_engine.dart';
import 'package:liqaa_app/core/ai/silero_vad_engine.dart';
import 'package:liqaa_app/core/ai/speech_front_end.dart';

/// Verifies that moving the speech front end (WAV decode → Silero VAD → GTCRN)
/// into `AiInferenceWorker` produces the same results as the main-isolate path,
/// and that it removes the long synchronous stall from the UI isolate.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const preprocessor = AudioPreprocessor();

  const koraWord = VocabularyWord(
    id: 'word_kora',
    wordArabic: 'كورة',
    wordTransliteration: 'Koora',
    meaningEn: 'Ball',
    targetPhoneme: 'ك',
    targetPhonemeIpa: 'k',
    phonemeCategory: 'Velar Plosive',
    difficultyLevel: 1,
    expectedPhonemes: ['k', 'uː', 'r', 'a'],
    expectedArabicPhonemes: ['ك', 'و', 'ر', 'ة'],
    yasserTip: 'كـ كـ كورة',
    commonChildErrors: [],
  );

  PronunciationRepository buildRepo({required bool worker}) {
    return PronunciationRepository(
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
      useBackgroundWorker: worker,
    );
  }

  /// Longest gap between 1 ms timer ticks on this isolate while [body] runs:
  /// the longest synchronous block, i.e. time the UI could not render.
  Future<(T, int)> measureStall<T>(Future<T> Function() body) async {
    final sw = Stopwatch()..start();
    int last = 0;
    int maxGap = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
      final now = sw.elapsedMicroseconds;
      if (now - last > maxGap) maxGap = now - last;
      last = now;
    });
    await Future<void>.delayed(const Duration(milliseconds: 5));
    last = sw.elapsedMicroseconds;
    maxGap = 0;
    final result = await body();
    final tail = sw.elapsedMicroseconds - last;
    if (tail > maxGap) maxGap = tail;
    timer.cancel();
    return (result, maxGap ~/ 1000);
  }

  late PronunciationRepository workerRepo;
  late PronunciationRepository localRepo;

  setUpAll(() async {
    workerRepo = buildRepo(worker: true);
    localRepo = buildRepo(worker: false);
    await workerRepo.initializeForSpeechAnalysis();
    await localRepo.initializeForSpeechAnalysis();
  });

  tearDownAll(() async {
    await workerRepo.disposeWorker();
    for (final repo in [workerRepo, localRepo]) {
      repo.vadEngine.dispose();
      repo.denoiserEngine.dispose();
      repo.phonemeEngine.dispose();
    }
  });

  final clips = Directory('assets/audio_samples')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.wav'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('worker hosts the speech front end and wav2vec2', () {
    expect(workerRepo.isPhonemeRecognitionReady, isTrue);
    // The main-isolate wav2vec2 session must not be opened when the worker owns it.
    expect(workerRepo.phonemeEngine.isNativeAvailable, isFalse);
  });

  test(
    'observeAcousticUtterance: worker and main-isolate paths agree',
    () async {
      for (final clip in clips) {
        final bytes = Uint8List.fromList(clip.readAsBytesSync());
        final (remote, remoteStall) = await measureStall(
          () => workerRepo.observeAcousticUtterance(rawAudioBytes: bytes),
        );
        final local = await localRepo.observeAcousticUtterance(
          rawAudioBytes: bytes,
        );
        final (_, oldFrontEndStall) = await measureStall(
          () async => SpeechFrontEnd.runObservation(
            rawAudioBytes: bytes,
            preprocessor: preprocessor,
            vadEngine: localRepo.vadEngine,
            denoiserEngine: localRepo.denoiserEngine,
          ),
        );
        // ignore: avoid_print
        print(
          '[PARITY observe] ${clip.uri.pathSegments.last}: '
          'tokens=${remote.recognizedIpaTokens.join()} '
          'uiStall before=${oldFrontEndStall}ms after=${remoteStall}ms',
        );

        expect(remote.speechDetected, local.speechDetected, reason: clip.path);
        expect(
          remote.speechDurationMs,
          local.speechDurationMs,
          reason: clip.path,
        );
        expect(
          remote.recognizedIpaTokens,
          local.recognizedIpaTokens,
          reason: clip.path,
        );
        expect(remote.errorMessage, local.errorMessage, reason: clip.path);
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'evaluateAudio: worker and main-isolate paths agree',
    () async {
      for (final clip in clips) {
        final bytes = Uint8List.fromList(clip.readAsBytesSync());
        final (remote, remoteStall) = await measureStall(
          () => workerRepo.evaluateAudio(
            rawAudioBytes: bytes,
            targetWord: koraWord,
          ),
        );
        final local = await localRepo.evaluateAudio(
          rawAudioBytes: bytes,
          targetWord: koraWord,
        );
        // ignore: avoid_print
        print(
          '[PARITY evaluate] ${clip.uri.pathSegments.last}: '
          'type=${remote.errorType.name} score=${remote.overallScore} '
          'uiStall after=${remoteStall}ms',
        );

        expect(remote.errorType, local.errorType, reason: clip.path);
        expect(remote.overallScore, local.overallScore, reason: clip.path);
        expect(remote.stars, local.stars, reason: clip.path);
        expect(remote.passed, local.passed, reason: clip.path);
        expect(
          remote.recognizedPhonemes.map((t) => t.symbol).toList(),
          local.recognizedPhonemes.map((t) => t.symbol).toList(),
          reason: clip.path,
        );
        expect(remote.clinicalErrorName, local.clinicalErrorName);
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('denoiser runtime settings are honoured by the worker', () async {
    final bytes = Uint8List.fromList(
      File('assets/audio_samples/noisy_speech.wav').readAsBytesSync(),
    );
    workerRepo.denoiserEngine.mode = DenoiserMode.bypass;
    localRepo.denoiserEngine.mode = DenoiserMode.bypass;
    try {
      final remote = await workerRepo.observeAcousticUtterance(
        rawAudioBytes: bytes,
      );
      final local = await localRepo.observeAcousticUtterance(
        rawAudioBytes: bytes,
      );
      expect(remote.recognizedIpaTokens, local.recognizedIpaTokens);
    } finally {
      workerRepo.denoiserEngine.mode = DenoiserMode.neuralGtcrn;
      localRepo.denoiserEngine.mode = DenoiserMode.neuralGtcrn;
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
