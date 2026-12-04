import 'dart:math' as math;
import 'dart:ui';

import 'package:rive/rive.dart' as rive;

import 'yasser_animation_config.dart';
import 'yasser_animation_mapper.dart';
import 'yasser_animation_state.dart';
import 'yasser_viseme.dart';

/// Read-only snapshot of a bone or chain segment in Rive artboard coordinates (`486x695`).
class YasserRigBoneSegment {
  final String label;
  final Offset start;
  final Offset end;

  const YasserRigBoneSegment({
    required this.label,
    required this.start,
    required this.end,
  });
}

/// Read-only rig telemetry extracted from Rive `worldTransform` for Yasser Lab overlays.
class YasserRigDebugSnapshot {
  final double artboardWidth;
  final double artboardHeight;
  final List<YasserRigBoneSegment> bones;
  final Map<String, Offset> targets;
  final Map<String, Offset> facialAnchors;

  const YasserRigDebugSnapshot({
    required this.artboardWidth,
    required this.artboardHeight,
    required this.bones,
    required this.targets,
    required this.facialAnchors,
  });
}

/// Single-owner Rive controller driving Yasser's 4-layer `State Machine 1`
/// and `ViewModel1` bindings on `Yasser_Phase1_Work`.
final class YasserRiveController extends rive.RiveWidgetController {
  late final rive.ViewModelInstance _viewModel;
  late final rive.ViewModelInstanceBoolean _passwordTyping;
  late final rive.ViewModelInstanceBoolean? _isPeeking;
  late final rive.ViewModelInstanceBoolean? _isListening;
  late final rive.ViewModelInstanceBoolean? _isThinking;
  late final rive.ViewModelInstanceBoolean? _isSpeaking;
  late final rive.ViewModelInstanceBoolean? _isFollowingInput;
  late final rive.ViewModelInstanceNumber? _lookX;
  late final rive.ViewModelInstanceNumber? _lookY;
  late final rive.ViewModelInstanceNumber? _mouthShape;
  late final rive.ViewModelInstanceNumber? _onboardingScene;
  late final Map<String, rive.ViewModelInstanceTrigger?> _triggers;

  final Map<String, rive.Component?> _cachedComponents = {};

  bool reducedMotion = false;
  double playbackSpeed = 1.0;
  bool _isPaused = false;
  int _pendingStepFrames = 0;

  YasserViseme? _viseme;
  int? _directMouthShapeOverride;
  double _currentGazeX = 0.0;
  double _currentGazeY = 0.0;

  YasserStateMapping _mapping = YasserAnimationMapper.map(
    YasserAnimationState.idle,
  );

  // Smooth runtime rig refinement state (restored before every Rive tick so
  // offsets never accumulate across frames).
  final List<VoidCallback> _rigRestores = [];
  double _stateElapsed = 0.0;
  double _blendWave = 0.0;
  double _blendDiscovery = 0.0;
  double _blendReady = 0.0;
  double _blendPeek = 0.0;
  Offset? _restHandL;
  Offset? _restHandR;

  /// Optional notifier fired whenever rig state or ViewModel values update for QA UI.
  final VoidCallback? onTelemetryTick;

  YasserRiveController(
    super.file,
    YasserAnimationConfig config, {
    this.onTelemetryTick,
  }) : super(
         artboardSelector: rive.ArtboardNamed(config.artboardName),
         stateMachineSelector: rive.StateMachineNamed(config.stateMachineName),
       ) {
    rive.ViewModelInstance? viewModel;
    try {
      viewModel = dataBind(rive.DataBind.auto());
      _passwordTyping =
          viewModel.boolean(config.passwordInputName) ??
          (throw StateError(
            'Missing Rive property: ${config.passwordInputName}',
          ));
      _isPeeking = viewModel.boolean('isPeeking');
      _isListening = viewModel.boolean('isListening');
      _isThinking = viewModel.boolean('isThinking');
      _isSpeaking = viewModel.boolean('isSpeaking');
      _isFollowingInput = viewModel.boolean('isFollowingInput');
      _lookX = viewModel.number('lookX');
      _lookY = viewModel.number('lookY');
      _mouthShape = viewModel.number('mouthShape');
      _onboardingScene = viewModel.number('onboardingScene');

      _triggers = {
        'wave': viewModel.trigger('wave'),
        'jump': viewModel.trigger('jump'),
        'nameEntry': viewModel.trigger('nameEntry'),
        'celebrate': viewModel.trigger('celebrate'),
        'encourage': viewModel.trigger('encourage'),
        'retry': viewModel.trigger('retry'),
        'sessionComplete': viewModel.trigger('sessionComplete'),
        'resetToIdle': viewModel.trigger('resetToIdle'),
      };

      _viewModel = viewModel;
      _cacheDebugComponents();
      super.advance(0);
      final tL = _cachedComponents['P1_HandTarget_ScreenL'];
      final tR = _cachedComponents['P1_HandTarget_ScreenR'];
      if (tL != null) _restHandL = Offset(tL.x, tL.y);
      if (tR != null) _restHandR = Offset(tR.x, tR.y);
    } catch (_) {
      _disposeCachedComponents();
      super.dispose();
      viewModel?.dispose();
      rethrow;
    }
  }

