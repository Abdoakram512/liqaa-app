import 'package:flutter/foundation.dart';

import 'audio_preprocessor.dart';
import 'rnnoise_denoiser_engine.dart';
import 'silero_vad_engine.dart';

/// Which synchronous front-end stage ended the pipeline.
enum SpeechFrontEndOutcome {
  ok,
  invalidFormat,
  distorted,
  digitalSilence,
  vadUnavailable,
  vadError,
  noSpeech,
  weakSignal,
  denoiseFailed,
}

/// Outcome of the CPU-heavy speech front end (WAV decode → Silero VAD → GTCRN).
///
/// Carries only plain values so it can cross isolate ports. [samples] is the
/// audio handed to phoneme recognition and is only set when [outcome] is
/// [SpeechFrontEndOutcome.ok]; it is not sent back from the worker isolate.
class SpeechFrontEndResult {
  final SpeechFrontEndOutcome outcome;
  final Float32List? samples;
  final String? detail;
  final double rawPeak;
  final double rawRms;
  final double rawSnr;
  final double speechRms;
  final int vadDurationMs;
  final bool denoiserNative;

  const SpeechFrontEndResult({
    required this.outcome,
    this.samples,
    this.detail,
    this.rawPeak = 0.0,
    this.rawRms = 0.0,
    this.rawSnr = 0.0,
    this.speechRms = 0.0,
    this.vadDurationMs = 0,
    this.denoiserNative = false,
  });

  bool get isOk => outcome == SpeechFrontEndOutcome.ok;

  Map<String, Object?> toMessage() => {
    'outcome': outcome.index,
    'detail': detail,
    'rawPeak': rawPeak,
    'rawRms': rawRms,
    'rawSnr': rawSnr,
    'speechRms': speechRms,
    'vadDurationMs': vadDurationMs,
    'denoiserNative': denoiserNative,
  };

  factory SpeechFrontEndResult.fromMessage(Map<dynamic, dynamic> m) {
    return SpeechFrontEndResult(
      outcome: SpeechFrontEndOutcome.values[m['outcome'] as int],
      detail: m['detail'] as String?,
      rawPeak: (m['rawPeak'] as num?)?.toDouble() ?? 0.0,
      rawRms: (m['rawRms'] as num?)?.toDouble() ?? 0.0,
      rawSnr: (m['rawSnr'] as num?)?.toDouble() ?? 0.0,
      speechRms: (m['speechRms'] as num?)?.toDouble() ?? 0.0,
      vadDurationMs: m['vadDurationMs'] as int? ?? 0,
      denoiserNative: m['denoiserNative'] as bool? ?? false,
    );
  }
}

