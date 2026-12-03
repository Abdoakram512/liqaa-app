import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/yasser_text_field.dart';
import '../../data/models/specialist_models.dart';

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
  final String? guardianPhone;
  final List<String> targetPhonemes;
  final String clinicalNotes;
  final CaseStatus status;

  const CaseFormResult({
    required this.childName,
    required this.ageYears,
    this.guardianPhone,
    required this.targetPhonemes,
    required this.clinicalNotes,
    required this.status,
  });
}

Future<CaseFormResult?> showCaseFormSheet(
  BuildContext context, {
  SpecialistCase? existingCase,
  Future<void> Function(CaseFormResult result)? onSubmit,
}) {
  return showModalBottomSheet<CaseFormResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) =>
        _CaseFormSheet(existingCase: existingCase, onSubmit: onSubmit),
  );
}

class _CaseFormSheet extends StatefulWidget {
  final SpecialistCase? existingCase;
  final Future<void> Function(CaseFormResult result)? onSubmit;

  const _CaseFormSheet({this.existingCase, this.onSubmit});

  @override
  State<_CaseFormSheet> createState() => _CaseFormSheetState();
}

class _CaseFormSheetState extends State<_CaseFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _notesController;

  late int _ageYears;
  late CaseStatus _status;
  late final Set<String> _selectedPhonemes;
  int _activeSection = 0;
  bool _isSaving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingCase;
    _nameController = TextEditingController(text: existing?.childName ?? '');
    _phoneController = TextEditingController(
      text: existing?.guardianPhone ?? '',
    );
    _notesController = TextEditingController(
      text: existing?.clinicalNotes ?? '',
    );
    _ageYears = existing?.ageYears ?? 6;
    _status = existing?.status ?? CaseStatus.active;
    _selectedPhonemes = Set<String>.from(
      existing?.targetPhonemes ?? const ['ر', 'س'],
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.length < 2 || name.length > 120 || phone.length > 40) {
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

    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final result = CaseFormResult(
      childName: name,
      ageYears: _ageYears,
      guardianPhone: phone.isEmpty ? null : phone,
      targetPhonemes: _selectedPhonemes.toList(),
      clinicalNotes: _notesController.text.trim(),
      status: _status,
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

    return Padding(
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
                    isEdit ? 'تعديل ملف الحالة' : 'إضافة حالة طفل جديدة',
                    style: AppTextStyles.headlineMedium,
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    'سجّل بيانات الطفل والأصوات المستهدفة لحفظ الملف ومتابعة الجلسات والمحاولات.',
                    style: AppTextStyles.bodySmall,
                  ),
                  SizedBox(height: 14.h),

                  // Multi-section switcher (preserves state cleanly via IndexedStack)
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(child: Text('1. بيانات الطفل')),
                          selected: _activeSection == 0,
                          selectedColor: AppColors.primarySoft,
                          onSelected: (_) => setState(() => _activeSection = 0),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: ChoiceChip(
                          label: const Center(
                            child: Text('2. الأصوات والملاحظات'),
                          ),
                          selected: _activeSection == 1,
                          selectedColor: AppColors.primarySoft,
                          onSelected: (_) => setState(() => _activeSection = 1),
                        ),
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
                          label: 'اسم الطفل *',
                          hint: 'مثال: عمر محمد علي',
                          prefixIcon: const Icon(Icons.child_care_rounded),
                          validator: (v) {
                            if (v == null || v.trim().length < 2) {
                              return 'يرجى إدخال اسم الطفل (حرفين على الأقل)';
                            }
                            if (v.trim().length > 120) {
                              return 'اسم الطفل طويل جداً';
                            }
                            return null;
                          },
                        ),
                        SizedBox(height: 14.h),
                        Text(
                          'العمر (بالسنوات)',
                          style: AppTextStyles.labelLarge,
                        ),
                        SizedBox(height: 6.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: [
                            for (int age = 3; age <= 12; age++)
                              ChoiceChip(
                                label: Text('$age سنوات'),
                                selected: _ageYears == age,
                                selectedColor: AppColors.primarySoft,
                                labelStyle: AppTextStyles.labelMedium.copyWith(
                                  color: _ageYears == age
                                      ? AppColors.primaryDeep
                                      : AppColors.textSecondary,
                                  fontWeight: FontWeight.w800,
                                ),
                                onSelected: (_) =>
                                    setState(() => _ageYears = age),
                              ),
                          ],
                        ),
                        SizedBox(height: 14.h),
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
                        Text('حالة المتابعة', style: AppTextStyles.labelLarge),
                        SizedBox(height: 6.h),
                        Wrap(
                          spacing: 8.w,
                          children: [
                            for (final st in CaseStatus.values)
                              ChoiceChip(
                                label: Text(st.arabicLabel),
                                selected: _status == st,
                                selectedColor: AppColors.primarySoft,
                                onSelected: (_) => setState(() => _status = st),
                              ),
                          ],
                        ),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                          label: isEdit
                              ? 'ملاحظات ملف الحالة (اختياري)'
                              : 'ملاحظات أولية للأخصائي (اختياري)',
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
                          label: _activeSection == 1 ? 'السابق' : 'إلغاء',
                          onPressed: _isSaving
                              ? null
                              : () {
                                  if (_activeSection == 1) {
                                    setState(() => _activeSection = 0);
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
    );
  }
}