  void _cacheDebugComponents() {
    const names = [
      'P1_MasterRoot',
      'P1_Pelvis_Spine',
      'P1_Chest',
      'P1_Neck_Head',
      'P1_UpperArm_ScreenL',
      'P1_Forearm_ScreenL',
      'P1_Hand_ScreenL',
      'P1_UpperArm_ScreenR',
      'P1_Forearm_ScreenR',
      'P1_Hand_ScreenR',
      'P1_Hand_ScreenR_Index',
      'P1_Hand_ScreenR_Middle',
      'P1_Thigh_ScreenL',
      'P1_Shin_ScreenL',
      'P1_Ankle_ScreenL',
      'P1_Thigh_ScreenR',
      'P1_Shin_ScreenR',
      'P1_Ankle_ScreenR',
      'P1_HandTarget_ScreenL',
      'P1_HandTarget_ScreenR',
      'P1_FootTarget_ScreenL',
      'P1_FootTarget_ScreenR',
      'P1_Neck_Head_Face_EyeL',
      'P1_Neck_Head_Face_EyeR',
      'P1_Neck_Head_Face_BrowL',
      'P1_Neck_Head_Face_BrowR',
      'P1_Neck_Head_Face_Mouth',
    ];
    for (final name in names) {
      _cachedComponents[name] = artboard.component(name);
    }
  }

  void _disposeCachedComponents() {
    for (final comp in _cachedComponents.values) {
      comp?.dispose();
    }
    _cachedComponents.clear();
  }

  bool get isPaused => _isPaused;
  set isPaused(bool value) {
    if (_isPaused == value) return;
    _isPaused = value;
    scheduleRepaint();
  }

  set viseme(YasserViseme? value) {
    if (_viseme == value) return;
    _viseme = value;
    _syncMouthShape();
    scheduleRepaint();
  }

  /// Overrides `mouthShape` directly from Yasser Lab controls (`null` returns control to visemes/state).
  void setDirectMouthShape(int? shapeIndex) {
    _directMouthShapeOverride = shapeIndex?.clamp(0, 8);
    _syncMouthShape();
    scheduleRepaint();
  }

  /// Advances a single 60fps frame even while playback is paused (for Lab frame stepping).
  void stepOneFrame() {
    _pendingStepFrames++;
    scheduleRepaint();
  }

  /// Fires a ViewModel1 trigger directly by name.
  bool fireTrigger(String triggerName) {
    final trig = _triggers[triggerName];
    if (trig == null) return false;
    trig.trigger();
    scheduleRepaint();
    return true;
  }

  void applyMapping(YasserStateMapping mapping) {
    final prevState = _mapping.semanticState;
    _mapping = mapping;
    if (prevState != mapping.semanticState) {
      _stateElapsed = 0.0;
    }
    _syncBooleanAndNumberInputs();

    final triggerName = mapping.riveViewModelTrigger;
    if (triggerName != null) {
      final isRedundantReset =
          triggerName == 'resetToIdle' &&
          (prevState == YasserAnimationState.idle ||
              prevState == YasserAnimationState.returningToIdle ||
              prevState == YasserAnimationState.blinking);
      if (!isRedundantReset) {
        _triggers[triggerName]?.trigger();
      }
    }

    if (reducedMotion) {
      _snapGaze();
    }
    scheduleRepaint();
  }

