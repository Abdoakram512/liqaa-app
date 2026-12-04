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

/// Available target Arabic phonemes supported by the Egyptian Arabic training deck.
const List<String> kSupportedTargetPhonemes = [
  'ر',
  'س',
  'ك',
  'ق',
  'ل',
  'ش',
  'ج',
  'ز',
  'ف',
  'ت',
  'د',
  'ب',
  'م',
  'ن',
  'ط',
  'ص',
  'ض',
  'خ',
  'ع',
  'ح',
];

class CaseFormResult {
  final String childName;
  final int ageYears;
  final DateTime? birthDate;
  final CaseGender? gender;
  final CaseClassification? caseType;
  final String? caseTypeDetail;
  final String? guardianPhone;
  final List<String> targetPhonemes;
  final String clinicalNotes;
  final CaseStatus status;

  // Optional initial evaluation intake record captured at registration
  final bool createInitialAssessment;
  final DateTime? assessmentDate;
  final ChronologicalAge? chronologicalAge;
  final bool ageManuallyEdited;
  final String? respondentName;
  final String? respondentAddress;
  final int? relationshipDays;
  final int? relationshipMonths;
  final String? examinerName;
  final String? examinerAddress;

  const CaseFormResult({
    required this.childName,
    required this.ageYears,
    this.birthDate,
    this.gender,
    this.caseType,
    this.caseTypeDetail,
    this.guardianPhone,
    required this.targetPhonemes,
    required this.clinicalNotes,
    required this.status,
    this.createInitialAssessment = false,
    this.assessmentDate,
    this.chronologicalAge,
    this.ageManuallyEdited = false,
    this.respondentName,
    this.respondentAddress,
    this.relationshipDays,
    this.relationshipMonths,
    this.examinerName,
    this.examinerAddress,
  });
}

Future<CaseFormResult?> showCaseFormSheet(
  BuildContext context, {
  SpecialistCase? existingCase,
  String? defaultExaminerName,
  Future<void> Function(CaseFormResult result)? onSubmit,
}) {
  return showModalBottomSheet<CaseFormResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => _CaseFormSheet(
      existingCase: existingCase,
      defaultExaminerName: defaultExaminerName,
      onSubmit: onSubmit,
    ),
  );
}

class _CaseFormSheet extends StatefulWidget {
  final SpecialistCase? existingCase;
  final String? defaultExaminerName;
  final Future<void> Function(CaseFormResult result)? onSubmit;

  const _CaseFormSheet({
    this.existingCase,
    this.defaultExaminerName,
    this.onSubmit,
  });

  @override
  State<_CaseFormSheet> createState() => _CaseFormSheetState();
}

