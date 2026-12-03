import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/yasser_text_field.dart';
import '../../data/models/specialist_models.dart';

/// Parses 3 integer text fields (`سنة / شهر / يوم`) into [ChronologicalAge],
/// returning `null` if all 3 are empty.
ChronologicalAge? parseChronologicalAgeFields({
  required TextEditingController yearsController,
  required TextEditingController monthsController,
  required TextEditingController daysController,
}) {
  final yText = yearsController.text.trim();
  final mText = monthsController.text.trim();
  final dText = daysController.text.trim();
  if (yText.isEmpty && mText.isEmpty && dText.isEmpty) return null;
  final y = int.tryParse(yText.isEmpty ? '0' : yText);
  final m = int.tryParse(mText.isEmpty ? '0' : mText);
  final d = int.tryParse(dText.isEmpty ? '0' : dText);
  if (y == null || m == null || d == null) return null;
  return ChronologicalAge(years: y, months: m, days: d);
}

void syncAgeControllersFromValue(
  ChronologicalAge? age, {
  required TextEditingController yearsController,
  required TextEditingController monthsController,
  required TextEditingController daysController,
}) {
  yearsController.text = age?.years.toString() ?? '';
  monthsController.text = age?.months.toString() ?? '';
  daysController.text = age?.days.toString() ?? '';
}

/// Shared 3-field editable chronological age editor (`يوم / شهر / سنة`) preserving
/// manual examiner edits across date changes with explicit recalculation option.
class ChronologicalAgeFields extends StatelessWidget {
  final TextEditingController yearsController;
  final TextEditingController monthsController;
  final TextEditingController daysController;
  final bool ageManuallyEdited;
  final DateTime? birthDate;
  final ChronologicalAge? computedAge;
  final bool hasDateOrderError;
  final VoidCallback onManualEdit;
  final VoidCallback onRecalculate;

  const ChronologicalAgeFields({
    super.key,
    required this.yearsController,
    required this.monthsController,
    required this.daysController,
    required this.ageManuallyEdited,
    required this.birthDate,
    required this.computedAge,
    required this.hasDateOrderError,
    required this.onManualEdit,
    required this.onRecalculate,
  });

  bool get _hasAnyInput =>
      yearsController.text.trim().isNotEmpty ||
      monthsController.text.trim().isNotEmpty ||
      daysController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: ShapeDecoration(
        color: hasDateOrderError && !ageManuallyEdited
            ? AppColors.errorSoft
            : AppColors.surfaceVariant,
        shape: YasserShapes.squircle(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                'العمر الزمني (يوم / شهر / سنة):',
                style: AppTextStyles.labelLarge.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (ageManuallyEdited)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'معدّل يدويًا',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.secondaryDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8.h),
          Row(
            children: [
              Expanded(
                child: YasserTextField(
                  controller: daysController,
                  label: 'يوم',
                  hint: '0',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => onManualEdit(),
                  validator: (v) {
                    if (!_hasAnyInput) return null;
                    final n = int.tryParse(
                      (v ?? '').trim().isEmpty ? '0' : v!.trim(),
                    );
                    if (n == null || n < 0 || n > 31) return '0..31';
                    return null;
                  },
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: YasserTextField(
                  controller: monthsController,
                  label: 'شهر',
                  hint: '0',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => onManualEdit(),
                  validator: (v) {
                    if (!_hasAnyInput) return null;
                    final n = int.tryParse(
                      (v ?? '').trim().isEmpty ? '0' : v!.trim(),
                    );
                    if (n == null || n < 0 || n > 11) return '0..11';
                    return null;
                  },
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: YasserTextField(
                  controller: yearsController,
                  label: 'سنة',
                  hint: '0',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => onManualEdit(),
                  validator: (v) {
                    if (!_hasAnyInput) return null;
                    final n = int.tryParse(
                      (v ?? '').trim().isEmpty ? '0' : v!.trim(),
                    );
                    if (n == null || n < 0 || n > 150) return '0..150';
                    return null;
                  },
                ),
              ),
            ],
          ),
          if (birthDate != null && hasDateOrderError && !ageManuallyEdited) ...[
            SizedBox(height: 6.h),
            Text(
              'غير صالح — تاريخ التقييم يسبق تاريخ الميلاد',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w800,
              ),
            ),
          ] else if (birthDate != null && computedAge != null) ...[
            SizedBox(height: 6.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'المحسوب من التواريخ: ${computedAge!.formattedArabic}',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.primaryDeep,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onRecalculate,
                  icon: const Icon(Icons.calculate_outlined, size: 16),
                  label: const Text('إعادة حساب من التواريخ'),
                ),
              ],
            ),
          ] else
            Padding(
              padding: EdgeInsets.only(top: 6.h),
              child: Text(
                'يمكنك إدخال العمر الزمني يدويًا أو اختيار تاريخ الميلاد للحساب التلقائي.',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