  void setPasswordTyping(bool value) => applyMapping(
    YasserAnimationMapper.map(
      value ? YasserAnimationState.coveringEyes : YasserAnimationState.idle,
    ),
  );

  void _syncBooleanAndNumberInputs() {
    if (_passwordTyping.value != _mapping.rivePasswordTyping) {
      _passwordTyping.value = _mapping.rivePasswordTyping;
    }
    if (_isPeeking != null && _isPeeking.value != _mapping.riveIsPeeking) {
      _isPeeking.value = _mapping.riveIsPeeking;
    }
    if (_isListening != null &&
        _isListening.value != _mapping.riveIsListening) {
      _isListening.value = _mapping.riveIsListening;
    }
    if (_isThinking != null && _isThinking.value != _mapping.riveIsThinking) {
      _isThinking.value = _mapping.riveIsThinking;
    }
    if (_isSpeaking != null && _isSpeaking.value != _mapping.riveIsSpeaking) {
      _isSpeaking.value = _mapping.riveIsSpeaking;
    }
    if (_isFollowingInput != null &&
        _isFollowingInput.value != _mapping.riveIsFollowingInput) {
      _isFollowingInput.value = _mapping.riveIsFollowingInput;
    }
    if (_onboardingScene != null &&
        _onboardingScene.value != _mapping.riveOnboardingScene) {
      _onboardingScene.value = _mapping.riveOnboardingScene;
    }
    _syncMouthShape();
  }

  void _syncMouthShape() {
    final mouthProp = _mouthShape;
    if (mouthProp == null) return;
    final desired =
        (_directMouthShapeOverride ??
                _viseme?.mouthShapeIndex ??
                _mapping.defaultMouthShape)
            .clamp(0, 8)
            .toDouble();
    if (mouthProp.value != desired) {
      mouthProp.value = desired;
    }
  }

  Offset _effectiveGazeTarget() {
    if (_mapping.rivePasswordTyping && !_mapping.riveIsPeeking) {
      return Offset.zero;
    }
    return Offset(
      _mapping.gazeTarget.dx.clamp(-1.0, 1.0),
      _mapping.gazeTarget.dy.clamp(-1.0, 1.0),
    );
  }

  void _snapGaze() {
    final target = _effectiveGazeTarget();
    _currentGazeX = target.dx;
    _currentGazeY = target.dy;
    if (_lookX != null) _lookX.value = _currentGazeX;
    if (_lookY != null) _lookY.value = _currentGazeY;
  }

  bool _advanceGaze(double dt) {
    final target = _effectiveGazeTarget();
    if (reducedMotion || dt <= 0) {
      final changed =
          (_currentGazeX - target.dx).abs() > 1e-4 ||
          (_currentGazeY - target.dy).abs() > 1e-4;
      _snapGaze();
      return changed;
    }
    final dx = target.dx - _currentGazeX;
    final dy = target.dy - _currentGazeY;
    if (dx.abs() < 0.001 && dy.abs() < 0.001) {
      if (_currentGazeX != target.dx || _currentGazeY != target.dy) {
        _snapGaze();
        return true;
      }
      return false;
    }
    final alpha = (1.0 - math.exp(-14.0 * dt)).clamp(0.0, 1.0);
    _currentGazeX += dx * alpha;
    _currentGazeY += dy * alpha;
    if (_lookX != null) _lookX.value = _currentGazeX;
    if (_lookY != null) _lookY.value = _currentGazeY;
    return true;
  }

  /// Snapshot of live `ViewModel1` property values for Yasser Lab & integration tests.
  Map<String, dynamic> get liveViewModelValues => {
    'passwordTyping': _passwordTyping.value,
    'isPeeking': _isPeeking?.value,
    'isListening': _isListening?.value,
    'isThinking': _isThinking?.value,
    'isSpeaking': _isSpeaking?.value,
    'isFollowingInput': _isFollowingInput?.value,
    'lookX': double.parse((_lookX?.value ?? 0.0).toStringAsFixed(3)),
    'lookY': double.parse((_lookY?.value ?? 0.0).toStringAsFixed(3)),
    'mouthShape': (_mouthShape?.value ?? 0).round(),
    'onboardingScene': (_onboardingScene?.value ?? 0).round(),
    'hasTriggers': _triggers.values.where((t) => t != null).length,
  };

