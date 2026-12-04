import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/dependency_injection/service_locator.dart';
import '../../../../core/audio/yasser_audio_coordinator.dart';
import '../../../../core/constants/asset_paths.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/world_painters/world_map_painter.dart';
import '../../../../core/widgets/yasser_surface_card.dart';
import '../../data/models/world_models.dart';
import '../../data/world_catalog.dart';
import '../cubits/child_world_cubit.dart';

class _InstrumentRegionStation {
  final String id;
  final String titleAr;
  final String parentLevelAr;
  final String subtitleAr;
  final bool isAvailable;
  final Offset anchorNormalized;
  final Color accentColor;
  final IconData icon;
  final List<String> page26Dimensions;

  const _InstrumentRegionStation({
    required this.id,
    required this.titleAr,
    required this.parentLevelAr,
    required this.subtitleAr,
    required this.isAvailable,
    required this.anchorNormalized,
    required this.accentColor,
    required this.icon,
    required this.page26Dimensions,
  });
}

const List<_InstrumentRegionStation> _kStations = [
  _InstrumentRegionStation(
    id: 'subscale_1',
    titleAr: 'تعرف الكلمة وتمييز الأصوات',
    parentLevelAr: 'المستوى العام الأول: الوعي بالكلمة',
    subtitleAr: '4 أبعاد • 18 مهمة',
    isAvailable: true,
    anchorNormalized: Offset(0.38, 0.80),
    accentColor: AppColors.primary,
    icon: Icons.record_voice_over_rounded,
    page26Dimensions: [
      'الانتباه للكلمات ومعرفتها',
      'التمييز بين الأصوات',
      'تذكر الأصوات',
      'الشكل والأرضية',
    ],
  ),
  _InstrumentRegionStation(
    id: 'subscale_2',
    titleAr: 'الوعي بالمقاطع',
    parentLevelAr: 'المستوى العام الأول: الوعي بالكلمة',
    subtitleAr: '3 أبعاد',
    isAvailable: false,
    anchorNormalized: Offset(0.66, 0.62),
    accentColor: AppColors.worldGardenAccent,
    icon: Icons.segment_rounded,
    page26Dimensions: [
      'تحديد المقطع',
      'تكملة الصوت الناقص في المقطع',
      'حذف المقاطع',
    ],
  ),
  _InstrumentRegionStation(
    id: 'subscale_3',
    titleAr: 'الوعي بالسجع والجناس',
    parentLevelAr: 'المستوى العام الأول: الوعي بالكلمة',
    subtitleAr: '3 أبعاد',
    isAvailable: false,
    anchorNormalized: Offset(0.34, 0.45),
    accentColor: AppColors.accentSky,
    icon: Icons.music_note_rounded,
    page26Dimensions: ['الوعي بالجناس', 'الوعي بالسجع', 'توليد كلمات جديدة'],
  ),
  _InstrumentRegionStation(
    id: 'subscale_4',
    titleAr: 'الوعي الفونيمي',
    parentLevelAr: 'المستوى العام الثاني: الوعي الفونيمي',
    subtitleAr: '6 أبعاد',
    isAvailable: false,
    anchorNormalized: Offset(0.50, 0.175),
    accentColor: AppColors.secondaryDeep,
    icon: Icons.auto_awesome_rounded,
    page26Dimensions: [
      'تحديد الفونيم المقابل',
      'عزل الفونيم',
      'تكملة الفونيم الناقص',
      'ضم الفونيمات',
      'تجزئة الفونيمات',
      'حذف الفونيمات',
    ],
  ),
];

/// Living storybook World Map uniting Yasser's illustrated path, the two Page-26
/// general awareness levels (`الوعي بالكلمة` & `الوعي الفونيمي`), specialist
/// clinical launch into Subscale 1, and a clearly separated Free Practice strip.
class WorldMapView extends StatefulWidget {
  final String? caseId;
  final String? caseName;
  final String? assessmentId;
  final VoidCallback? onReturnToCase;

  const WorldMapView({
    super.key,
    this.caseId,
    this.caseName,
    this.assessmentId,
    this.onReturnToCase,
  });

  @override
  State<WorldMapView> createState() => _WorldMapViewState();
}

