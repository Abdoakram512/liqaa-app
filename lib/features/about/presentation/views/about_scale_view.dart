import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/asset_paths.dart';
import '../../../../core/constants/scale_info.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/phonological_background.dart';
import '../../../../core/widgets/yasser_surface_card.dart';

/// About screen: the scale's cover, its author and a short, source-faithful
/// overview. Reachable from the sign-in gateway without an account.
class AboutScaleView extends StatelessWidget {
  const AboutScaleView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('عن المقياس والمؤلف'),
        leading: IconButton(
          tooltip: 'رجوع',
          icon: const Icon(Icons.arrow_forward_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/auth'),
        ),
      ),
      body: PhonologicalBackground(
        variant: PhonologicalSceneVariant.sunriseArch,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 28.h),
                children: [
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.shadowWarm,
                            blurRadius: 22,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.asset(
                          AssetPaths.scaleCover,
                          height: 330.h.clamp(240.0, 380.0),
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                          semanticLabel: 'غلاف دليل ${ScaleInfo.fullTitleAr}',
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    ScaleInfo.fullTitleAr,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.headlineSmall.copyWith(
                      color: AppColors.primaryDeep,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    '${ScaleInfo.abbreviation} • ${ScaleInfo.editionAr} • ${ScaleInfo.manualAr}',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  _Section(
                    icon: Icons.workspace_premium_rounded,
                    title: 'المؤلف',
                    children: [
                      Text(
                        '${ScaleInfo.authorHonorific} ${ScaleInfo.authorName}',
                        style: AppTextStyles.titleLarge.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '${ScaleInfo.authorRoleLine1}\n${ScaleInfo.authorRoleLine2}\n${ScaleInfo.authorRoleLine3}',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.6,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(ScaleInfo.authorBio, style: _body),
                    ],
                  ),
                  _Section(
                    icon: Icons.menu_book_rounded,
                    title: 'عن المقياس',
                    children: [
                      Text(ScaleInfo.purpose, style: _body),
                      SizedBox(height: 8.h),
                      Text(ScaleInfo.structure, style: _body),
                      SizedBox(height: 8.h),
                      Text(ScaleInfo.subscale1, style: _body),
                    ],
                  ),
                  _Section(
                    icon: Icons.verified_user_rounded,
                    title: 'السرية والمرجعية',
                    children: [
                      Text(ScaleInfo.confidentiality, style: _body),
                      SizedBox(height: 8.h),
                      Text(ScaleInfo.examinerNote, style: _body),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static TextStyle get _body => AppTextStyles.bodyMedium.copyWith(height: 1.7);
}

class _Section extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _Section({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 14.h),
      child: YasserSurfaceCard(
        padding: EdgeInsets.all(16.w),
        radius: AppSpacing.radiusL,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primaryDeep, size: 22),
                SizedBox(width: 8.w),
                Text(
                  title,
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.primaryDeep,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            ...children,
          ],
        ),
      ),
    );
  }
}
