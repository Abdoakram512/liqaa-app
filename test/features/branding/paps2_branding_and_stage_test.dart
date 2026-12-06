import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_interaction_engine.dart';
import 'package:liqaa_app/core/audio/yasser_encouragement_pool.dart';
import 'package:liqaa_app/core/constants/app_constants.dart';
import 'package:liqaa_app/core/constants/asset_paths.dart';
import 'package:liqaa_app/core/constants/scale_info.dart';
import 'package:liqaa_app/core/theme/app_theme.dart';
import 'package:liqaa_app/core/widgets/yasser_avatar.dart';
import 'package:liqaa_app/core/widgets/yasser_buttons.dart';
import 'package:liqaa_app/core/widgets/yasser_character.dart';
import 'package:liqaa_app/features/about/presentation/views/about_scale_view.dart';
import 'package:liqaa_app/features/authentication/presentation/views/auth_gateway_view.dart';
import 'package:liqaa_app/features/pronunciation_game/models/yasser_prompt.dart';
import 'package:liqaa_app/features/splash/presentation/widgets/splash_content.dart';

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

  Widget wrap(Widget child) => ScreenUtilInit(
    designSize: const Size(390, 844),
    builder: (_, _) => MaterialApp(
      theme: AppTheme.lightTheme,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: SafeArea(child: child)),
      ),
    ),
  );

  test('App constants and branding assets use PAPS-II scale name only', () {
    expect(AppConstants.appName, ScaleInfo.titleAr);
    expect(AppConstants.appArabicName, ScaleInfo.titleAr);
    expect(AppConstants.appName.contains('لقاء'), isFalse);
    expect(AppConstants.appName.toUpperCase().contains('LIQAA'), isFalse);
    expect(File(AssetPaths.scaleCover).existsSync(), isTrue);
  });

  testWidgets(
    'SplashContent shows scale cover and Yasser side-by-side without overlap',
    (tester) async {
      for (final size in const [Size(360, 640), Size(390, 844)]) {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(wrap(const SplashContent()));
        await tester.pump(const Duration(milliseconds: 900));

        expect(find.text(ScaleInfo.titleAr), findsOneWidget);
        expect(find.text(ScaleInfo.authorShortName), findsOneWidget);
        expect(find.byType(YasserCharacter), findsOneWidget);

        final coverRect = tester.getRect(
          find.byWidgetPredicate(
            (w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName == AssetPaths.scaleCover,
          ),
        );
        final yasserRect = tester.getRect(find.byType(YasserCharacter));
        expect(
          coverRect.overlaps(yasserRect),
          isFalse,
          reason: 'Cover and Yasser must not overlap at $size',
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AuthGatewayView removes misleading quick-world shortcut and renders cleanly',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(wrap(const AuthGatewayView()));
      await tester.pumpAndSettle();

      expect(find.text('تسجيل الدخول'), findsOneWidget);
      expect(find.text('إنشاء حساب جديد'), findsOneWidget);
      expect(find.text('تجربة عالم ياسر السريعة'), findsNothing);
      expect(find.byType(YasserCharacter), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('AboutScaleView shows cover, doctor bio & scale overview', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(wrap(const AboutScaleView()));
    await tester.pumpAndSettle();

    expect(find.text('عن المقياس والمؤلف'), findsOneWidget);
    expect(
      find.text('${ScaleInfo.authorHonorific} ${ScaleInfo.authorName}'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('عن المقياس'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('عن المقياس'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'YasserRecordingButton supports both standard and compact sizes',
    (tester) async {
      var tapped = 0;
      await tester.pumpWidget(
        wrap(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              YasserRecordingButton(
                state: RecordingOrbState.idle,
                statusLabel: 'اضغط على المايك وانطق الكلمة',
                onTap: () => tapped++,
              ),
              YasserRecordingButton(
                size: 48,
                showStatusLabel: false,
                state: RecordingOrbState.idle,
                statusLabel: 'بدء تسجيل صوتي استئناسي',
                onTap: () => tapped++,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(find.text('اضغط على المايك وانطق الكلمة'), findsOneWidget);
      expect(find.text('بدء تسجيل صوتي استئناسي'), findsNothing);
      await tester.tap(find.byIcon(Icons.mic_rounded).first);
      await tester.pump();
      expect(tapped, 1);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'YasserEncouragementPool rotates varied non-repetitive phrases without بطل and maps to bundled WAVs',
    () {
      final pool = YasserEncouragementPool.instance..reset();
      final praises = List.generate(4, (_) => pool.nextPraise());
      expect(praises.map((e) => e.scriptId).toSet().length, 4);
      for (final p in [
        ...YasserEncouragementPool.praiseLines,
        ...YasserEncouragementPool.gentleRetryLines,
        ...YasserEncouragementPool.tapReactionLines,
      ]) {
        expect(p.arabicText.contains('بطل'), isFalse);
        final rel = YasserPrompt.bundledAssetPathForScript(p.scriptId);
        expect(rel, isNotNull);
        expect(File('assets/$rel').existsSync(), isTrue);
      }
      final t1 = pool.nextTapReaction();
      final t2 = pool.nextTapReaction();
      expect(t1.scriptId, isNot(equals(t2.scriptId)));
    },
  );
}