class _CaseFormSheetState extends State<_CaseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _caseTypeDetailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _notesController;
  late final TextEditingController _respondentNameController;
  late final TextEditingController _respondentAddressController;
  late final TextEditingController _relDaysController;
  late final TextEditingController _relMonthsController;
  late final TextEditingController _examinerNameController;
  late final TextEditingController _examinerAddressController;
  late final TextEditingController _ageYearsController;
  late final TextEditingController _ageMonthsController;
  late final TextEditingController _ageDaysController;

  DateTime? _birthDate;
  late DateTime _assessmentDate;
  bool _ageManuallyEdited = false;
  CaseGender? _gender;
  CaseClassification? _caseType;
  late int _preservedAgeYears;
  late CaseStatus _status;
  late final Set<String> _selectedPhonemes;
  bool _createInitialAssessment = true;
  int _activeSection = 0;
  bool _isSaving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingCase;
    _nameController = TextEditingController(text: existing?.childName ?? '');
    _caseTypeDetailController = TextEditingController(
      text: existing?.caseTypeDetail ?? '',
    );
    _phoneController = TextEditingController(
      text: existing?.guardianPhone ?? '',
    );
    _notesController = TextEditingController(
      text: existing?.clinicalNotes ?? '',
    );
    _respondentNameController = TextEditingController();
    _respondentAddressController = TextEditingController();
    _relDaysController = TextEditingController();
    _relMonthsController = TextEditingController();
    _examinerNameController = TextEditingController(
      text: widget.defaultExaminerName ?? '',
    );
    _examinerAddressController = TextEditingController();
    _ageYearsController = TextEditingController();
    _ageMonthsController = TextEditingController();
    _ageDaysController = TextEditingController();

    _birthDate = existing?.birthDate;
    _assessmentDate = DateTime.now();
    if (_birthDate != null) {
      syncAgeControllersFromValue(
        ChronologicalAge.calculate(
          birthDate: _birthDate!,
          assessmentDate: _assessmentDate,
        ),
        yearsController: _ageYearsController,
        monthsController: _ageMonthsController,
        daysController: _ageDaysController,
      );
    }
    _gender = existing?.gender;
    _caseType = existing?.caseType;
    _preservedAgeYears = existing?.ageYears ?? 0;
    _status = existing?.status ?? CaseStatus.active;
    _selectedPhonemes = Set<String>.from(
      existing?.targetPhonemes ?? const ['ر', 'س'],
    );
    _createInitialAssessment = existing == null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _caseTypeDetailController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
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
    final refDate = widget.existingCase == null
        ? _assessmentDate
        : DateTime.now();
    return ChronologicalAge.calculate(
      birthDate: _birthDate!,
      assessmentDate: refDate,
    );
  }

  bool get _hasDateOrderError {
    if (widget.existingCase != null || !_createInitialAssessment) return false;
    if (_ageManuallyEdited) return false;
    return _birthDate != null && _computedAge == null;
  }

  String _formatDayMonthYear(DateTime? d) {
    if (d == null) return '— / — / —';
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day / $month / ${d.year}';
  }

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

  Future<void> _submit() async {
    if (_isSaving) return;
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.length < 2 || name.length > 120) {
      if (_activeSection != 0) {
        setState(() => _activeSection = 0);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _formKey.currentState?.validate();
        });
        return;
      }
      _formKey.currentState?.validate();
      return;
    }

    final trainingTabIndex = widget.existingCase == null ? 2 : 1;
    if (phone.length > 40) {
      if (_activeSection != trainingTabIndex) {
        setState(() => _activeSection = trainingTabIndex);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _formKey.currentState?.validate();
        });
        return;
      }
      _formKey.currentState?.validate();
      return;
    }

    if (_hasDateOrderError) {
      setState(() {
        _activeSection = 1;
        _saveError =
            'تاريخ التقييم لا يمكن أن يسبق تاريخ الميلاد. يرجى مراجعة التاريخين.';
      });
      return;
    }

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final editedAge = parseChronologicalAgeFields(
      yearsController: _ageYearsController,
      monthsController: _ageMonthsController,
      daysController: _ageDaysController,
    );
    final effectiveAge = _ageManuallyEdited
        ? editedAge
        : (editedAge ?? _computedAge);
    final derivedAgeYears = effectiveAge?.years ?? _preservedAgeYears;
    final relDays = _relDaysController.text.trim().isEmpty
        ? null
        : int.tryParse(_relDaysController.text.trim());
    final relMonths = _relMonthsController.text.trim().isEmpty
        ? null
        : int.tryParse(_relMonthsController.text.trim());

    final result = CaseFormResult(
      childName: name,
      ageYears: derivedAgeYears,
      birthDate: _birthDate,
      gender: _gender,
      caseType: _caseType,
      caseTypeDetail: _caseTypeDetailController.text.trim().isEmpty
          ? null
          : _caseTypeDetailController.text.trim(),
      guardianPhone: phone.isEmpty ? null : phone,
      targetPhonemes: _selectedPhonemes.toList(),
      clinicalNotes: _notesController.text.trim(),
      status: _status,
      createInitialAssessment:
          widget.existingCase == null && _createInitialAssessment,
      assessmentDate: _assessmentDate,
      chronologicalAge: effectiveAge,
      ageManuallyEdited: _ageManuallyEdited,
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
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError =
            'تعذّر حفظ بيانات الحالة. تحقّق من الاتصال والصلاحيات وحاول مجدداً.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isEdit = widget.existingCase != null;
    final trainingTabIndex = isEdit ? 1 : 2;
    final age = _computedAge;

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
                      isEdit ? 'تعديل ملف الحالة' : 'إضافة حالة جديدة',
                      style: AppTextStyles.headlineMedium,
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      isEdit
                          ? 'تُحدَّث بيانات الملف الأساسية فقط دون تعديل التقييمات السابقة المحفوظة.'
                          : 'سجّل بيانات استمارة الحالة. هذه المعلومات سرية ولأغراض البحث العلمي والتقييم التربوي.',
                      style: AppTextStyles.bodySmall,
                    ),
                    SizedBox(height: 14.h),

                    // Section selector pills
                    Wrap(
                      spacing: 8.w,
                      runSpacing: 8.h,
                      children: [
                        ChoiceChip(
                          label: const Text('1. بيانات الحالة'),
                          selected: _activeSection == 0,
                          selectedColor: AppColors.primarySoft,
                          onSelected: (_) => setState(() => _activeSection = 0),
                        ),
                        if (!isEdit)
                          ChoiceChip(
                            label: const Text('2. القائم بالاستجابة والأخصائي'),
                            selected: _activeSection == 1,
                            selectedColor: AppColors.primarySoft,
                            onSelected: (_) =>
                                setState(() => _activeSection = 1),
                          ),
                        ChoiceChip(
                          label: Text(
                            isEdit
                                ? '2. الأصوات والملاحظات'
                                : '3. التدريب والملاحظات',
                          ),
                          selected: _activeSection == trainingTabIndex,
                          selectedColor: AppColors.primarySoft,
                          onSelected: (_) =>
                              setState(() => _activeSection = trainingTabIndex),
                        ),
                      ],
                    ),
                    SizedBox(height: 14.h),

                    if (_saveError != null) ...[
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: ShapeDecoration(
                          color: AppColors.errorSoft,
                          shape: YasserShapes.squircle(
                            12,
                            side: BorderSide(
                              color: AppColors.error.withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.error,
                              size: 20,
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                _saveError!,
                                style: AppTextStyles.labelSmall.copyWith(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14.h),
                    ],

                    if (_activeSection == 0)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          YasserTextField(
                            controller: _nameController,
                            variant: YasserFieldVariant.specialistCase,
                            label: 'اسم الحالة *',
                            hint: 'مثال: عمر محمد علي',
                            prefixIcon: const Icon(Icons.child_care_rounded),
                            validator: (v) {
                              if (v == null || v.trim().length < 2) {
                                return 'يرجى إدخال اسم الحالة (حرفين على الأقل)';
                              }
                              if (v.trim().length > 120) {
                                return 'اسم الحالة طويل جداً';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: 14.h),
                          _IntakeDateTile(
                            label: 'تاريخ الميلاد (يوم / شهر / سنة)',
                            value: _formatDayMonthYear(_birthDate),
                            onTap: () => _pickDate(isBirth: true),
                            onClear: _birthDate != null
                                ? () => setState(() => _birthDate = null)
                                : null,
                          ),
                          if (_birthDate != null) ...[
                            SizedBox(height: 8.h),
                            Text(
                              _hasDateOrderError
                                  ? 'تاريخ التقييم المحدد يسبق تاريخ الميلاد'
                                  : 'العمر الزمني المحسوب: ${age!.formattedArabic}',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: _hasDateOrderError
                                    ? AppColors.error
                                    : AppColors.primaryDeep,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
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
                                  onSelected: (selected) => setState(
                                    () => _gender = selected ? g : null,
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: 14.h),
                          Text('نوع الحالة', style: AppTextStyles.labelLarge),
                          SizedBox(height: 6.h),
                          Wrap(
                            spacing: 8.w,
                            runSpacing: 8.h,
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
                            label: 'الحقل الإضافي بجانب «ذو إعاقة» (اختياري)',
                            hint: 'نص حر دون تصنيف إضافي (كما في الاستمارة)',
                          ),
                        ],
                      )
                    else if (!isEdit && _activeSection == 1)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'تسجيل بيانات التقييم الأولي مع الحفظ',
                            ),
                            subtitle: const Text(
                              'يحفظ سجل تقييم مستقل مع العمر الزمني والقائم بالاستجابة والأخصائي.',
                            ),
                            value: _createInitialAssessment,
                            onChanged: (v) =>
                                setState(() => _createInitialAssessment = v),
                          ),
                          if (_createInitialAssessment) ...[
                            SizedBox(height: 8.h),
                            _IntakeDateTile(
                              label: 'تاريخ التقييم (يوم / شهر / سنة) *',
                              value: _formatDayMonthYear(_assessmentDate),
                              onTap: () => _pickDate(isBirth: false),
                            ),
                            SizedBox(height: 8.h),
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
                            SizedBox(height: 12.h),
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
                              hint: 'اسم الأخصائي (قابل للتعديل)',
                            ),
                            SizedBox(height: 12.h),
                            YasserTextField(
                              controller: _examinerAddressController,
                              label: 'عنوان الأخصائي',
                              hint: 'عنوان أو مقر عمل الأخصائي',
                            ),
                          ],
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: EdgeInsets.all(10.w),
                            decoration: ShapeDecoration(
                              color: AppColors.surfaceVariant,
                              shape: YasserShapes.squircle(12),
                            ),
                            child: Text(
                              'حقول خاصة بتدريب تطبيق المقياس ولا تُعد جزءاً من بنود استمارة المقياس الأصلية.',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          YasserTextField(
                            controller: _phoneController,
                            variant: YasserFieldVariant.phone,
                            label: 'رقم تواصل ولي الأمر (اختياري)',
                            hint: '01012345678',
                            validator: (v) {
                              final trimmed = v?.trim() ?? '';
                              if (trimmed.isEmpty) return null;
                              if (trimmed.length > 40) {
                                return 'رقم التواصل طويل جداً';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: 14.h),
                          Text(
                            'حالة المتابعة',
                            style: AppTextStyles.labelLarge,
                          ),
                          SizedBox(height: 6.h),
                          Wrap(
                            spacing: 8.w,
                            children: [
                              for (final st in CaseStatus.values)
                                ChoiceChip(
                                  label: Text(st.arabicLabel),
                                  selected: _status == st,
                                  selectedColor: AppColors.primarySoft,
                                  onSelected: (_) =>
                                      setState(() => _status = st),
                                ),
                            ],
                          ),
                          SizedBox(height: 14.h),
                          Text(
                            'الأصوات المستهدفة للتدريب',
                            style: AppTextStyles.labelLarge,
                          ),
                          SizedBox(height: 6.h),
                          Wrap(
                            spacing: 7.w,
                            runSpacing: 7.h,
                            children: [
                              for (final ph in kSupportedTargetPhonemes)
                                FilterChip(
                                  label: Text(ph),
                                  selected: _selectedPhonemes.contains(ph),
                                  selectedColor: AppColors.secondarySoft,
                                  checkmarkColor: AppColors.secondaryDark,
                                  labelStyle: AppTextStyles.titleSmall.copyWith(
                                    color: _selectedPhonemes.contains(ph)
                                        ? AppColors.secondaryDark
                                        : AppColors.textPrimary,
                                    fontWeight: FontWeight.w900,
                                  ),
                                  onSelected: (val) {
                                    setState(() {
                                      if (val) {
                                        _selectedPhonemes.add(ph);
                                      } else {
                                        _selectedPhonemes.remove(ph);
                                      }
                                    });
                                  },
                                ),
                            ],
                          ),
                          SizedBox(height: 14.h),
                          YasserTextField(
                            controller: _notesController,
                            variant: YasserFieldVariant.multilineNotes,
                            label: 'ملاحظات ملف الحالة (اختياري)',
                            hint:
                                'ملاحظات حول مخارج الحروف المستهدفة أو خطة التدريب...',
                          ),
                        ],
                      ),
                    SizedBox(height: 18.h),

                    Row(
                      children: [
                        Expanded(
                          child: SecondaryButton(
                            label: _activeSection > 0 ? 'السابق' : 'إلغاء',
                            onPressed: _isSaving
                                ? null
                                : () {
                                    if (_activeSection > 0) {
                                      setState(() => _activeSection -= 1);
                                    } else {
                                      Navigator.of(context).pop();
                                    }
                                  },
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          flex: 2,
                          child: PrimaryButton(
                            label: _isSaving
                                ? 'جارٍ الحفظ...'
                                : isEdit
                                ? 'حفظ التعديلات'
                                : 'إنشاء ملف الحالة',
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.check_rounded),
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

class _IntakeDateTile extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _IntakeDateTile({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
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
              Icons.calendar_today_rounded,
              size: 18,
              color: AppColors.primaryDeep,
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTextStyles.labelSmall),
                  SizedBox(height: 2.h),
                  Text(
                    value,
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
