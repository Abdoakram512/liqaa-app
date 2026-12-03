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
/// Designed intentionally for mobile & tablet RTL screens with zero clipped
/// columns, zero ellipses, readable typography, and adaptive row heights.
/// Any unassessed or unavailable score renders (`—`), never mocked or defaulted to `0`.
class AssessmentResultTablesWidget extends StatefulWidget {
  final AssessmentRecord assessment;

  const AssessmentResultTablesWidget({super.key, required this.assessment});

  @override
  State<AssessmentResultTablesWidget> createState() =>
      _AssessmentResultTablesWidgetState();
}

class _AssessmentResultTablesWidgetState
    extends State<AssessmentResultTablesWidget> {
  bool _wideHorizontalView = false;

  String _formatNullableInt(int? value) => value == null ? '—' : '$value';

  String _formatNullableString(String? value) =>
      value == null || value.trim().isEmpty ? '—' : value.trim();

  @override
  Widget build(BuildContext context) {
    final subscales = widget.assessment.normalizedSubscaleResults;
    final composite = widget.assessment.compositeResult;
    final matchedBand = interpretCompositeAwarenessIndex(
      composite.compositeAwarenessIndex,
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWideScreen = constraints.maxWidth >= 600;
          final showWideTable = isWideScreen || _wideHorizontalView;

          return Column(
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'القسم الأول: أداء الطفل على المقاييس الفرعية',
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w900,
                            color: AppColors.primaryDeep,
                          ),
                        ),
                        if (!isWideScreen)
                          ChoiceChip(
                            label: Text(
                              _wideHorizontalView
                                  ? 'عرض بطاقات كاملة'
                                  : 'عرض جدولي أفقي',
                            ),
                            selected: _wideHorizontalView,
                            onSelected: (v) =>
                                setState(() => _wideHorizontalView = v),
                          ),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    if (showWideTable)
                      _WideScrollableTable(
                        child: _buildWideSubscalesTable(subscales),
                      )
                    else
                      _buildResponsiveSubscalesGrid(subscales),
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
                    if (showWideTable)
                      _WideScrollableTable(
                        child: _buildCompositeTable(composite),
                      )
                    else
                      _buildResponsiveCompositeCards(composite),
                  ],
                ),
              ),

              SizedBox(height: 14.h),

              // Section 3: الدليل الإرشادي لتفسير الدرجات (fits 100% width!)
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
                    _buildInterpretationGuideTable(matchedBand),
                  ],
                ),
              ),

              SizedBox(height: 14.h),

              // Section 4: إرشادات لتطبيق المقياس وتصحيحه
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
          );
        },
      ),
    );
  }

  Widget _buildResponsiveSubscalesGrid(List<SubscaleResultEntry> subscales) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < subscales.length; i++) ...[
          Builder(
            builder: (_) {
              final entry = subscales[i];
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSoft),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${entry.subscale.number}',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.primaryDeep,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            entry.subscale.arabicTitle,
                            style: AppTextStyles.labelLarge.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Table(
                      border: TableBorder.all(
                        color: AppColors.borderSoft,
                        width: 0.8,
                      ),
                      columnWidths: const {
                        0: FlexColumnWidth(),
                        1: FlexColumnWidth(),
                        2: FlexColumnWidth(),
                        3: FlexColumnWidth(),
                      },
                      children: [
                        TableRow(
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft.withValues(
                              alpha: 0.35,
                            ),
                          ),
                          children: [
                            _compactCell('الدرجة الخام', isHeader: true),
                            _compactCell('الرتب المئينية', isHeader: true),
                            _compactCell('الدرجات التائية', isHeader: true),
                            _compactCell('الدرجات الموزونة', isHeader: true),
                          ],
                        ),
                        TableRow(
                          children: [
                            _compactCell(_formatNullableInt(entry.rawScore)),
                            _compactCell(
                              _formatNullableString(entry.percentileRank),
                            ),
                            _compactCell(_formatNullableInt(entry.tScore)),
                            _compactCell(
                              _formatNullableInt(entry.weightedScore),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          if (i < subscales.length - 1) SizedBox(height: 8.h),
        ],
      ],
    );
  }

  Widget _buildWideSubscalesTable(List<SubscaleResultEntry> subscales) {
    return Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      border: TableBorder.all(color: AppColors.borderSoft, width: 1),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: AppColors.primarySoft.withValues(alpha: 0.45),
          ),
          children: [
            _cell('م', isHeader: true),
            _cell('المستوى', isHeader: true),
            _cell('الدرجة الخام', isHeader: true),
            _cell('الرتب المئينية', isHeader: true),
            _cell('الدرجات التائية', isHeader: true),
            _cell('الدرجات الموزونة', isHeader: true),
          ],
        ),
        for (final entry in subscales)
          TableRow(
            children: [
              _cell('${entry.subscale.number}'),
              _cell(entry.subscale.arabicTitle),
              _cell(_formatNullableInt(entry.rawScore)),
              _cell(_formatNullableString(entry.percentileRank)),
              _cell(_formatNullableInt(entry.tScore)),
              _cell(_formatNullableInt(entry.weightedScore)),
            ],
          ),
      ],
    );
  }

  Widget _buildResponsiveCompositeCards(CompositePerformanceResult composite) {
    final w = composite.subscaleWeightedScores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الدرجات الموزونة للمقاييس الفرعية',
          style: AppTextStyles.labelMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.secondaryDeep,
          ),
        ),
        const SizedBox(height: 6),
        Table(
          border: TableBorder.all(color: AppColors.borderSoft, width: 0.9),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(),
            1: FlexColumnWidth(),
            2: FlexColumnWidth(),
            3: FlexColumnWidth(),
          },
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: AppColors.primarySoft.withValues(alpha: 0.35),
              ),
              children: [
                _compactCell(
                  'موزون: تعرف الكلمة وتمييز الأصوات',
                  isHeader: true,
                ),
                _compactCell('موزون: الوعي بالمقاطع', isHeader: true),
                _compactCell('موزون: الوعي بالسجع والجناس', isHeader: true),
                _compactCell('موزون: الوعي الفونيمي', isHeader: true),
              ],
            ),
            TableRow(
              children: [
                _compactCell(
                  _formatNullableInt(
                    w[PhonologicalSubscaleKey.wordRecognition.storageKey],
                  ),
                ),
                _compactCell(
                  _formatNullableInt(
                    w[PhonologicalSubscaleKey.syllableAwareness.storageKey],
                  ),
                ),
                _compactCell(
                  _formatNullableInt(
                    w[PhonologicalSubscaleKey.rhymeAlliteration.storageKey],
                  ),
                ),
                _compactCell(
                  _formatNullableInt(
                    w[PhonologicalSubscaleKey.phonemicAwareness.storageKey],
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'درجة مؤشر الوعي الصوتي',
          style: AppTextStyles.labelMedium.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.secondaryDeep,
          ),
        ),
        const SizedBox(height: 6),
        Table(
          border: TableBorder.all(color: AppColors.borderSoft, width: 0.9),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(),
            1: FlexColumnWidth(),
            2: FlexColumnWidth(),
            3: FlexColumnWidth(),
          },
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: AppColors.primarySoft.withValues(alpha: 0.35),
              ),
              children: [
                _compactCell('مجموع الدرجات الموزونة', isHeader: true),
                _compactCell('الرتب المئينية', isHeader: true),
                _compactCell(
                  'مؤشر مستوى الوعي/ الدرجة المركبة',
                  isHeader: true,
                ),
                _compactCell('مستوى إجادة الوعي الصوتي', isHeader: true),
              ],
            ),
            TableRow(
              children: [
                _compactCell(_formatNullableInt(composite.sumWeightedScores)),
                _compactCell(_formatNullableString(composite.percentileRank)),
                _compactCell(
                  _formatNullableInt(composite.compositeAwarenessIndex),
                ),
                _compactCell(_formatNullableString(composite.masteryLevel)),
              ],
            ),
          ],
        ),
      ],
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
            _cell('موزون: تعرف الكلمة وتمييز الأصوات', isHeader: true),
            _cell('موزون: الوعي بالمقاطع', isHeader: true),
            _cell('موزون: الوعي بالسجع والجناس', isHeader: true),
            _cell('موزون: الوعي الفونيمي', isHeader: true),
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
      columnWidths: const {
        0: FlexColumnWidth(1.15),
        1: FlexColumnWidth(1.0),
        2: FlexColumnWidth(1.0),
        3: FlexColumnWidth(1.0),
      },
      border: TableBorder.all(color: AppColors.borderSoft, width: 1),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: AppColors.primarySoft.withValues(alpha: 0.35),
          ),
          children: [
            _compactCell('مؤشر مستوى الوعي الصوتي', isHeader: true),
            for (final band in kAwarenessInterpretationGuide)
              _compactCell(
                band.indexRangeLabel,
                isHeader: true,
                highlighted: active == band,
              ),
          ],
        ),
        TableRow(
          children: [
            _compactCell('مستوى إجادة الوعي الصوتي', isHeader: true),
            for (final band in kAwarenessInterpretationGuide)
              _compactCell(band.levelLabel, highlighted: active == band),
          ],
        ),
        TableRow(
          children: [
            _compactCell('التوصيف', isHeader: true),
            for (final band in kAwarenessInterpretationGuide)
              _compactCell(band.description, highlighted: active == band),
          ],
        ),
      ],
    );
  }

  Widget _compactCell(
    String text, {
    bool isHeader = false,
    bool highlighted = false,
  }) {
    return Container(
      color: highlighted
          ? AppColors.secondarySoft.withValues(alpha: 0.6)
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style:
            (isHeader
                    ? AppTextStyles.labelSmall.copyWith(fontSize: 10.5)
                    : AppTextStyles.bodySmall.copyWith(fontSize: 11.5))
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

class _WideScrollableTable extends StatefulWidget {
  final Widget child;

  const _WideScrollableTable({required this.child});

  @override
  State<_WideScrollableTable> createState() => _WideScrollableTableState();
}

class _WideScrollableTableState extends State<_WideScrollableTable> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Scrollbar(
          controller: _controller,
          thumbVisibility: true,
          child: SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 10),
            child: widget.child,
          ),
        ),
        Text(
          'اسحب الجدول أفقيًا لاستعراض جميع الأعمدة بالكامل',
          style: AppTextStyles.labelSmall.copyWith(
            fontSize: 10.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
