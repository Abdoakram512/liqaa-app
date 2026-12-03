import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/yasser_surface_card.dart';
import '../../data/models/specialist_models.dart';

/// Displays the original Sections 1, 2, 3, and 4 assessment tables and
/// interpretation guide from "مقياس الوعي الصوتي المصوّر للأطفال العاديين وذوي الإعاقات".
///
/// Any unassessed or unavailable score renders empty (`—`), never mocked or
/// defaulted to `0`.
class AssessmentResultTablesWidget extends StatelessWidget {
  final AssessmentRecord assessment;

  const AssessmentResultTablesWidget({super.key, required this.assessment});

  String _formatNullableInt(int? value) => value == null ? '—' : '$value';

  String _formatNullableString(String? value) =>
      value == null || value.trim().isEmpty ? '—' : value.trim();

  @override
  Widget build(BuildContext context) {
    final subscales = assessment.normalizedSubscaleResults;
    final composite = assessment.compositeResult;
    final matchedBand = interpretCompositeAwarenessIndex(
      composite.compositeAwarenessIndex,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section 1: أداء الطفل على المقاييس الفرعية
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            radius: AppSpacing.radiusL,
            lipDepth: 3.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'القسم الأول: أداء الطفل على المقاييس الفرعية',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.primaryDeep,
                  ),
                ),
                SizedBox(height: 10.h),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(
                      AppColors.primarySoft.withValues(alpha: 0.45),
                    ),
                    border: TableBorder.all(
                      color: AppColors.borderSoft,
                      width: 1,
                    ),
                    columnSpacing: 16.w,
                    horizontalMargin: 10.w,
                    columns: const [
                      DataColumn(label: Text('م')),
                      DataColumn(label: Text('المستوى')),
                      DataColumn(label: Text('الدرجة الخام')),
                      DataColumn(label: Text('الرتب المئينية')),
                      DataColumn(label: Text('الدرجات التائية')),
                      DataColumn(label: Text('الدرجات الموزونة')),
                    ],
                    rows: [
                      for (final entry in subscales)
                        DataRow(
                          cells: [
                            DataCell(Text('${entry.subscale.number}')),
                            DataCell(Text(entry.subscale.arabicTitle)),
                            DataCell(
                              Center(
                                child: Text(_formatNullableInt(entry.rawScore)),
                              ),
                            ),
                            DataCell(
                              Center(
                                child: Text(
                                  _formatNullableString(entry.percentileRank),
                                ),
                              ),
                            ),
                            DataCell(
                              Center(
                                child: Text(_formatNullableInt(entry.tScore)),
                              ),
                            ),
                            DataCell(
                              Center(
                                child: Text(
                                  _formatNullableInt(entry.weightedScore),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 14.h),

          // Section 2: الأداء المركب
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            radius: AppSpacing.radiusL,
            lipDepth: 3.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'القسم الثاني: الأداء المركب',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.primaryDeep,
                  ),
                ),
                SizedBox(height: 10.h),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _buildCompositeTable(composite),
                ),
              ],
            ),
          ),

          SizedBox(height: 14.h),

          // Section 3: الدليل الإرشادي لتفسير الدرجات
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            radius: AppSpacing.radiusL,
            lipDepth: 3.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'القسم الثالث: الدليل الإرشادي لتفسير الدرجات',
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.primaryDeep,
                  ),
                ),
                SizedBox(height: 8.h),
                if (matchedBand == null)
                  Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: ShapeDecoration(
                      color: AppColors.surfaceVariant,
                      shape: YasserShapes.squircle(12),
                    ),
                    child: Text(
                      'لم تتوفر بعد درجة «مؤشر مستوى الوعي/ الدرجة المركبة» لهذا التقييم. لا يُطبَّق التفسير الإرشادي على الدرجات الفرعية أو التدريبية.',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: ShapeDecoration(
                      color: AppColors.secondarySoft,
                      shape: YasserShapes.squircle(12),
                    ),
                    child: Text(
                      'المستوى المطابق للمؤشر المركب (${composite.compositeAwarenessIndex}): ${matchedBand.levelLabel} — ${matchedBand.description}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.secondaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                SizedBox(height: 10.h),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: _buildInterpretationGuideTable(matchedBand),
                ),
              ],
            ),
          ),

          SizedBox(height: 14.h),

          // Section 4: إرشادات لتطبيق المقياس وتصحيحه (legible excerpt)
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            radius: AppSpacing.radiusL,
            lipDepth: 2.0,
            child: Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'القسم الرابع: إرشادات لتطبيق المقياس وتصحيحه',
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                subtitle: Text(
                  'مرجع التعليمات وتصحيح الاستجابات من الاستمارة الأصلية',
                  style: AppTextStyles.labelSmall,
                ),
                children: [
                  Text(
                    'يهدف هذا المقياس إلى تحديد وتقييم مستوى الوعي الفونولوجي أو الصوتي للأطفال بالمستويين العامين المتضمنين فيه وهما الوعي بالكلمة، والوعي الفونيمي وما يتضمناه من مستويات أربعة فرعية هي تعرف الكلمة، والوعي بالمقاطع، والوعي بالسجع والجناس، والوعي الفونيمي، بحيث تُخصَّص درجة واحدة للاستجابة الصحيحة، وصفر للاستجابة الخاطئة أو عدم الاستجابة، وتتراوح درجات المقاييس الفرعية الثلاثة الأولى (البعد العام الأول) بين صفر - 54 درجة.\n\n'
                    'ملاحظة مصدرية: تستمر بقية السطر الأخير من القسم الرابع خارج إطار الصورة المرفقة ولا تُستكمل بتخمين.',
                    style: AppTextStyles.bodySmall.copyWith(height: 1.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompositeTable(CompositePerformanceResult composite) {
    final w = composite.subscaleWeightedScores;
    return Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      border: TableBorder.all(color: AppColors.borderSoft, width: 1),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: AppColors.primarySoft.withValues(alpha: 0.35),
          ),
          children: [
            _cell('المركبات', isHeader: true),
            // Grouped span header represented clearly above the 4 weighted columns
            _cell(
              'الدرجات الموزونة للمقاييس الفرعية:\nتعرف الكلمة وتمييز الأصوات',
              isHeader: true,
            ),
            _cell(
              'الدرجات الموزونة للمقاييس الفرعية:\nالوعي بالمقاطع',
              isHeader: true,
            ),
            _cell(
              'الدرجات الموزونة للمقاييس الفرعية:\nالوعي بالسجع والجناس',
              isHeader: true,
            ),
            _cell(
              'الدرجات الموزونة للمقاييس الفرعية:\nالوعي الفونيمي',
              isHeader: true,
            ),
            _cell('مجموع الدرجات الموزونة', isHeader: true),
            _cell('الرتب المئينية', isHeader: true),
            _cell('مؤشر مستوى الوعي/ الدرجة المركبة', isHeader: true),
            _cell('مستوى إجادة الوعي الصوتي', isHeader: true),
          ],
        ),
        TableRow(
          children: [
            _cell('درجة مؤشر الوعي الصوتي', isHeader: true),
            _cell(
              _formatNullableInt(
                w[PhonologicalSubscaleKey.wordRecognition.storageKey],
              ),
            ),
            _cell(
              _formatNullableInt(
                w[PhonologicalSubscaleKey.syllableAwareness.storageKey],
              ),
            ),
            _cell(
              _formatNullableInt(
                w[PhonologicalSubscaleKey.rhymeAlliteration.storageKey],
              ),
            ),
            _cell(
              _formatNullableInt(
                w[PhonologicalSubscaleKey.phonemicAwareness.storageKey],
              ),
            ),
            _cell(_formatNullableInt(composite.sumWeightedScores)),
            _cell(_formatNullableString(composite.percentileRank)),
            _cell(_formatNullableInt(composite.compositeAwarenessIndex)),
            _cell(_formatNullableString(composite.masteryLevel)),
          ],
        ),
      ],
    );
  }

  Widget _buildInterpretationGuideTable(AwarenessInterpretationBand? active) {
    return Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      border: TableBorder.all(color: AppColors.borderSoft, width: 1),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: AppColors.primarySoft.withValues(alpha: 0.35),
          ),
          children: [
            _cell('مؤشر مستوى الوعي الصوتي', isHeader: true),
            for (final band in kAwarenessInterpretationGuide)
              _cell(
                band.indexRangeLabel,
                isHeader: true,
                highlighted: active == band,
              ),
          ],
        ),
        TableRow(
          children: [
            _cell('مستوى إجادة الوعي الصوتي', isHeader: true),
            for (final band in kAwarenessInterpretationGuide)
              _cell(band.levelLabel, highlighted: active == band),
          ],
        ),
        TableRow(
          children: [
            _cell('التوصيف', isHeader: true),
            for (final band in kAwarenessInterpretationGuide)
              _cell(band.description, highlighted: active == band),
          ],
        ),
      ],
    );
  }

  Widget _cell(String text, {bool isHeader = false, bool highlighted = false}) {
    return Container(
      color: highlighted
          ? AppColors.secondarySoft.withValues(alpha: 0.6)
          : null,
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      constraints: BoxConstraints(maxWidth: 150.w),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: (isHeader ? AppTextStyles.labelSmall : AppTextStyles.bodySmall)
            .copyWith(
              fontWeight: isHeader || highlighted
                  ? FontWeight.w800
                  : FontWeight.w500,
              color: highlighted
                  ? AppColors.secondaryDark
                  : AppColors.textPrimary,
            ),
      ),
    );
  }
}