/// The synchronous signal-processing stages shared by the main isolate and
/// `AiInferenceWorker`, so both paths make the same decisions for every input.
abstract final class SpeechFrontEnd {
  /// Front end of `PronunciationRepository.evaluateAudio` (word-level VAD).
  static SpeechFrontEndResult runEvaluation({
    required Uint8List rawAudioBytes,
    required AudioPreprocessor preprocessor,
    required SileroVadEngine vadEngine,
    required RnnoiseDenoiserEngine denoiserEngine,
    bool? overrideDenoise,
  }) {
    // 1. WAV validation, downmix & resampling to 16kHz mono Float32
    late final PreprocessedAudio audio;
    try {
      audio = preprocessor.preprocessWav(
        rawAudioBytes,
        targetSampleRate: 16000,
      );
    } on InvalidAudioFormatException catch (e) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.invalidFormat,
        detail: e.message,
      );
    }

    final Float32List samples = preprocessor.removeDcOffset(audio.samples);
    final double rawRms = preprocessor.calculateRms(samples);
    final double rawPeak = preprocessor.calculatePeak(samples);
    final double rawSnr = preprocessor.estimateSnrDb(samples);

    // Extreme distortion / constant high-energy noise check
    if (rawSnr < 2.0 && rawRms > 0.08) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.distorted,
        rawPeak: rawPeak,
        rawRms: rawRms,
        rawSnr: rawSnr,
      );
    }

    // Reject only dead digital silence before VAD
    if (rawPeak < 0.002) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.digitalSilence,
        rawPeak: rawPeak,
        rawRms: rawRms,
        rawSnr: rawSnr,
      );
    }

    // 2. Silero VAD on the unscaled DC-removed signal
    if (!vadEngine.isNativeAvailable) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.vadUnavailable,
        detail: vadEngine.lastError,
      );
    }

    final VadAnalysisResult vad = vadEngine.analyze(samples);
    if (vad.errorMessage != null) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.vadError,
        detail: vad.errorMessage,
      );
    }

    if (!vad.speechDetected ||
        vad.trimmedSamples == null ||
        vad.trimmedSamples!.isEmpty) {
      return const SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.noSpeech,
      );
    }

    Float32List speechSamples = vad.trimmedSamples!;
    final double speechRms = preprocessor.calculateRms(speechSamples);
    if (speechRms < 0.0015) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.weakSignal,
        speechRms: speechRms,
      );
    }
    if (speechRms < 0.05) {
      speechSamples = preprocessor.normalizePeak(
        speechSamples,
        targetPeak: 0.7,
      );
    }

    // 3. GTCRN neural enhancement (heavy noise only) or explicit bypass
    final bool prevDenoiseEnabled = denoiserEngine.enabled;
    final bool enableDenoise =
        overrideDenoise ?? (prevDenoiseEnabled && rawSnr < 14.0);
    denoiserEngine.enabled = enableDenoise;
    late final DenoiseResult denoise;
    try {
      denoise = denoiserEngine.process(speechSamples);
    } finally {
      denoiserEngine.enabled = prevDenoiseEnabled;
    }
    if (!denoise.hasValidAudio) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.denoiseFailed,
        detail: denoise.errorMessage,
        denoiserNative: denoiserEngine.isNativeAvailable,
      );
    }

    return SpeechFrontEndResult(
      outcome: SpeechFrontEndOutcome.ok,
      samples: denoise.processedSamples,
      rawPeak: rawPeak,
      rawRms: rawRms,
      rawSnr: rawSnr,
      speechRms: speechRms,
      vadDurationMs: vad.durationMs,
      denoiserNative: denoiserEngine.isNativeAvailable,
    );
  }

  /// Front end of `PronunciationRepository.observeAcousticUtterance`
  /// (short-phoneme VAD, conditional GTCRN).
  static SpeechFrontEndResult runObservation({
    required Uint8List rawAudioBytes,
    required AudioPreprocessor preprocessor,
    required SileroVadEngine vadEngine,
    required RnnoiseDenoiserEngine denoiserEngine,
  }) {
    late final PreprocessedAudio audio;
    try {
      audio = preprocessor.preprocessWav(
        rawAudioBytes,
        targetSampleRate: 16000,
      );
    } on InvalidAudioFormatException catch (e) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.invalidFormat,
        detail: e.message,
      );
    }

    final Float32List samples = preprocessor.removeDcOffset(audio.samples);
    if (preprocessor.calculatePeak(samples) < 0.002) {
      return const SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.digitalSilence,
      );
    }
    if (!vadEngine.isNativeAvailable) {
      return SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.vadUnavailable,
        detail: vadEngine.lastError,
      );
    }

    final VadAnalysisResult vad = vadEngine.analyzeForShortPhoneme(samples);
    if (!vad.speechDetected ||
        vad.trimmedSamples == null ||
        vad.trimmedSamples!.isEmpty) {
      return const SpeechFrontEndResult(
        outcome: SpeechFrontEndOutcome.noSpeech,
      );
    }

    Float32List activeSamples = vad.trimmedSamples!;
    final double rawSnr = preprocessor.estimateSnrDb(samples);
    final double rms = preprocessor.calculateRms(activeSamples);
    if (rms < 0.05 && rms >= 0.0015) {
      activeSamples = preprocessor.normalizePeak(
        activeSamples,
        targetPeak: 0.7,
      );
    }

    final bool prevDenoise = denoiserEngine.enabled;
    denoiserEngine.enabled = prevDenoise && rawSnr < 14.0;
    try {
      final denoise = denoiserEngine.process(activeSamples);
      if (denoise.hasValidAudio) {
        activeSamples = denoise.processedSamples;
      }
    } finally {
      denoiserEngine.enabled = prevDenoise;
    }

    return SpeechFrontEndResult(
      outcome: SpeechFrontEndOutcome.ok,
      samples: activeSamples,
      rawSnr: rawSnr,
      speechRms: rms,
      vadDurationMs: vad.durationMs,
      denoiserNative: denoiserEngine.isNativeAvailable,
    );
  }
}
