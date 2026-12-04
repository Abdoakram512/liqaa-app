import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/yasser_text_field.dart';
import '../../data/models/specialist_models.dart';
import 'chronological_age_fields.dart';

class AssessmentFormResult {
  final String caseName;
  final DateTime assessmentDate;
  final DateTime? birthDate;
  final ChronologicalAge? chronologicalAge;
  final bool ageManuallyEdited;
  final CaseGender? gender;
  final CaseClassification? caseType;
  final String? caseTypeDetail;
  final String? respondentName;
  final String? respondentAddress;
  final int? relationshipDays;
  final int? relationshipMonths;
  final String? examinerName;
  final String? examinerAddress;

  const AssessmentFormResult({
    required this.caseName,
    required this.assessmentDate,
    this.birthDate,
    this.chronologicalAge,
    this.ageManuallyEdited = false,
    this.gender,
    this.caseType,
    this.caseTypeDetail,
    this.respondentName,
    this.respondentAddress,
    this.relationshipDays,
    this.relationshipMonths,
    this.examinerName,
    this.examinerAddress,
  });
}

Future<AssessmentFormResult?> showAssessmentFormSheet(
  BuildContext context, {
  required SpecialistCase parentCase,
  AssessmentRecord? existingAssessment,
  String? defaultExaminerName,
  Future<void> Function(AssessmentFormResult result)? onSubmit,
}) {
  return showModalBottomSheet<AssessmentFormResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => _AssessmentFormSheet(
      parentCase: parentCase,
      existingAssessment: existingAssessment,
      defaultExaminerName: defaultExaminerName,
      onSubmit: onSubmit,
    ),
  );
}

class _AssessmentFormSheet extends StatefulWidget {
  final SpecialistCase parentCase;
  final AssessmentRecord? existingAssessment;
  final String? defaultExaminerName;
  final Future<void> Function(AssessmentFormResult result)? onSubmit;

  const _AssessmentFormSheet({
    required this.parentCase,
    this.existingAssessment,
    this.defaultExaminerName,
    this.onSubmit,
  });

  @override
  State<_AssessmentFormSheet> createState() => _AssessmentFormSheetState();
}

