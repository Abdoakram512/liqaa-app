import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../animation/yasser/yasser_viseme.dart';
import '../widgets/yasser_tactile_surface.dart';
import '../../features/pronunciation_game/models/yasser_prompt.dart';

/// Gentle, child-friendly harmonic sound effect categories.
enum YasserSfx {
  buttonTap,
  pageTransition,
  activitySelect,
  recordStart,
  recordStop,
  retryGentle,
  starReward,
  sessionComplete,
}

/// Catalog of Yasser's Egyptian Arabic conversational voice lines.
///
/// Word prompts with bundled studio WAVs (`word_kora`, `word_samaka`) play
/// real pre-recorded audio with cue-synced visemes. Conversational lines whose
/// studio WAVs have not yet been recorded degrade gracefully to warm speech
/// bubble copy + gentle harmonic cue without calling paid runtime TTS APIs.
enum YasserVoiceCue {
  welcomeHero(arabicText: 'أهلاً بيك! أنا ياسر، يلا نلعب بالأصوات سوا!'),
  listenExampleFirst(
    arabicText: 'اسمع الكلمة من ياسر الأول، وبعدها قولها بصوتك الجميل!',
  ),
  yourTurnSpeak(arabicText: 'دلوقتي دورك! اضغط على المايك وقول الكلمة براحتك.'),
  praiseBravo(arabicText: 'يا سلام عليك! صوتك طالع واضح وجميل قوي!'),
  retrySupportive(
    arabicText: 'قريب أوي! تعالَ نسمع الكلمة ونجرب تاني بالراحة.',
  ),
  silenceHint(arabicText: 'مسمعتش صوتك كويس.. قرّب شوية من المايك وجرّب تاني!'),
  noiseHint(arabicText: 'فيه دوشة حوالينا.. يلا نجرب في مكان أهدى شوية!'),
  sessionCompleted(arabicText: 'الله ينوّر عليك! خلصت جلسة التدريب بنجاح!');

  final String arabicText;

  const YasserVoiceCue({required this.arabicText});
}