  Offset? _worldPos(String name) {
    final comp = _cachedComponents[name];
    if (comp == null) return null;
    final vals = comp.worldTransform.values;
    final tx = vals[4];
    final ty = vals[5];
    if (!tx.isFinite || !ty.isFinite) return null;
    return Offset(tx, ty);
  }

  /// Reads current bone segments and IK target positions in artboard coordinates.
  YasserRigDebugSnapshot readRigSnapshot() {
    final bones = <YasserRigBoneSegment>[];
    void addSeg(String label, String from, String to) {
      final a = _worldPos(from);
      final b = _worldPos(to);
      if (a != null && b != null) {
        bones.add(YasserRigBoneSegment(label: label, start: a, end: b));
      }
    }

    addSeg('Spine', 'P1_Pelvis_Spine', 'P1_Chest');
    addSeg('Neck', 'P1_Chest', 'P1_Neck_Head');
    addSeg('L_Upper', 'P1_UpperArm_ScreenL', 'P1_Forearm_ScreenL');
    addSeg('L_Lower', 'P1_Forearm_ScreenL', 'P1_Hand_ScreenL');
    addSeg('R_Upper', 'P1_UpperArm_ScreenR', 'P1_Forearm_ScreenR');
    addSeg('R_Lower', 'P1_Forearm_ScreenR', 'P1_Hand_ScreenR');
    addSeg('L_Thigh', 'P1_Thigh_ScreenL', 'P1_Shin_ScreenL');
    addSeg('L_Shin', 'P1_Shin_ScreenL', 'P1_Ankle_ScreenL');
    addSeg('R_Thigh', 'P1_Thigh_ScreenR', 'P1_Shin_ScreenR');
    addSeg('R_Shin', 'P1_Shin_ScreenR', 'P1_Ankle_ScreenR');

    final targets = <String, Offset>{};
    for (final name in const [
      'P1_HandTarget_ScreenL',
      'P1_HandTarget_ScreenR',
      'P1_FootTarget_ScreenL',
      'P1_FootTarget_ScreenR',
    ]) {
      final p = _worldPos(name);
      if (p != null) targets[name] = p;
    }

    final facialAnchors = <String, Offset>{};
    for (final name in const [
      'P1_Neck_Head_Face_EyeL',
      'P1_Neck_Head_Face_EyeR',
      'P1_Neck_Head_Face_BrowL',
      'P1_Neck_Head_Face_BrowR',
      'P1_Neck_Head_Face_Mouth',
    ]) {
      final p = _worldPos(name);
      if (p != null) facialAnchors[name] = p;
    }

    return YasserRigDebugSnapshot(
      artboardWidth: artboard.width,
      artboardHeight: artboard.height,
      bones: bones,
      targets: targets,
      facialAnchors: facialAnchors,
    );
  }

  void _restoreRigRefinements() {
    for (var i = _rigRestores.length - 1; i >= 0; i--) {
      _rigRestores[i]();
    }
    _rigRestores.clear();
  }

