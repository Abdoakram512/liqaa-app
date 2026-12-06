import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../app/dependency_injection/service_locator.dart';
import '../../../../core/audio/yasser_audio_coordinator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/world_painters/illustrated_object_painter.dart';
import '../../data/models/onboarding_item_model.dart';
import 'onboarding_character_scene.dart';

class OnboardingPageItem extends StatefulWidget {
  final OnboardingItemModel item;
  final bool isActive;
  final double parallaxOffset;

  const OnboardingPageItem({
    super.key,
    required this.item,
    this.isActive = true,
    this.parallaxOffset = 0.0,
  });

  @override
  State<OnboardingPageItem> createState() => _OnboardingPageItemState();
}

class _OnboardingPageItemState extends State<OnboardingPageItem> {
  bool _interacted = false;
  bool _narratedOnce = false;

  (String scriptId, String arabicText) get _narrationSpec {
    return switch (widget.item.environment) {
      OnboardingEnvironment.welcomeSound => (
        'onboarding_paps_welcome',
        'أهلاً بيكم! أنا ياسر، ومعاكم النهارده في مقياس الوعي الصوتي المصور، من إعداد الأستاذ الدكتور عادل عبدالله محمد.',
      ),
      OnboardingEnvironment.soundPuzzle => (
        'onboarding_paps_explore',
        'هنتعرف سوا على الأصوات والكلمات بصور جميلة وألعاب لطيفة، ومن غير أي توتر أو ضغط!',
      ),
      OnboardingEnvironment.celebrationLaunch => (
        'onboarding_paps_ready',
        'جاهزين نبدأ رحلتنا الجميلة؟ يلا بينا نكتشف عالم الأصوات سوا بكل حب وتشجيع!',
      ),
    };
  }

  @override
  void initState() {
    super.initState();
    if (widget.isActive) {
      _scheduleChapterNarration();
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingPageItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _narratedOnce = false;
      _scheduleChapterNarration();
    } else if (oldWidget.isActive && !widget.isActive) {
      if (sl.isRegistered<YasserAudioCoordinator>()) {
        sl<YasserAudioCoordinator>().stopVoice();
      }
    }
  }

  @override
  void dispose() {
    if (widget.isActive && sl.isRegistered<YasserAudioCoordinator>()) {
      sl<YasserAudioCoordinator>().stopVoice();
    }
    super.dispose();
  }

  void _scheduleChapterNarration() {
    if (_narratedOnce || !sl.isRegistered<YasserAudioCoordinator>()) return;
    _narratedOnce = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isActive) return;
      _playChapterNarration();
    });
  }

  Future<void> _playChapterNarration() async {
    if (!sl.isRegistered<YasserAudioCoordinator>()) return;
    final (scriptId, arabicText) = _narrationSpec;
    await sl<YasserAudioCoordinator>().playLineOrFallback(
      scriptId: scriptId,
      arabicText: arabicText,
    );
  }

  Future<void> _triggerMiniDemo() async {
    setState(() => _interacted = !_interacted);
    if (!sl.isRegistered<YasserAudioCoordinator>()) return;
    final coord = sl<YasserAudioCoordinator>();
    if (widget.item.environment == OnboardingEnvironment.soundPuzzle) {
      await coord.playLineOrFallback(
        scriptId: 'word_kora',
        arabicText: 'كورة',
        assetPath: 'assets/pronunciation/prompts/kora.wav',
      );
    } else {
      await _playChapterNarration();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = YasserMotion.isReducedMotion(context);
    final item = widget.item;

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isCompactHeight = constraints.maxHeight < 520;

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: Column(
            children: [
              Expanded(
                flex: isCompactHeight ? 5 : 6,
                child: OnboardingCharacterScene(
                  item: item,
                  isActive: widget.isActive,
                  parallaxOffset: widget.parallaxOffset,
                ),
              ),
              SizedBox(height: 10.h),
              Expanded(
                flex: isCompactHeight ? 5 : 4,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSpacing.maxFormWidth,
                    ),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: AppColors.surface.withValues(alpha: 0.94),
                          shape: YasserShapes.squircle(
                            AppSpacing.radiusL,
                            side: const BorderSide(
                              color: AppColors.borderSoft,
                              width: 1.3,
                            ),
                          ),
                          shadows: const [
                            BoxShadow(
                              color: AppColors.shadowWarm,
                              blurRadius: 14,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 18.w,
                            vertical: 14.h,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: item.badgeBackgroundColor,
                                  shape: YasserShapes.squircle(12),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 4.h,
                                  ),
                                  child: Text(
                                    item.badgeKey.tr(),
                                    style: AppTextStyles.badgeLabel.copyWith(
                                      color:
                                          item.accentColor == AppColors.primary
                                          ? AppColors.primaryDeep
                                          : item.accentColor,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: 8.h),
                              () {
                                final titleWidget = Text(
                                  item.titleKey.tr(),
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.headlineLarge.copyWith(
                                    color: AppColors.textPrimary,
                                    fontSize: 19.sp,
                                    height: 1.3,
                                  ),
                                );
                                if (reduced) return titleWidget;
                                return titleWidget
                                    .animate(key: ValueKey('title_${item.id}'))
                                    .fadeIn(duration: 280.ms);
                              }(),
                              SizedBox(height: 6.h),
                              () {
                                final descWidget = Text(
                                  item.subtitleKey.tr(),
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                    height: 1.45,
                                  ),
                                );
                                if (reduced) return descWidget;
                                return descWidget
                                    .animate(key: ValueKey('desc_${item.id}'))
                                    .fadeIn(delay: 70.ms, duration: 300.ms);
                              }(),
                              SizedBox(height: 10.h),
                              ActionChip(
                                avatar: IllustratedVocabularyWidget(
                                  objectKey:
                                      item.environment ==
                                          OnboardingEnvironment.soundPuzzle
                                      ? 'kora'
                                      : (item.environment ==
                                                OnboardingEnvironment
                                                    .celebrationLaunch
                                            ? 'flower'
                                            : 'star'),
                                  size: 18,
                                ),
                                label: Text(
                                  _interacted
                                      ? (item.environment ==
                                                OnboardingEnvironment
                                                    .soundPuzzle
                                            ? 'سمعت "كورة"! صوت جميل'
                                            : 'أهلاً بيك معنا في الرحلة!')
                                      : (item.environment ==
                                                OnboardingEnvironment
                                                    .soundPuzzle
                                            ? 'جرّب تلمس: اسمع كلمة كورة'
                                            : (item.environment ==
                                                      OnboardingEnvironment
                                                          .celebrationLaunch
                                                  ? 'اسمع تشجيع ياسر للبداية'
                                                  : 'اسمع ترحيب ياسر بالمقياس')),
                                ),
                                backgroundColor: item.badgeBackgroundColor,
                                onPressed: _triggerMiniDemo,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