/// Centralized coordinator for Yasser's voice prompts, gentle UI sound effects,
/// haptic preferences, app-lifecycle interruption cleanup, and strict
/// mutual exclusion with active microphone capture.
class YasserAudioCoordinator extends ChangeNotifier
    with WidgetsBindingObserver {
  static const String prefVoiceEnabled = 'yasser_audio_voice_enabled';
  static const String prefSfxEnabled = 'yasser_audio_sfx_enabled';
  static const String prefHapticsEnabled = 'yasser_audio_haptics_enabled';

  final SharedPreferences? _prefs;
  final AudioPlayer? _voicePlayer;
  final AudioPlayer? _sfxPlayer;
  final bool _enablePlatformAudio;

  final Map<YasserSfx, Uint8List> _synthesizedSfxCache = {};

  bool _voiceEnabled = true;
  bool _sfxEnabled = true;
  bool _hapticsEnabled = true;
  bool _isRecordingActive = false;
  bool _isPlayingVoice = false;
  bool _isStartingVoice = false;
  bool _disposed = false;
  int _voiceGeneration = 0;
  Future<void>? _audioContextReady;

  YasserPrompt? _activePrompt;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _voiceStateSub;
  final Set<Future<void> Function()> _externalRecordingStopHooks = {};

  final ValueNotifier<YasserViseme> visemeNotifier =
      ValueNotifier<YasserViseme>(YasserViseme.rest);

  YasserAudioCoordinator({
    SharedPreferences? prefs,
    AudioPlayer? voicePlayer,
    AudioPlayer? sfxPlayer,
    bool enablePlatformAudio = true,
    bool observeAppLifecycle = true,
  }) : _prefs = prefs,
       _voicePlayer =
           voicePlayer ?? (enablePlatformAudio ? AudioPlayer() : null),
       _sfxPlayer = sfxPlayer ?? (enablePlatformAudio ? AudioPlayer() : null),
       _enablePlatformAudio = enablePlatformAudio {
    _voiceEnabled = _prefs?.getBool(prefVoiceEnabled) ?? true;
    _sfxEnabled = _prefs?.getBool(prefSfxEnabled) ?? true;
    _hapticsEnabled = _prefs?.getBool(prefHapticsEnabled) ?? true;

    _audioContextReady = _configureNonBlockingAudioContexts();
    _syncGlobalUiFeedback();
    _bindVoiceStreams();

    if (observeAppLifecycle) {
      WidgetsBinding.instance.addObserver(this);
    }
  }

  Future<void> _configureNonBlockingAudioContexts() async {
    final sfxPlayer = _sfxPlayer;
    final voicePlayer = _voicePlayer;
    if (!_enablePlatformAudio) return;
    try {
      // UI chimes must NEVER grab Android AudioFocus away from AudioRecord.
      if (sfxPlayer != null) {
        await sfxPlayer.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              isSpeakerphoneOn: false,
              stayAwake: false,
              contentType: AndroidContentType.sonification,
              usageType: AndroidUsageType.assistanceSonification,
              audioFocus: AndroidAudioFocus.none,
            ),
          ),
        );
      }
      if (voicePlayer != null) {
        await voicePlayer.setReleaseMode(ReleaseMode.stop);
        await voicePlayer.setAudioContext(
          AudioContext(
            android: const AudioContextAndroid(
              isSpeakerphoneOn: false,
              stayAwake: false,
              contentType: AndroidContentType.speech,
              usageType: AndroidUsageType.assistant,
              audioFocus: AndroidAudioFocus.gainTransientMayDuck,
            ),
          ),
        );
      }
    } catch (_) {}
  }

  /// Registers external feature players (e.g. game prompt player) so entering mic capture stops ALL speakers.
  void registerExternalAudioStopHook(Future<void> Function() stopHook) {
    _externalRecordingStopHooks.add(stopHook);
  }

  void unregisterExternalAudioStopHook(Future<void> Function() stopHook) {
    _externalRecordingStopHooks.remove(stopHook);
  }

  bool get voiceEnabled => _voiceEnabled;
  bool get sfxEnabled => _sfxEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get isRecordingActive => _isRecordingActive;
  bool get isPlayingVoice => _isPlayingVoice;

  void _syncGlobalUiFeedback() {
    YasserUiFeedback.enableHaptics = _hapticsEnabled;
    YasserUiFeedback.onButtonPress = () {
      unawaited(playSfx(YasserSfx.buttonTap));
    };
  }

  void _bindVoiceStreams() {
    final voicePlayer = _voicePlayer;
    if (!_enablePlatformAudio || voicePlayer == null) return;
    _positionSub = voicePlayer.onPositionChanged.listen((pos) {
      if (_disposed || !_isPlayingVoice || _activePrompt == null) return;
      final nextPose = _activePrompt!.poseAt(pos);
      if (visemeNotifier.value != nextPose) {
        visemeNotifier.value = nextPose;
      }
    });

    _voiceStateSub = voicePlayer.onPlayerStateChanged.listen((state) {
      if (_disposed) return;
      if (state == PlayerState.playing) {
        if (!_isPlayingVoice) {
          _isPlayingVoice = true;
          notifyListeners();
        }
      } else if (!_isStartingVoice &&
          (_isPlayingVoice || state == PlayerState.completed)) {
        _resetVoiceState();
      }
    });
  }

  Future<void> setVoiceEnabled(bool enabled) async {
    if (_voiceEnabled == enabled) return;
    _voiceEnabled = enabled;
    await _prefs?.setBool(prefVoiceEnabled, enabled);
    if (!enabled) {
      await stopVoice();
    }
    notifyListeners();
  }

  Future<void> setSfxEnabled(bool enabled) async {
    if (_sfxEnabled == enabled) return;
    _sfxEnabled = enabled;
    await _prefs?.setBool(prefSfxEnabled, enabled);
    if (!enabled) {
      await _safeStopPlayer(_sfxPlayer);
    }
    notifyListeners();
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    if (_hapticsEnabled == enabled) return;
    _hapticsEnabled = enabled;
    YasserUiFeedback.enableHaptics = enabled;
    await _prefs?.setBool(prefHapticsEnabled, enabled);
    notifyListeners();
  }

  /// Enforces strict mutual exclusion before opening the child's microphone:
  /// stops any active voice prompt or UI chime immediately so speaker output
  /// never contaminates recorded speech.
  Future<void> enterRecordingSession() async {
    _isRecordingActive = true;
    await stopAllAudio();
    notifyListeners();
  }

  /// Releases the recording lock once microphone capture has stopped.
  void exitRecordingSession({bool playStopChime = false}) {
    if (!_isRecordingActive) return;
    _isRecordingActive = false;
    notifyListeners();
    if (playStopChime) {
      unawaited(playSfx(YasserSfx.recordStop));
    }
  }

  /// Plays a bundled WAV prompt with cue-driven visemes, respecting
  /// `voiceEnabled`, `_isRecordingActive`, and serialized playback generations
  /// so rapid page transitions or repeated plays never drop audio on Android.
  Future<bool> playWordPrompt(YasserPrompt prompt) async {
    if (_disposed || !_voiceEnabled || _isRecordingActive) {
      return false;
    }
    final int gen = ++_voiceGeneration;
    final vp = _voicePlayer;
    if (!_enablePlatformAudio || vp == null) {
      return false;
    }

    try {
      await _audioContextReady;
    } catch (_) {}

    if (_disposed || _isRecordingActive || gen != _voiceGeneration) {
      return false;
    }

    // Only stop when actively playing/paused to avoid Android MediaPlayer
    // reset quirks on already-completed/stopped players.
    if (_isPlayingVoice ||
        vp.state == PlayerState.playing ||
        vp.state == PlayerState.paused) {
      await _safeStopPlayer(vp);
    }
    if (_disposed || _isRecordingActive || gen != _voiceGeneration) {
      return false;
    }

    _activePrompt = prompt;
    _isStartingVoice = true;
    try {
      await vp.play(AssetSource(prompt.assetPath));
      if (_disposed || _isRecordingActive || gen != _voiceGeneration) {
        await _safeStopPlayer(vp);
        if (gen == _voiceGeneration) _resetVoiceState();
        return false;
      }
      // On Android audioplayers 6.x, `vp.state` updates asynchronously via
      // platform channel events shortly after `vp.play()` resolves; do not
      // treat a lagging `stopped`/`completed` snapshot as playback failure.
      _isPlayingVoice = true;
      notifyListeners();
      return true;
    } catch (_) {
      if (gen == _voiceGeneration) _resetVoiceState();
      return false;
    } finally {
      _isStartingVoice = false;
    }
  }

  /// Plays a prerecorded bundled WAV if [assetPath] is provided and valid,
  /// otherwise falls back cleanly to gentle chime + honest approximate Arabic
  /// viseme timeline while strictly respecting `voiceEnabled` and
  /// `_isRecordingActive` mutual exclusion (NEVER invokes network TTS).
  Future<void> playLineOrFallback({
    required String scriptId,
    required String arabicText,
    String? assetPath,
    bool animateVisemes = true,
  }) async {
    if (_disposed || !_voiceEnabled || _isRecordingActive) {
      return;
    }

    final resolvedPrompt = YasserPrompt.resolvePrompt(
      scriptId: scriptId,
      arabicText: arabicText,
      explicitAssetPath: assetPath,
    );
    if (resolvedPrompt != null) {
      final played = await playWordPrompt(resolvedPrompt);
      if (played) return;
    }

    // Play subtle warm marimba chime if SFX allowed, and drive honest
    // approximate Arabic phoneme visemes locally with zero paid API calls.
    if (_sfxEnabled && _enablePlatformAudio) {
      await playSfx(YasserSfx.buttonTap);
    }

    if (!animateVisemes || _disposed || _isRecordingActive) return;

    final cues = YasserPrompt.cuesForWord(
      wordId: scriptId,
      arabicWord: arabicText,
      duration: Duration(
        milliseconds: (arabicText.length * 42).clamp(450, 2200),
      ),
    );

    _isPlayingVoice = true;
    notifyListeners();
    try {
      int elapsed = 0;
      for (final cue in cues) {
        if (_disposed || _isRecordingActive || !_voiceEnabled) break;
        final waitMs = cue.startMs - elapsed;
        if (waitMs > 0) {
          await Future<void>.delayed(Duration(milliseconds: waitMs));
          elapsed = cue.startMs;
        }
        if (_disposed || _isRecordingActive || !_voiceEnabled) break;
        if (visemeNotifier.value != cue.pose) {
          visemeNotifier.value = cue.pose;
        }
      }
    } finally {
      if (!_disposed) {
        _resetVoiceState();
      }
    }
  }

  /// Plays a gentle, harmonic, non-intrusive PCM16 WAV sound effect.
  Future<void> playSfx(YasserSfx effect) async {
    final sfx = _sfxPlayer;
    if (_disposed ||
        !_sfxEnabled ||
        _isRecordingActive ||
        !_enablePlatformAudio ||
        sfx == null) {
      return;
    }
    try {
      final bytes = _synthesizedSfxCache.putIfAbsent(
        effect,
        () => YasserHarmonicSfxSynthesizer.generateWav(effect),
      );
      await sfx.stop();
      await sfx.play(BytesSource(bytes, mimeType: 'audio/wav'));
    } catch (_) {
      // Never crash or surface errors if platform audio backend is unavailable.
    }
  }

  Future<void> stopVoice() async {
    _voiceGeneration++;
    await _safeStopPlayer(_voicePlayer);
    _resetVoiceState();
  }

  Future<void> stopAllAudio() async {
    _voiceGeneration++;
    await Future.wait([
      _safeStopPlayer(_voicePlayer),
      _safeStopPlayer(_sfxPlayer),
      ..._externalRecordingStopHooks.toList().map(
        (hook) => hook().catchError((_) {}),
      ),
    ]);
    _resetVoiceState();
  }

  Future<void> _safeStopPlayer(AudioPlayer? player) async {
    if (!_enablePlatformAudio || player == null) return;
    try {
      await player.stop();
    } catch (_) {}
  }

  void _resetVoiceState() {
    final bool changed =
        _isPlayingVoice ||
        _activePrompt != null ||
        visemeNotifier.value != YasserViseme.rest;
    _activePrompt = null;
    _isPlayingVoice = false;
    visemeNotifier.value = YasserViseme.rest;
    if (changed && !_disposed) {
      notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(stopAllAudio());
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    if (YasserUiFeedback.onButtonPress != null) {
      YasserUiFeedback.onButtonPress = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    await _positionSub?.cancel();
    await _voiceStateSub?.cancel();
    try {
      if (_enablePlatformAudio) {
        await _voicePlayer?.dispose();
        await _sfxPlayer?.dispose();
      }
    } catch (_) {}
    visemeNotifier.dispose();
    super.dispose();
  }
}

/// Generates soft, musical, child-safe 16kHz mono PCM16 RIFF/WAVE chimes
/// in memory with smooth cosine attack and exponential decay envelopes.
abstract final class YasserHarmonicSfxSynthesizer {
  static const int _sampleRate = 16000;

  static Uint8List generateWav(YasserSfx effect) {
    final List<_ToneNote> notes = switch (effect) {
      YasserSfx.buttonTap => const [
        _ToneNote(freqHz: 587.33, startMs: 0, durationMs: 48, gain: 0.16),
      ],
      YasserSfx.pageTransition => const [
        _ToneNote(freqHz: 440.0, startMs: 0, durationMs: 65, gain: 0.11),
        _ToneNote(freqHz: 554.37, startMs: 40, durationMs: 75, gain: 0.12),
      ],
      YasserSfx.activitySelect => const [
        _ToneNote(freqHz: 523.25, startMs: 0, durationMs: 85, gain: 0.20),
        _ToneNote(freqHz: 783.99, startMs: 65, durationMs: 110, gain: 0.22),
      ],
      YasserSfx.recordStart => const [
        _ToneNote(freqHz: 587.33, startMs: 0, durationMs: 70, gain: 0.22),
        _ToneNote(freqHz: 880.00, startMs: 55, durationMs: 95, gain: 0.24),
      ],
      YasserSfx.recordStop => const [
        _ToneNote(freqHz: 783.99, startMs: 0, durationMs: 65, gain: 0.18),
        _ToneNote(freqHz: 523.25, startMs: 50, durationMs: 85, gain: 0.18),
      ],
      YasserSfx.retryGentle => const [
        _ToneNote(freqHz: 392.00, startMs: 0, durationMs: 95, gain: 0.18),
        _ToneNote(freqHz: 440.00, startMs: 80, durationMs: 115, gain: 0.18),
      ],
      YasserSfx.starReward => const [
        _ToneNote(freqHz: 523.25, startMs: 0, durationMs: 90, gain: 0.22),
        _ToneNote(freqHz: 659.25, startMs: 70, durationMs: 95, gain: 0.23),
        _ToneNote(freqHz: 783.99, startMs: 140, durationMs: 110, gain: 0.25),
        _ToneNote(freqHz: 1046.50, startMs: 215, durationMs: 160, gain: 0.26),
      ],
      YasserSfx.sessionComplete => const [
        _ToneNote(freqHz: 523.25, startMs: 0, durationMs: 110, gain: 0.22),
        _ToneNote(freqHz: 659.25, startMs: 90, durationMs: 110, gain: 0.23),
        _ToneNote(freqHz: 783.99, startMs: 180, durationMs: 120, gain: 0.25),
        _ToneNote(freqHz: 1046.50, startMs: 280, durationMs: 240, gain: 0.28),
      ],
    };

    int totalDurationMs = 60;
    for (final n in notes) {
      totalDurationMs = math.max(
        totalDurationMs,
        n.startMs + n.durationMs + 15,
      );
    }

    final int numSamples = (_sampleRate * totalDurationMs) ~/ 1000;
    final Float64List mix = Float64List(numSamples);

    for (final note in notes) {
      final int startIdx = (_sampleRate * note.startMs) ~/ 1000;
      final int lenSamples = (_sampleRate * note.durationMs) ~/ 1000;
      final int attackSamples = math.max(1, (_sampleRate * 8) ~/ 1000);

      for (int i = 0; i < lenSamples && (startIdx + i) < numSamples; i++) {
        final double t = i / _sampleRate;
        final double progress = i / lenSamples;
        final double attack = i < attackSamples
            ? 0.5 * (1.0 - math.cos(math.pi * i / attackSamples))
            : 1.0;
        final double decay = math.exp(-3.8 * progress);
        // Warm fundamental + soft second harmonic for marimba-like timbre
        final double wave =
            math.sin(2.0 * math.pi * note.freqHz * t) +
            0.22 * math.sin(4.0 * math.pi * note.freqHz * t);
        mix[startIdx + i] += wave * note.gain * attack * decay;
      }
    }

    return _encodePcm16Wav(mix);
  }

  static Uint8List _encodePcm16Wav(Float64List samples) {
    final int dataBytes = samples.length * 2;
    final ByteData buffer = ByteData(44 + dataBytes);

    void writeAscii(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    buffer.setUint32(4, 36 + dataBytes, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // PCM chunk size
    buffer.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
    buffer.setUint16(22, 1, Endian.little); // NumChannels = 1 (Mono)
    buffer.setUint32(24, _sampleRate, Endian.little);
    buffer.setUint32(28, _sampleRate * 2, Endian.little); // ByteRate
    buffer.setUint16(32, 2, Endian.little); // BlockAlign
    buffer.setUint16(34, 16, Endian.little); // BitsPerSample = 16
    writeAscii(36, 'data');
    buffer.setUint32(40, dataBytes, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      final int pcm = (samples[i].clamp(-0.95, 0.95) * 32767.0).round();
      buffer.setInt16(44 + i * 2, pcm, Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}

class _ToneNote {
  final double freqHz;
  final int startMs;
  final int durationMs;
  final double gain;

  const _ToneNote({
    required this.freqHz,
    required this.startMs,
    required this.durationMs,
    required this.gain,
  });
}