  static double _smoothApproach(
    double current,
    double target,
    double rate,
    double dt,
  ) {
    if (dt <= 0) return current;
    final alpha = (1.0 - math.exp(-rate * dt)).clamp(0.0, 1.0);
    final next = current + (target - current) * alpha;
    return (target - next).abs() < 0.002 ? target : next;
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  bool _applyRigRefinements(double dt) {
    final st = _mapping.semanticState;
    final bool wantWave =
        st == YasserAnimationState.waving ||
        st == YasserAnimationState.onboardingWelcome;
    final bool wantDiscovery = st == YasserAnimationState.onboardingDiscovery;
    final bool wantReady = st == YasserAnimationState.onboardingReady;
    final bool wantPeek = _mapping.rivePasswordTyping && _mapping.riveIsPeeking;

    _stateElapsed += dt;

    if (reducedMotion) {
      _blendWave = wantWave ? 1.0 : 0.0;
      _blendDiscovery = wantDiscovery ? 1.0 : 0.0;
      _blendReady = wantReady ? 1.0 : 0.0;
      _blendPeek = wantPeek ? 1.0 : 0.0;
    } else {
      _blendWave = _smoothApproach(_blendWave, wantWave ? 1.0 : 0.0, 9.5, dt);
      _blendDiscovery = _smoothApproach(
        _blendDiscovery,
        wantDiscovery ? 1.0 : 0.0,
        8.5,
        dt,
      );
      _blendReady = _smoothApproach(
        _blendReady,
        wantReady ? 1.0 : 0.0,
        9.0,
        dt,
      );
      _blendPeek = _smoothApproach(_blendPeek, wantPeek ? 1.0 : 0.0, 11.0, dt);
    }

    final bool hasAny =
        _blendWave > 0.001 ||
        _blendDiscovery > 0.001 ||
        _blendReady > 0.001 ||
        _blendPeek > 0.001;
    if (!hasAny) return false;

    final tL = _cachedComponents['P1_HandTarget_ScreenL'];
    final tR = _cachedComponents['P1_HandTarget_ScreenR'];
    final hL = _cachedComponents['P1_Hand_ScreenL'];
    final hR = _cachedComponents['P1_Hand_ScreenR'];
    final head = _cachedComponents['P1_Neck_Head'];

    if (tL != null) {
      final bx = tL.x;
      final by = tL.y;
      _rigRestores.add(() {
        tL.x = bx;
        tL.y = by;
      });
    }
    if (tR != null) {
      final bx = tR.x;
      final by = tR.y;
      _rigRestores.add(() {
        tR.x = bx;
        tR.y = by;
      });
    }
    if (hL != null) {
      final br = hL.rotation;
      final bsx = hL.scaleX;
      final bsy = hL.scaleY;
      _rigRestores.add(() {
        hL.rotation = br;
        hL.scaleX = bsx;
        hL.scaleY = bsy;
      });
    }
    if (hR != null) {
      final br = hR.rotation;
      final bsx = hR.scaleX;
      final bsy = hR.scaleY;
      _rigRestores.add(() {
        hR.rotation = br;
        hR.scaleX = bsx;
        hR.scaleY = bsy;
      });
    }
    if (head != null) {
      final br = head.rotation;
      _rigRestores.add(() => head.rotation = br);
    }

    final restL = _restHandL ?? const Offset(-54.7, -17.7);
    final restR = _restHandR ?? const Offset(75.3, -23.7);
    final double phase = reducedMotion ? 0.45 : _stateElapsed;

    // 1. Anatomically accurate, outward-facing natural wave (waving & onboardingWelcome).
    //    Keeps arm comfortably extended (~90-95px from shoulder) so the yellow sleeve
    //    never creases upward, and aligns thumb inward toward Yasser's face.
    if (_blendWave > 0.001 && tL != null && hL != null) {
      final sway = reducedMotion ? 0.0 : math.sin(phase * 5.0);
      final lagSway = reducedMotion ? 0.0 : math.sin(phase * 5.0 - 0.5);
      final targetX = -114.0 + 10.0 * sway;
      final targetY = -178.0 - 6.0 * sway.abs();
      tL.x = _lerp(tL.x, targetX, _blendWave);
      tL.y = _lerp(tL.y, targetY, _blendWave);
      // Onboarding Scene 1 swaps to the open-palm sprite (thumb already inward at scaleY=+1);
      // base idle/wave hand sprite needs scaleY=-1 when raised so thumb faces inward.
      final bool isOnboardingOpenPalm = _mapping.riveOnboardingScene == 1;
      if (!isOnboardingOpenPalm && _blendWave > 0.45) {
        hL.scaleY = -1.0;
      }
      hL.rotation = _lerp(
        hL.rotation,
        (isOnboardingOpenPalm ? -0.10 : 0.14) + 0.22 * lagSway,
        _blendWave,
      );
      if (tR != null) {
        tR.x = _lerp(tR.x, restR.dx + 4.0, _blendWave);
        tR.y = _lerp(tR.y, restR.dy - 4.0, _blendWave);
      }
      if (head != null) {
        head.rotation = _lerp(
          head.rotation,
          head.rotation - 0.04 - 0.018 * sway,
          _blendWave,
        );
      }
    }

    // 2. Smooth, natural inviting presenting pose for onboardingDiscovery
    //    (eliminates the twisted chicken-wing arm & high-hunched elbow).
    if (_blendDiscovery > 0.001 && tL != null && hL != null) {
      final floatY = reducedMotion ? 0.0 : math.sin(phase * 2.4) * 5.0;
      final floatX = reducedMotion ? 0.0 : math.cos(phase * 2.4) * 3.0;
      tL.x = _lerp(tL.x, -112.0 + floatX, _blendDiscovery);
      tL.y = _lerp(tL.y, -30.0 + floatY, _blendDiscovery);
      hL.rotation = _lerp(hL.rotation, -0.22, _blendDiscovery);
      if (tR != null) {
        tR.x = _lerp(tR.x, restR.dx + 12.0, _blendDiscovery);
        tR.y = _lerp(tR.y, restR.dy - 8.0 + floatY * 0.4, _blendDiscovery);
      }
      if (head != null) {
        head.rotation = _lerp(
          head.rotation,
          head.rotation + 0.04,
          _blendDiscovery,
        );
      }
    }

    // 3. Enthusiastic, balanced double-arm V-cheer for onboardingReady
    //    (clean smooth sleeves, replaces stiff horizontal crab elbows).
    if (_blendReady > 0.001 &&
        tL != null &&
        tR != null &&
        hL != null &&
        hR != null) {
      final bounce = reducedMotion ? 0.0 : math.sin(phase * 3.4) * 5.0;
      tL.x = _lerp(tL.x, -114.0, _blendReady);
      tL.y = _lerp(tL.y, -176.0 - bounce, _blendReady);
      tR.x = _lerp(tR.x, 134.0, _blendReady);
      tR.y = _lerp(tR.y, -174.0 - bounce * 0.9, _blendReady);
      if (_blendReady > 0.45) {
        hL.scaleY = -1.0;
        hR.scaleY = -1.0;
      }
      hL.rotation = _lerp(
        hL.rotation,
        0.12 + 0.06 * (bounce / 5.0),
        _blendReady,
      );
      hR.rotation = _lerp(
        hR.rotation,
        -0.12 - 0.06 * (bounce / 5.0),
        _blendReady,
      );
    }

    // 4. Clean peeking eye alignment during password visibility toggle:
    //    ScreenL stays firmly over EyeL while ScreenR lowers smoothly to his
    //    relaxed side pose so EyeR peeks out clearly, adorably, and completely
    //    unobstructed with a natural sleeve silhouette.
    if (_blendPeek > 0.001 && tR != null && hR != null) {
      tR.x = _lerp(tR.x, restR.dx + 6.0, _blendPeek);
      tR.y = _lerp(tR.y, restR.dy - 4.0, _blendPeek);
      hR.rotation = _lerp(hR.rotation, 0.0, _blendPeek);
      if (tL != null) {
        // Keep ScreenL anchored firmly over EyeL.
        tL.x = _lerp(tL.x, -22.0, _blendPeek);
        tL.y = _lerp(tL.y, -197.0, _blendPeek);
      }
      if (head != null) {
        head.rotation = _lerp(head.rotation, head.rotation + 0.055, _blendPeek);
      }
    }

    // Keep unused restL referenced only if needed by future blends.
    assert(restL.dx.isFinite);

    // Flush bone/IK target edits immediately without re-applying the state machine.
    // ignore: invalid_use_of_internal_member
    artboard.updatePass();
    return wantWave ||
        wantDiscovery ||
        wantReady ||
        (_blendPeek > 0.001 && _blendPeek < 0.999);
  }

  @override
  bool advance(double elapsedSeconds) {
    if (_isPaused && _pendingStepFrames <= 0) {
      _syncBooleanAndNumberInputs();
      return false;
    }

    final double dt;
    if (_isPaused && _pendingStepFrames > 0) {
      _pendingStepFrames--;
      dt = 1 / 60;
    } else {
      dt = elapsedSeconds * playbackSpeed.clamp(0.05, 2.0);
    }

    _restoreRigRefinements();
    _syncBooleanAndNumberInputs();
    final gazeChanged = _advanceGaze(dt);
    final machineChanged = super.advance(dt);
    final rigChanged = _applyRigRefinements(dt);
    onTelemetryTick?.call();
    return active && (machineChanged || gazeChanged || rigChanged);
  }

  @override
  void dispose() {
    _restoreRigRefinements();
    _disposeCachedComponents();
    super.dispose();
    _viewModel.dispose();
  }
}
