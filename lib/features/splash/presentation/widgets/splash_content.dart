import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/animation/yasser/yasser_animation_state.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/scale_info.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/yasser_avatar.dart';
import '../../../../core/widgets/yasser_character.dart';
import '../../../../core/widgets/yasser_speech_bubble.dart';

/// Opening stage: the scale's printed cover is on screen from the very first
/// frame, followed by the author credit card and Yasser's welcome.
class SplashContent extends StatefulWidget {
  const SplashContent({super.key});

  @override
  State<SplashContent> createState() => _SplashContentState();
}

class _SplashContentState extends State<SplashContent> {
  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage(AssetPaths.scaleCover), context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool reduced = YasserMotion.isReducedMotion(context);
    final bool animateLoops =
        YasserAvatar.enableRepeatingAnimations && !reduced;
    final double screenH = MediaQuery.sizeOf(context).height;
    final double coverH = (screenH * 0.40).clamp(250.0, 380.0);
    final double coverW = coverH * (720 / 1008);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 22.w),
      child: Column(
        children: [
          SizedBox(height: 8.h),
          // ── Cover + Yasser ────────────────────────────────────────────
          SizedBox(
            height: coverH + 8,
            width: coverW + 130.w,
            child: Stack(
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 0,
                  child: _CoverCard(width: coverW, height: coverH),
                ),
                Positioned(
                  bottom: -6,
                  left: 0,
                  child: Hero(
                    tag: 'yasser_primary_stage_hero',
                    child: YasserCharacter(
                      state: YasserAnimationState.greeting,
                      height: (coverH * 0.62).clamp(150.0, 220.0),
                      width: (coverH * 0.62 * 0.72).clamp(108.0, 158.0),
                      showShadow: true,
                      enableTapReaction: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),
          Text(
            ScaleInfo.titleAr,
            textAlign: TextAlign.center,
            style: AppTextStyles.displaySmall.copyWith(
              color: AppColors.primaryDeep,
              fontSize: 25.sp,
              height: 1.25,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            '${ScaleInfo.populationAr} • ${ScaleInfo.abbreviation}',
            textAlign: TextAlign.center,
            style: AppTextStyles.labelLarge.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 12.h),
          const _AuthorCard(),
          const Spacer(),
          YasserSpeechBubble(
            tailDirection: SpeechBubbleTailDirection.top,
            padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (animateLoops) ...[
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                ] else ...[
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8.w),
                ],
                Flexible(
                  child: Text(
                    'أهلاً بيك! أنا ياسر، يلا نبدأ الرحلة سوا',
                    style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 18.h),
        ],
      ),
    );
  }
}

class _CoverCard extends StatelessWidget {
  final double width;
  final double height;

  const _CoverCard({required this.width, required this.height});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'غلاف دليل ${ScaleInfo.fullTitleAr}',
      child: Transform.rotate(
        angle: -math.pi / 180 * 1.2,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadowWarm,
                blurRadius: 24,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              AssetPaths.scaleCover,
              width: width,
              height: height,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthorCard extends StatelessWidget {
  const _AuthorCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: AppColors.surface,
        shape: YasserShapes.squircle(
          AppSpacing.radiusL,
          side: BorderSide(
            color: AppColors.primary.withValues(alpha: 0.28),
            width: 1.4,
          ),
        ),
        shadows: const [
          BoxShadow(
            color: AppColors.shadowWarm,
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                color: AppColors.primaryDeep,
                size: 26,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'تأليف وإعداد',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    ScaleInfo.authorShortName,
                    style: AppTextStyles.titleMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${ScaleInfo.authorRoleLine1} • ${ScaleInfo.authorRoleLine3}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
