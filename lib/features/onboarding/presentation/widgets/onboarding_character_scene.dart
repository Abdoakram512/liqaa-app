import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/animation/yasser/yasser_animation_state.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/yasser_avatar.dart';
import '../../../../core/widgets/yasser_character.dart';
import '../../data/models/onboarding_item_model.dart';

/// Overlap-free expressive stage for each chapter of Yasser's onboarding story.
///
/// Uses explicit vertical separation between the top chapter badge and Yasser's
/// stage, plus responsive [LayoutBuilder] sizing so decorative accents stay in
/// outer margins and never collide with Yasser's head or body on any screen.
class OnboardingCharacterScene extends StatelessWidget {
  final OnboardingItemModel item;
  final bool isActive;
  final double parallaxOffset;

  const OnboardingCharacterScene({
    super.key,
    required this.item,
    this.isActive = true,
    this.parallaxOffset = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    final bool reduced = YasserMotion.isReducedMotion(context);
    final double px = reduced ? 0.0 : parallaxOffset * 14.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxW = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 340.0;
        final double maxH = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 340.0;

        final (
          YasserAnimationState pose,
          Color tint,
          Color border,
          int styleIndex,
          Widget topBadge,
          List<Widget> Function(double w, double h) sideAccents,
        ) = switch (item.environment) {
          OnboardingEnvironment.welcomeSound => (
            YasserAnimationState.onboardingWelcome,
            AppColors.primaryContainer,
            AppColors.primary,
            0,
            _buildTopPill(
              icon: Icons.waving_hand_rounded,
              iconColor: AppColors.primary,
              label: 'أهلاً بيكم! أنا ياسر',
              borderColor: AppColors.primary.withValues(alpha: 0.28),
            ),
            (double w, double h) => w < 250
                ? const <Widget>[]
                : [
                    Positioned(
                      top: h * 0.12,
                      right: (10 - px * 0.5).clamp(2.0, 24.0),
                      child: _buildPhonemeTile(
                        'أ',
                        AppColors.primary,
                        1,
                        reduced,
                      ),
                    ),
                    Positioned(
                      bottom: h * 0.16,
                      left: (10 + px * 0.5).clamp(2.0, 24.0),
                      child: _buildPhonemeTile(
                        'ب',
                        AppColors.secondary,
                        2,
                        reduced,
                      ),
                    ),
                  ],
          ),
          OnboardingEnvironment.soundPuzzle => (
            YasserAnimationState.onboardingDiscovery,
            AppColors.secondaryContainer,
            AppColors.secondary,
            1,
            _buildTopPill(
              icon: Icons.graphic_eq_rounded,
              iconColor: AppColors.secondary,
              label: '103 بطاقة صوتية مصوّرة',
              borderColor: AppColors.secondary.withValues(alpha: 0.30),
            ),
            (double w, double h) => w < 250
                ? const <Widget>[]
                : [
                    Positioned(
                      top: h * 0.12,
                      left: (8 + px * 0.4).clamp(2.0, 22.0),
                      child: _buildPhonemeTile(
                        'س',
                        AppColors.accentMintDark,
                        1,
                        reduced,
                      ),
                    ),
                    Positioned(
                      bottom: h * 0.18,
                      right: (8 - px * 0.4).clamp(2.0, 22.0),
                      child: _buildPhonemeTile(
                        'ر',
                        AppColors.secondary,
                        2,
                        reduced,
                      ),
                    ),
                  ],
          ),
          OnboardingEnvironment.celebrationLaunch => (
            YasserAnimationState.onboardingReady,
            AppColors.accentGoldSoft,
            AppColors.primary,
            2,
            _buildTopPill(
              icon: Icons.workspace_premium_rounded,
              iconColor: AppColors.primary,
              label: 'عالم الأصوات المصوّر',
              borderColor: AppColors.primary.withValues(alpha: 0.28),
            ),
            (double w, double h) => w < 250
                ? const <Widget>[]
                : [
                    Positioned(
                      top: h * 0.14,
                      right: (14 - px * 0.4).clamp(4.0, 26.0),
                      child: Image.asset(
                        AssetPaths.phonemeStar,
                        width: 30,
                        height: 30,
                      ),
                    ),
                    Positioned(
                      bottom: h * 0.22,
                      left: (14 + px * 0.4).clamp(4.0, 26.0),
                      child: Image.asset(
                        AssetPaths.phonemeStar,
                        width: 24,
                        height: 24,
                      ),
                    ),
                  ],
          ),
        };

        // Keep top badge strictly above Yasser's stage — never overlapping.
        return SizedBox(
          width: maxW,
          height: maxH,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 10),
                child: reduced
                    ? topBadge
                    : topBadge
                          .animate(target: isActive ? 1 : 0)
                          .fadeIn(duration: 240.ms),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, stageBox) {
                    final double stageW = stageBox.maxWidth;
                    final double stageH = stageBox.maxHeight;
                    final double charH = (stageH * 0.92).clamp(135.0, 265.0);
                    final double charW = (charH * 0.70).clamp(
                      96.0,
                      (stageW * 0.62).clamp(96.0, 200.0),
                    );

                    return ClipRect(
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _OnboardingStagePainter(
                                  primaryTint: tint,
                                  accentBorder: border,
                                  styleIndex: styleIndex,
                                ),
                              ),
                            ),
                          ),
                          ...sideAccents(stageW, stageH),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: YasserCharacter(
                                state: isActive
                                    ? pose
                                    : YasserAnimationState.idle,
                                poseStartDelay: const Duration(
                                  milliseconds: 160,
                                ),
                                height: charH,
                                width: charW,
                                showShadow: true,
                                enableTapReaction: false,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopPill({
    required IconData icon,
    required Color iconColor,
    required String label,
    required Color borderColor,
  }) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: AppColors.surface,
        shape: YasserShapes.squircle(
          AppSpacing.radiusM,
          side: BorderSide(color: borderColor, width: 1.4),
        ),
        shadows: const [
          BoxShadow(
            color: AppColors.shadowWarm,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: iconColor),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhonemeTile(
    String letter,
    Color color,
    int delayIndex,
    bool reduced,
  ) {
    final tile = DecoratedBox(
      decoration: ShapeDecoration(
        color: AppColors.surface,
        shape: YasserShapes.squircle(
          13,
          side: BorderSide(color: color.withValues(alpha: 0.35), width: 1.5),
        ),
        shadows: [
          BoxShadow(
            color: color.withValues(alpha: 0.20),
            blurRadius: 0,
            offset: const Offset(0, 3),
          ),
          const BoxShadow(
            color: AppColors.shadowWarm,
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: SizedBox(
        width: 40,
        height: 42,
        child: Center(
          child: Text(
            letter,
            style: AppTextStyles.titleMedium.copyWith(
              color: color,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );

    if (!YasserAvatar.enableRepeatingAnimations || reduced) {
      return tile;
    }

    return tile
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .moveY(
          begin: -3,
          end: 3,
          duration: (2200 + delayIndex * 280).ms,
          curve: Curves.easeInOutSine,
        );
  }
}

class _OnboardingStagePainter extends CustomPainter {
  final Color primaryTint;
  final Color accentBorder;
  final int styleIndex;

  const _OnboardingStagePainter({
    required this.primaryTint,
    required this.accentBorder,
    required this.styleIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.56);
    final double radius = (size.shortestSide * 0.44).clamp(64.0, 132.0);

    final fillPaint = Paint()
      ..color = primaryTint.withValues(alpha: 0.62)
      ..style = PaintingStyle.fill;

    final path = Path();
    if (styleIndex == 0) {
      path.addOval(
        Rect.fromCenter(
          center: center,
          width: radius * 2.0,
          height: radius * 1.82,
        ),
      );
    } else if (styleIndex == 1) {
      path.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center,
            width: radius * 2.02,
            height: radius * 1.84,
          ),
          Radius.circular(radius * 0.58),
        ),
      );
    } else {
      path.addOval(
        Rect.fromCenter(
          center: center,
          width: radius * 2.06,
          height: radius * 1.86,
        ),
      );
    }
    canvas.drawPath(path, fillPaint);

    final ringPaint = Paint()
      ..color = accentBorder.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(path, ringPaint);

    // Soft ground shadow oval beneath Yasser's feet
    final shadowPaint = Paint()
      ..color = AppColors.shadowWarm.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height - 10),
        width: radius * 1.25,
        height: 14,
      ),
      shadowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _OnboardingStagePainter oldDelegate) =>
      oldDelegate.primaryTint != primaryTint ||
      oldDelegate.accentBorder != accentBorder ||
      oldDelegate.styleIndex != styleIndex;
}
