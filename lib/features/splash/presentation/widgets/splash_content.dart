import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../app/dependency_injection/service_locator.dart';
import '../../../../core/animation/yasser/yasser_animation_state.dart';
import '../../../../core/audio/yasser_audio_coordinator.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/scale_info.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/yasser_avatar.dart';
import '../../../../core/widgets/yasser_character.dart';

/// Opening stage: balanced, overlap-free presentation of the printed PAPS-II
/// scale cover alongside Yasser, followed by the scale title, author credit,
/// and a clean loading greeting pill.
class SplashContent extends StatefulWidget {
  const SplashContent({super.key});

  @override
  State<SplashContent> createState() => _SplashContentState();
}

class _SplashContentState extends State<SplashContent> {
  bool _precached = false;
  bool _greetingPlayed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _greetingPlayed) return;
      _greetingPlayed = true;
      if (sl.isRegistered<YasserAudioCoordinator>()) {
        sl<YasserAudioCoordinator>().playLineOrFallback(
          scriptId: 'paps2_welcome_scale',
          arabicText:
              'أهلاً بيك في مقياس الوعي الصوتي المصوّر! أنا ياسر، يلا نبدأ رحلتنا سوا!',
        );
      }
    });
  }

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

    return LayoutBuilder(
      builder: (context, constraints) {
        final double availH = constraints.maxHeight;
        final double availW = constraints.maxWidth;
        final double horizontalPad = 20.w.clamp(16.0, 28.0);
        final double innerW = (availW - horizontalPad * 2).clamp(260.0, 440.0);

        // Compute side-by-side hero proportions with guaranteed non-overlap.
        final double stageH = (availH * 0.34).clamp(185.0, 275.0);
        final double maxCoverW = innerW * 0.50;
        final double coverH = (maxCoverW / (720 / 1008)).clamp(150.0, stageH);
        final double coverW = coverH * (720 / 1008);
        const double stageGap = 14.0;
        final double yasserW = (innerW - coverW - stageGap).clamp(96.0, 148.0);
        final double yasserH = (coverH * 0.90).clamp(150.0, 235.0);

        final content = ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: availH,
            maxWidth: innerW + horizontalPad * 2,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: 16.h.clamp(12.0, 22.0),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // ── Top abbreviation badge ───────────────────────────────
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: AppColors.surface,
                    shape: YasserShapes.squircle(
                      AppSpacing.radiusM,
                      side: const BorderSide(
                        color: AppColors.borderSoft,
                        width: 1.2,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 14.w,
                      vertical: 6.h,
                    ),
                    child: Text(
                      '${ScaleInfo.abbreviation} • ${ScaleInfo.populationAr}',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.primaryDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 14.h),

                // ── Side-by-side Cover & Yasser (zero overlap) ───────────
                Container(
                  width: innerW,
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 14.h,
                  ),
                  decoration: ShapeDecoration(
                    color: AppColors.surface.withValues(alpha: 0.72),
                    shape: YasserShapes.squircle(
                      AppSpacing.radiusXL,
                      side: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.18),
                        width: 1.4,
                      ),
                    ),
                    shadows: const [
                      BoxShadow(
                        color: AppColors.shadowWarm,
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _CoverCard(width: coverW, height: coverH),
                      const SizedBox(width: stageGap),
                      Flexible(
                        child: Hero(
                          tag: 'yasser_primary_stage_hero',
                          child: YasserCharacter(
                            state: YasserAnimationState.greeting,
                            width: yasserW,
                            height: yasserH,
                            showShadow: true,
                            enableTapReaction: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 18.h),

                // ── Title & Author Credit ────────────────────────────────
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      ScaleInfo.titleAr,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.displaySmall.copyWith(
                        color: AppColors.primaryDeep,
                        fontSize: 23.sp,
                        height: 1.3,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    const _AuthorCard(),
                  ],
                ),

                SizedBox(height: 16.h),

                // ── Clean Bottom Greeting / Loading Pill ─────────────────
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: AppColors.surface,
                    shape: YasserShapes.squircle(
                      AppSpacing.radiusL,
                      side: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.24),
                        width: 1.3,
                      ),
                    ),
                    shadows: const [
                      BoxShadow(
                        color: AppColors.shadowWarm,
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 18.w,
                      vertical: 11.h,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (animateLoops) ...[
                          const SizedBox(
                            width: 16,
                            height: 16,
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
                            size: 17,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 8.w),
                        ],
                        Flexible(
                          child: Text(
                            'أهلاً بيك! أنا ياسر، يلا نبدأ الرحلة سوا',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.labelLarge.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        return Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: content,
          ),
        );
      },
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
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderSoft, width: 1.2),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadowWarm,
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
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
            color: AppColors.primary.withValues(alpha: 0.25),
            width: 1.3,
          ),
        ),
        shadows: const [
          BoxShadow(
            color: AppColors.shadowWarm,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                color: AppColors.primaryDeep,
                size: 24,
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