class _AssessmentFormSheetState extends State<_AssessmentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _caseNameController;
  late final TextEditingController _caseTypeDetailController;
  late final TextEditingController _respondentNameController;
  late final TextEditingController _respondentAddressController;
  late final TextEditingController _relDaysController;
  late final TextEditingController _relMonthsController;
  late final TextEditingController _examinerNameController;
  late final TextEditingController _examinerAddressController;
  late final TextEditingController _ageYearsController;
  late final TextEditingController _ageMonthsController;
  late final TextEditingController _ageDaysController;

  late DateTime _assessmentDate;
  DateTime? _birthDate;
  bool _ageManuallyEdited = false;
  CaseGender? _gender;
  CaseClassification? _caseType;
  bool _isSaving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingAssessment;
    final parent = widget.parentCase;
    _caseNameController = TextEditingController(
      text: existing?.caseName ?? parent.childName,
    );
    _assessmentDate = existing?.assessmentDate ?? DateTime.now();
    _birthDate = existing?.birthDate ?? parent.birthDate;
    _gender = existing?.gender ?? parent.gender;
    _caseType = existing?.caseType ?? parent.caseType;
    _caseTypeDetailController = TextEditingController(
      text: existing?.caseTypeDetail ?? parent.caseTypeDetail ?? '',
    );
    _respondentNameController = TextEditingController(
      text: existing?.respondentName ?? '',
    );
    _respondentAddressController = TextEditingController(
      text: existing?.respondentAddress ?? '',
    );
    _relDaysController = TextEditingController(
      text: existing?.relationshipDays?.toString() ?? '',
    );
    _relMonthsController = TextEditingController(
      text: existing?.relationshipMonths?.toString() ?? '',
    );
    _examinerNameController = TextEditingController(
      text: existing?.examinerName ?? widget.defaultExaminerName ?? '',
    );
    _examinerAddressController = TextEditingController(
      text: existing?.examinerAddress ?? '',
    );
    _ageYearsController = TextEditingController();
    _ageMonthsController = TextEditingController();
    _ageDaysController = TextEditingController();
    _ageManuallyEdited = existing?.ageManuallyEdited ?? false;
    final initialAge =
        existing?.chronologicalAge ??
        (_birthDate != null
            ? ChronologicalAge.calculate(
                birthDate: _birthDate!,
                assessmentDate: _assessmentDate,
              )
            : null);
    syncAgeControllersFromValue(
      initialAge,
      yearsController: _ageYearsController,
      monthsController: _ageMonthsController,
      daysController: _ageDaysController,
    );
  }

  @override
  void dispose() {
    _caseNameController.dispose();
    _caseTypeDetailController.dispose();
    _respondentNameController.dispose();
    _respondentAddressController.dispose();
    _relDaysController.dispose();
    _relMonthsController.dispose();
    _examinerNameController.dispose();
    _examinerAddressController.dispose();
    _ageYearsController.dispose();
    _ageMonthsController.dispose();
    _ageDaysController.dispose();
    super.dispose();
  }

  ChronologicalAge? get _computedAge {
    if (_birthDate == null) return null;
    return ChronologicalAge.calculate(
      birthDate: _birthDate!,
      assessmentDate: _assessmentDate,
    );
  }

  bool get _hasDateOrderError => _birthDate != null && _computedAge == null;

  Future<void> _pickDate({required bool isBirth}) async {
    final initial = isBirth
        ? (_birthDate ?? DateTime(2020, 1, 1))
        : _assessmentDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900, 1, 1),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isBirth) {
        _birthDate = picked;
      } else {
        _assessmentDate = picked;
      }
      if (!_ageManuallyEdited) {
        syncAgeControllersFromValue(
          _computedAge,
          yearsController: _ageYearsController,
          monthsController: _ageMonthsController,
          daysController: _ageDaysController,
        );
      }
      _saveError = null;
    });
  }

  void _recalculateAgeFromDates() {
    setState(() {
      _ageManuallyEdited = false;
      syncAgeControllersFromValue(
        _computedAge,
        yearsController: _ageYearsController,
        monthsController: _ageMonthsController,
        daysController: _ageDaysController,
      );
      _saveError = null;
    });
  }

  String _formatDayMonthYear(DateTime? d) {
    if (d == null) return '— / — / —';
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day / $month / ${d.year}';
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_hasDateOrderError && !_ageManuallyEdited) {
      setState(() {
        _saveError =
            'تاريخ التقييم لا يمكن أن يسبق تاريخ الميلاد. يرجى مراجعة التاريخين.';
      });
      return;
    }

    final relDays = _relDaysController.text.trim().isEmpty
        ? null
        : int.tryParse(_relDaysController.text.trim());
    final relMonths = _relMonthsController.text.trim().isEmpty
        ? null
        : int.tryParse(_relMonthsController.text.trim());
    final editedAge = parseChronologicalAgeFields(
      yearsController: _ageYearsController,
      monthsController: _ageMonthsController,
      daysController: _ageDaysController,
    );

    final result = AssessmentFormResult(
      caseName: _caseNameController.text.trim(),
      assessmentDate: _assessmentDate,
      birthDate: _birthDate,
      chronologicalAge: _ageManuallyEdited
          ? editedAge
          : (editedAge ?? _computedAge),
      ageManuallyEdited: _ageManuallyEdited,
      gender: _gender,
      caseType: _caseType,
      caseTypeDetail: _caseTypeDetailController.text.trim().isEmpty
          ? null
          : _caseTypeDetailController.text.trim(),
      respondentName: _respondentNameController.text.trim().isEmpty
          ? null
          : _respondentNameController.text.trim(),
      respondentAddress: _respondentAddressController.text.trim().isEmpty
          ? null
          : _respondentAddressController.text.trim(),
      relationshipDays: relDays,
      relationshipMonths: relMonths,
      examinerName: _examinerNameController.text.trim().isEmpty
          ? null
          : _examinerNameController.text.trim(),
      examinerAddress: _examinerAddressController.text.trim().isEmpty
          ? null
          : _examinerAddressController.text.trim(),
    );

    if (widget.onSubmit == null) {
      Navigator.of(context).pop(result);
      return;
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      await widget.onSubmit!(result);
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError = 'تعذّر حفظ استمارة التقييم. يرجى المحاولة مجدداً.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEdit = widget.existingAssessment != null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: AppColors.background,
            shape: YasserShapes.squircle(
              AppSpacing.radiusXL,
              side: const BorderSide(color: AppColors.borderSoft, width: 1.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, 24.h),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.borderStrong,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      isEdit
                          ? 'تعديل بيانات التقييم'
                          : 'تسجيل تقييم جديد للمقياس',
                      style: AppTextStyles.headlineMedium,
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'يُحفظ كل تقييم بسجله المستقل دون تعديل التقييمات السابقة. المعلومات سرية ولأغراض البحث العلمي والتقييم التربوي.',
                      style: AppTextStyles.bodySmall,
                    ),
                    SizedBox(height: 14.h),

                    if (_saveError != null) ...[
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: ShapeDecoration(
                          color: AppColors.errorSoft,
                          shape: YasserShapes.squircle(12),
                        ),
                        child: Text(
                          _saveError!,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(height: 12.h),
                    ],

                    YasserTextField(
                      controller: _caseNameController,
                      variant: YasserFieldVariant.specialistCase,
                      label: 'اسم الحالة *',
                      hint: 'الاسم الكامل وقت التقييم',
                      validator: (v) {
                        if (v == null || v.trim().length < 2) {
                          return 'يرجى إدخال اسم الحالة';
                        }
                        if (v.trim().length > 120) {
                          return 'اسم الحالة طويل جداً';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 12.h),

                    _DateSelectorTile(
                      label: 'تاريخ التقييم (يوم / شهر / سنة) *',
                      formattedValue: _formatDayMonthYear(_assessmentDate),
                      onTap: () => _pickDate(isBirth: false),
                    ),
                    SizedBox(height: 10.h),
                    _DateSelectorTile(
                      label: 'تاريخ الميلاد (يوم / شهر / سنة)',
                      formattedValue: _formatDayMonthYear(_birthDate),
                      onTap: () => _pickDate(isBirth: true),
                      onClear: _birthDate != null
                          ? () => setState(() {
                              _birthDate = null;
                              if (!_ageManuallyEdited) {
                                syncAgeControllersFromValue(
                                  null,
                                  yearsController: _ageYearsController,
                                  monthsController: _ageMonthsController,
                                  daysController: _ageDaysController,
                                );
                              }
                            })
                          : null,
                    ),
                    SizedBox(height: 10.h),

                    ChronologicalAgeFields(
                      yearsController: _ageYearsController,
                      monthsController: _ageMonthsController,
                      daysController: _ageDaysController,
                      ageManuallyEdited: _ageManuallyEdited,
                      birthDate: _birthDate,
                      computedAge: _computedAge,
                      hasDateOrderError: _hasDateOrderError,
                      onManualEdit: () =>
                          setState(() => _ageManuallyEdited = true),
                      onRecalculate: _recalculateAgeFromDates,
                    ),
                    SizedBox(height: 14.h),

                    Text('النوع', style: AppTextStyles.labelLarge),
                    SizedBox(height: 6.h),
                    Wrap(
                      spacing: 8.w,
                      children: [
                        for (final g in CaseGender.values)
                          ChoiceChip(
                            label: Text(g.arabicLabel),
                            selected: _gender == g,
                            selectedColor: AppColors.primarySoft,
                            onSelected: (selected) =>
                                setState(() => _gender = selected ? g : null),
                          ),
                      ],
                    ),
                    SizedBox(height: 14.h),

                    Text('نوع الحالة', style: AppTextStyles.labelLarge),
                    SizedBox(height: 6.h),
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final ct in CaseClassification.values)
                          ChoiceChip(
                            label: Text(ct.arabicLabel),
                            selected: _caseType == ct,
                            selectedColor: AppColors.primarySoft,
                            onSelected: (selected) => setState(
                              () => _caseType = selected ? ct : null,
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    YasserTextField(
                      controller: _caseTypeDetailController,
                      label: 'تفصيل بجانب «ذو إعاقة» (اختياري)',
                      hint:
                          'الحقل الإضافي الموجود بجانب خيار «ذو إعاقة» في الاستمارة',
                    ),
                    SizedBox(height: 14.h),

                    YasserTextField(
                      controller: _respondentNameController,
                      label: 'اسم القائم بالاستجابة',
                      hint: 'الاسم الكامل للقائم بالاستجابة',
                    ),
                    SizedBox(height: 12.h),
                    YasserTextField(
                      controller: _respondentAddressController,
                      label: 'عنوانه',
                      hint: 'عنوان القائم بالاستجابة',
                    ),
                    SizedBox(height: 12.h),

                    Text(
                      'على علاقة بالحالة منذ (يوم / شهر)',
                      style: AppTextStyles.labelLarge,
                    ),
                    SizedBox(height: 6.h),
                    Row(
                      children: [
                        Expanded(
                          child: YasserTextField(
                            controller: _relDaysController,
                            label: 'يوم',
                            hint: '0',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: YasserTextField(
                            controller: _relMonthsController,
                            label: 'شهر',
                            hint: '0',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),

                    YasserTextField(
                      controller: _examinerNameController,
                      label: 'اسم الأخصائي',
                      hint: 'اسم الأخصائي القائم بالتقييم',
                    ),
                    SizedBox(height: 12.h),
                    YasserTextField(
                      controller: _examinerAddressController,
                      label: 'عنوان الأخصائي',
                      hint: 'عنوان أو مقر عمل الأخصائي',
                    ),
                    SizedBox(height: 18.h),

                    Row(
                      children: [
                        Expanded(
                          child: SecondaryButton(
                            label: 'إلغاء',
                            onPressed: _isSaving
                                ? null
                                : () => Navigator.of(context).pop(),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          flex: 2,
                          child: PrimaryButton(
                            label: _isSaving
                                ? 'جارٍ الحفظ...'
                                : isEdit
                                ? 'حفظ تعديل التقييم'
                                : 'حفظ التقييم',
                            icon: const Icon(Icons.check_rounded),
                            onPressed: _isSaving ? null : _submit,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DateSelectorTile extends StatelessWidget {
  final String label;
  final String formattedValue;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DateSelectorTile({
    required this.label,
    required this.formattedValue,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: ShapeDecoration(
          color: AppColors.surface,
          shape: YasserShapes.squircle(
            14,
            side: const BorderSide(color: AppColors.borderSoft, width: 1.3),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_month_rounded,
              color: AppColors.primaryDeep,
              size: 20,
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTextStyles.labelSmall),
                  SizedBox(height: 2.h),
                  Text(
                    formattedValue,
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: 'مسح التاريخ',
                onPressed: onClear,
              ),
          ],
        ),
      ),
    );
  }
}