class _WorldMapViewState extends State<WorldMapView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerController;
  bool _accessibleListMode = false;
  String _focusedStationId = 'subscale_1';

  @override
  void initState() {
    super.initState();
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = YasserMotion.isReducedMotion(context);
    if (reduced && _shimmerController.isAnimating) {
      _shimmerController.stop();
    } else if (!reduced && !_shimmerController.isAnimating) {
      _shimmerController.repeat();
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  _InstrumentRegionStation get _focusedStation =>
      _kStations.firstWhere((s) => s.id == _focusedStationId);

  void _playMapCue(String promptId, String fallbackAr) {
    if (!sl.isRegistered<YasserAudioCoordinator>()) return;
    sl<YasserAudioCoordinator>().playLineOrFallback(
      scriptId: promptId,
      arabicText: fallbackAr,
    );
  }

  void _handleStationTap(
    BuildContext context,
    _InstrumentRegionStation station,
  ) {
    setState(() => _focusedStationId = station.id);
    if (station.isAvailable) {
      _playMapCue(
        'map_welcome_word_awareness',
        'أهلاً بك في رحلة الوعي بالكلمة مع ياسر!',
      );
      if (widget.caseId != null && widget.caseId!.isNotEmpty) {
        context.push(
          AppRoutes.specialistSubscale1Path(
            widget.caseId!,
            assessmentId: widget.assessmentId,
          ),
        );
        return;
      }
      _showActiveStationPreviewSheet(context, station);
      return;
    }

    _playMapCue('map_coming_soon_cue', 'المحطة دي جاية قريبًا في عالم ياسر!');
    _showComingSoonDimensionsSheet(context, station);
  }

  void _openFreePracticeRegion(BuildContext context, WorldRegionId region) {
    if (sl.isRegistered<ChildWorldCubit>()) {
      sl<ChildWorldCubit>().setActiveDestination(region);
    } else {
      try {
        context.read<ChildWorldCubit>().setActiveDestination(region);
      } on Object {
        // Standalone test without cubit
      }
    }
    context.push('/adventure/${region.id}');
  }

  void _showActiveStationPreviewSheet(
    BuildContext context,
    _InstrumentRegionStation station,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          decoration: ShapeDecoration(
            color: AppColors.background,
            shape: YasserShapes.squircle(AppSpacing.radiusXL),
          ),
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  station.titleAr,
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  station.parentLevelAr,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.primaryDeep,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  'المراحل الأربع للمقياس الفرعي الأول:',
                  style: AppTextStyles.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8.h),
                for (int i = 0; i < station.page26Dimensions.length; i++)
                  Container(
                    margin: EdgeInsets.only(bottom: 6.h),
                    padding: EdgeInsets.symmetric(
                      horizontal: 10.w,
                      vertical: 8.h,
                    ),
                    decoration: ShapeDecoration(
                      color: AppColors.surface,
                      shape: YasserShapes.squircle(
                        12,
                        side: BorderSide(
                          color: i == 0
                              ? AppColors.primary.withValues(alpha: 0.45)
                              : AppColors.borderSoft,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: i == 0
                              ? AppColors.primarySoft
                              : AppColors.surfaceVariant,
                          child: Text(
                            '${i + 1}',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: i == 0
                                  ? AppColors.primaryDeep
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            station.page26Dimensions[i],
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: i == 0
                                ? AppColors.primarySoft
                                : AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            i == 0 ? 'تبدأ بها الرحلة' : 'مرحلة مستقلة',
                            style: AppTextStyles.labelSmall.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: i == 0
                                  ? AppColors.primaryDeep
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(height: 14.h),
                PrimaryButton(
                  label: 'استكشاف تدريب الكلمات والأصوات',
                  icon: const Icon(Icons.play_arrow_rounded),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openFreePracticeRegion(context, WorldRegionId.soundGarden);
                  },
                ),
                SizedBox(height: 8.h),
                SecondaryButton(
                  label: 'التقييم الإكلينيكي متاح من ملف الحالة للأخصائي',
                  icon: const Icon(Icons.medical_information_outlined),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showComingSoonDimensionsSheet(
    BuildContext context,
    _InstrumentRegionStation station,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          decoration: ShapeDecoration(
            color: AppColors.background,
            shape: YasserShapes.squircle(AppSpacing.radiusXL),
          ),
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        station.titleAr,
                        style: AppTextStyles.headlineSmall.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'قريبًا',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.secondaryDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  station.parentLevelAr,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  'الأبعاد والمهارات المقررة في ملخص المقياس (ص٢٦):',
                  style: AppTextStyles.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8.h),
                for (int i = 0; i < station.page26Dimensions.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: 5.h),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_clock_rounded,
                          size: 16,
                          color: station.accentColor,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            station.page26Dimensions[i],
                            style: AppTextStyles.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(height: 12.h),
                SecondaryButton(
                  label: 'فهمت',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reduced = YasserMotion.isReducedMotion(context);
    ChildWorldCubit? worldCubit;
    try {
      worldCubit = context.watch<ChildWorldCubit>();
    } on Object {
      worldCubit = sl.isRegistered<ChildWorldCubit>()
          ? sl<ChildWorldCubit>()
          : null;
    }

    final worldState =
        worldCubit?.state.worldState ??
        const ChildWorldState(profileId: 'profile_default');
    final completedRegions = worldState.completedAdventureIds
        .map(
          (advId) => WorldCatalog.adventures
              .where((a) => a.id == advId)
              .map((a) => a.regionId.id),
        )
        .expand((e) => e)
        .toSet();

    final content = SafeArea(
      bottom: false,
      child: Column(
        children: [
          if (widget.caseId != null && widget.caseId!.isNotEmpty)
            Container(
              margin: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 2.h),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: ShapeDecoration(
                color: AppColors.primarySoft,
                shape: YasserShapes.squircle(
                  16,
                  side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.4),
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.medical_services_outlined,
                    color: AppColors.primaryDeep,
                    size: 20,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'وضع الأخصائي',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.primaryDeep,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          widget.caseName ?? widget.caseId!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelLarge.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 6.w),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed:
                        widget.onReturnToCase ??
                        () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(
                              AppRoutes.specialistCasePath(widget.caseId!),
                            );
                          }
                        },
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 13,
                    ),
                    label: const Text('العودة لملف الحالة'),
                  ),
                ],
              ),
            ),
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 6.h),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'خريطة عالم ياسر',
                        style: AppTextStyles.headlineMedium,
                      ),
                      Text(
                        'رحلة الوعي الصوتي: الوعي بالكلمة ثم الوعي الفونيمي',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 6.w),
                Tooltip(
                  message: 'عن المقياس والمؤلف',
                  child: InkWell(
                    onTap: () => context.push(AppRoutes.about),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: ShapeDecoration(
                        color: AppColors.surface,
                        shape: YasserShapes.squircle(
                          12,
                          side: BorderSide(
                            color: AppColors.primary.withValues(alpha: 0.28),
                          ),
                        ),
                      ),
                      child: const Icon(
                        Icons.menu_book_rounded,
                        size: 19,
                        color: AppColors.primaryDeep,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 6.w),
                Semantics(
                  button: true,
                  label: _accessibleListMode
                      ? 'التبديل للخريطة المصورة'
                      : 'التبديل لقائمة سهلة القراءة',
                  child: ActionChip(
                    avatar: Icon(
                      _accessibleListMode
                          ? Icons.map_rounded
                          : Icons.format_list_bulleted_rounded,
                      size: 18,
                      color: AppColors.primaryDeep,
                    ),
                    label: Text(
                      _accessibleListMode ? 'خريطة' : 'قائمة',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.primaryDeep,
                      ),
                    ),
                    backgroundColor: AppColors.primaryContainer,
                    onPressed: () => setState(
                      () => _accessibleListMode = !_accessibleListMode,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _accessibleListMode
                ? _buildAccessibleList(context, completedRegions, worldState)
                : Padding(
                    padding: EdgeInsets.fromLTRB(14.w, 2.h, 14.w, 6.h),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final w = constraints.maxWidth;
                          final h = constraints.maxHeight;
                          final focused = _focusedStation;
                          final activeAnchor = focused.id == 'subscale_1'
                              ? Offset(
                                  (focused.anchorNormalized.dx * w + 96).clamp(
                                    8.0,
                                    math.max(8.0, w - 58),
                                  ),
                                  (focused.anchorNormalized.dy * h - 24).clamp(
                                    38.0,
                                    math.max(38.0, h - 60),
                                  ),
                                )
                              : Offset(
                                  (focused.anchorNormalized.dx * w - 26).clamp(
                                    8.0,
                                    math.max(8.0, w - 58),
                                  ),
                                  (focused.anchorNormalized.dy * h - 76).clamp(
                                    38.0,
                                    math.max(38.0, h - 60),
                                  ),
                                );
                          final walkerLeft = activeAnchor.dx.toDouble();
                          final walkerTop = activeAnchor.dy.toDouble();

                          return Stack(
                            children: [
                              Positioned.fill(
                                child: AnimatedBuilder(
                                  animation: _shimmerController,
                                  builder: (context, _) {
                                    return RepaintBoundary(
                                      child: CustomPaint(
                                        painter: WorldMapTerrainPainter(
                                          shimmerPhase: reduced
                                              ? 0.0
                                              : _shimmerController.value,
                                          completedRegions: completedRegions,
                                          selectedRegionId: _focusedStationId,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),

                              // Top Level 2 band header (without duplicate 'قريبًا' badge overlapping card)
                              const Positioned(
                                top: 8,
                                right: 12,
                                child: _LevelHeaderChip(
                                  levelTag: 'المستوى العام الثاني',
                                  title: 'مقياس الوعي الفونيمي',
                                  color: AppColors.secondaryDeep,
                                  bgColor: AppColors.secondaryUltraLight,
                                ),
                              ),

                              // Level 1 band header pinned cleanly above the Level 1 meadow trail
                              Positioned(
                                top: h * 0.295,
                                right: 12,
                                child: const _LevelHeaderChip(
                                  levelTag: 'المستوى العام الأول',
                                  title: 'الوعي بالكلمة',
                                  color: AppColors.primaryDeep,
                                  bgColor: AppColors.primarySoft,
                                ),
                              ),

                              ..._kStations.map((station) {
                                final isFocused =
                                    _focusedStationId == station.id;
                                final cardW = w < 350 ? 148.0 : 168.0;
                                final left =
                                    (station.anchorNormalized.dx * w -
                                            cardW / 2)
                                        .clamp(
                                          8.0,
                                          math.max(8.0, w - cardW - 8),
                                        )
                                        .toDouble();
                                final top =
                                    (station.anchorNormalized.dy * h - 36)
                                        .clamp(38.0, math.max(38.0, h - 86))
                                        .toDouble();

                                return Positioned(
                                  left: left,
                                  top: top,
                                  child: Semantics(
                                    button: true,
                                    label:
                                        '${station.titleAr} - ${station.isAvailable ? "متاح الآن" : "قريبًا"}',
                                    child: InkWell(
                                      onTap: () =>
                                          _handleStationTap(context, station),
                                      borderRadius: BorderRadius.circular(18),
                                      child: AnimatedScale(
                                        duration: YasserMotion.effective(
                                          context,
                                          const Duration(milliseconds: 200),
                                        ),
                                        scale: isFocused ? 1.04 : 1.0,
                                        child: Container(
                                          width: cardW,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          decoration: ShapeDecoration(
                                            color: station.isAvailable
                                                ? Colors.white.withValues(
                                                    alpha: 0.99,
                                                  )
                                                : Colors.white.withValues(
                                                    alpha: 0.88,
                                                  ),
                                            shape: YasserShapes.squircle(
                                              18,
                                              side: BorderSide(
                                                color: isFocused
                                                    ? station.accentColor
                                                    : (station.isAvailable
                                                          ? AppColors.primary
                                                          : AppColors
                                                                .borderSoft),
                                                width: isFocused ? 2.4 : 1.3,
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
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Icon(
                                                    station.icon,
                                                    size: 16,
                                                    color: station.accentColor,
                                                  ),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 7,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: station.isAvailable
                                                          ? AppColors
                                                                .primarySoft
                                                          : AppColors
                                                                .secondarySoft,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        if (!station
                                                            .isAvailable) ...[
                                                          Icon(
                                                            Icons
                                                                .lock_outline_rounded,
                                                            size: 10,
                                                            color: AppColors
                                                                .secondaryDeep,
                                                          ),
                                                          const SizedBox(
                                                            width: 3,
                                                          ),
                                                        ],
                                                        Text(
                                                          station.isAvailable
                                                              ? 'متاح الآن'
                                                              : 'قريبًا',
                                                          style: AppTextStyles
                                                              .labelSmall
                                                              .copyWith(
                                                                fontSize: 9.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                color:
                                                                    station
                                                                        .isAvailable
                                                                    ? AppColors
                                                                          .primaryDeep
                                                                    : AppColors
                                                                          .secondaryDeep,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                station.titleAr,
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.labelSmall
                                                    .copyWith(
                                                      color:
                                                          AppColors.textPrimary,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      height: 1.18,
                                                    ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                station.subtitleAr,
                                                textAlign: TextAlign.center,
                                                style: AppTextStyles.labelSmall
                                                    .copyWith(
                                                      fontSize: 9.5,
                                                      color: AppColors
                                                          .textSecondary,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),

                              // Walking Yasser character moving cleanly along the map path
                              AnimatedPositioned(
                                duration: reduced
                                    ? Duration.zero
                                    : const Duration(milliseconds: 550),
                                curve: Curves.easeOutCubic,
                                left: walkerLeft,
                                top: walkerTop,
                                child: IgnorePointer(
                                  child: RepaintBoundary(
                                    child: Container(
                                      width: 52,
                                      height: 52,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white.withValues(
                                          alpha: 0.92,
                                        ),
                                        border: Border.all(
                                          color: AppColors.primary,
                                          width: 2,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: AppColors.shadowWarm,
                                            blurRadius: 8,
                                            offset: Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      padding: const EdgeInsets.all(3),
                                      child: ClipOval(
                                        child: Image.asset(
                                          AssetPaths.yasserWalking,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, _, _) => const Icon(
                                            Icons.directions_walk_rounded,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
          ),
          // Clearly separated Free Practice strip linking to existing child adventures
          _FreePracticeStrip(
            worldState: worldState,
            completedRegions: completedRegions,
            onOpenRegion: (region) => _openFreePracticeRegion(context, region),
          ),
        ],
      ),
    );

    if (widget.caseId != null && widget.caseId!.isNotEmpty) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: content),
      );
    }
    return content;
  }

  Widget _buildAccessibleList(
    BuildContext context,
    Set<String> completedRegions,
    ChildWorldState worldState,
  ) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 16.h),
      children: [
        Text(
          'محطات المقياس المنظمة (ص٢٦)',
          style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 8.h),
        for (final station in _kStations) ...[
          YasserSurfaceCard(
            borderColor: station.isAvailable
                ? AppColors.primary.withValues(alpha: 0.5)
                : AppColors.borderSoft,
            padding: EdgeInsets.all(14.w),
            onTap: () => _handleStationTap(context, station),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: ShapeDecoration(
                    color: station.accentColor.withValues(alpha: 0.14),
                    shape: YasserShapes.squircle(14),
                  ),
                  child: Icon(
                    station.icon,
                    color: station.accentColor,
                    size: 24,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(station.titleAr, style: AppTextStyles.titleMedium),
                      Text(
                        '${station.parentLevelAr} • ${station.subtitleAr}',
                        style: AppTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: station.isAvailable
                        ? AppColors.primarySoft
                        : AppColors.secondarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    station.isAvailable ? 'متاح الآن' : 'قريبًا',
                    style: AppTextStyles.labelSmall.copyWith(
                      fontWeight: FontWeight.w800,
                      color: station.isAvailable
                          ? AppColors.primaryDeep
                          : AppColors.secondaryDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
        ],
      ],
    );
  }
}

class _LevelHeaderChip extends StatelessWidget {
  final String levelTag;
  final String title;
  final Color color;
  final Color bgColor;

  const _LevelHeaderChip({
    required this.levelTag,
    required this.title,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: bgColor.withValues(alpha: 0.95),
        shape: YasserShapes.squircle(
          14,
          side: BorderSide(color: color.withValues(alpha: 0.28)),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$levelTag • ',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            title,
            style: AppTextStyles.labelSmall.copyWith(
              color: color,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _FreePracticeStrip extends StatelessWidget {
  final ChildWorldState worldState;
  final Set<String> completedRegions;
  final void Function(WorldRegionId region) onOpenRegion;

  const _FreePracticeStrip({
    required this.worldState,
    required this.completedRegions,
    required this.onOpenRegion,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        border: const Border(top: BorderSide(color: AppColors.borderSoft)),
      ),
      padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 10.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.sports_esports_rounded,
                size: 16,
                color: AppColors.primaryDeep,
              ),
              SizedBox(width: 6.w),
              Text(
                'مغامرات التدريب الحر',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.primaryDeep,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'أنشطة نطق منفصلة عن التقييم',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          SizedBox(
            height: 62,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: WorldRegionId.values.length,
              separatorBuilder: (_, _) => SizedBox(width: 8.w),
              itemBuilder: (context, index) {
                final region = WorldRegionId.values[index];
                final adv = WorldCatalog.adventureForRegion(region);
                final doneSteps = adv.steps
                    .where(
                      (s) => worldState.completedActivityIds.contains(s.id),
                    )
                    .length;
                final completed = completedRegions.contains(region.id);
                return InkWell(
                  onTap: () => onOpenRegion(region),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: ShapeDecoration(
                      color: region.softColor.withValues(alpha: 0.65),
                      shape: YasserShapes.squircle(
                        14,
                        side: BorderSide(
                          color: region.accentColor.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(region.icon, size: 18, color: region.accentColor),
                        const SizedBox(width: 6),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              region.titleAr,
                              style: AppTextStyles.labelSmall.copyWith(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              completed
                                  ? 'مكتمل ✓'
                                  : '$doneSteps من ${adv.steps.length}',
                              style: AppTextStyles.labelSmall.copyWith(
                                fontSize: 10,
                                color: region.deepColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
