import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_animation_capabilities.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_animation_config.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_animation_mapper.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_animation_state.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_rive_controller.dart';
import 'package:rive/rive.dart' as rive;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'YasserRiveController fixes waving, onboarding poses, and peeking eye alignment',
    () async {
      final file = await rive.File.decode(
        await File(YasserAnimationCapabilities.assetPath).readAsBytes(),
        riveFactory: rive.Factory.flutter,
      );
      expect(file, isNotNull);

      final controller = YasserRiveController(
        file!,
        const YasserAnimationConfig(),
      );

      try {
        // 1. Waving raises ScreenL outward-up cleanly with inward thumb orientation.
        controller.applyMapping(
          YasserAnimationMapper.map(YasserAnimationState.waving),
        );
        for (var i = 0; i < 36; i++) {
          controller.advance(1 / 60);
        }
        final waveSnap = controller.readRigSnapshot();
        final waveHandL = waveSnap.targets['P1_HandTarget_ScreenL']!;
        expect(waveHandL.dx, lessThan(170));
        expect(waveHandL.dy, lessThan(255));
        final handLComp = controller.artboard.component('P1_Hand_ScreenL')!;
        expect(handLComp.scaleY, equals(-1.0));
        handLComp.dispose();

        // 2. Onboarding Welcome keeps ScreenL raised outward clear of face.
        controller.applyMapping(
          YasserAnimationMapper.map(YasserAnimationState.onboardingWelcome),
        );
        for (var i = 0; i < 36; i++) {
          controller.advance(1 / 60);
        }
        final ob1 = controller
            .readRigSnapshot()
            .targets['P1_HandTarget_ScreenL']!;
        expect(ob1.dx, lessThan(170));
        expect(ob1.dy, lessThan(255));

        // 3. Onboarding Discovery avoids twisted chicken-wing backpack pose.
        controller.applyMapping(
          YasserAnimationMapper.map(YasserAnimationState.onboardingDiscovery),
        );
        for (var i = 0; i < 45; i++) {
          controller.advance(1 / 60);
        }
        final ob2 = controller
            .readRigSnapshot()
            .targets['P1_HandTarget_ScreenL']!;
        expect(ob2.dx, lessThan(165));
        expect(ob2.dy, greaterThan(350));

        // 4. Onboarding Ready lifts both arms symmetrically in a joyful cheer.
        controller.applyMapping(
          YasserAnimationMapper.map(YasserAnimationState.onboardingReady),
        );
        for (var i = 0; i < 45; i++) {
          controller.advance(1 / 60);
        }
        final ob3 = controller.readRigSnapshot().targets;
        expect(ob3['P1_HandTarget_ScreenL']!.dy, lessThan(260));
        expect(ob3['P1_HandTarget_ScreenR']!.dy, lessThan(260));

        // 5. Peeking keeps ScreenL firmly covering EyeL while lowering ScreenR
        //    so EyeR peeks out unobstructed.
        controller.applyMapping(
          YasserAnimationMapper.map(YasserAnimationState.coveringEyes),
        );
        for (var i = 0; i < 30; i++) {
          controller.advance(1 / 60);
        }
        controller.applyMapping(
          YasserAnimationMapper.map(YasserAnimationState.peeking),
        );
        for (var i = 0; i < 45; i++) {
          controller.advance(1 / 60);
        }
        final peekTargets = controller.readRigSnapshot().targets;
        expect(peekTargets['P1_HandTarget_ScreenL']!.dy, lessThan(220));
        expect(peekTargets['P1_HandTarget_ScreenR']!.dy, greaterThan(350));
      } finally {
        controller.dispose();
        file.dispose();
      }
    },
  );
}
