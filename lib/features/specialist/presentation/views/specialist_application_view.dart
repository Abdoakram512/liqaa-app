import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/dependency_injection/service_locator.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/routing/auth_route_guard.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/phonological_background.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/yasser_surface_card.dart';
import '../../../../core/widgets/yasser_text_field.dart';
import '../../../authentication/data/models/specialist_application.dart';
import '../../../authentication/data/models/user_model.dart';
import '../../../authentication/data/repos/auth_repo.dart';
import '../../../authentication/data/repos/firebase_auth_repo.dart';
import '../../../authentication/presentation/cubits/auth_cubit.dart';
import '../../../authentication/presentation/cubits/auth_state.dart';
import '../../data/repos/specialist_admin_repository.dart';

/// Portal for self-registered specialists awaiting platform approval or completing
/// required professional profile details before specialist claim grant.
class SpecialistApplicationView extends StatefulWidget {
  final SpecialistAdminRepository? adminRepository;
  final AuthRepo? authRepository;
  final UserModel? initialUser;

  const SpecialistApplicationView({
    super.key,
    this.adminRepository,
    this.authRepository,
    this.initialUser,
  });

  @override
  State<SpecialistApplicationView> createState() =>
      _SpecialistApplicationViewState();
}

class _SpecialistApplicationViewState extends State<SpecialistApplicationView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _organizationController;
  late final TextEditingController _specialtyController;
  late final TextEditingController _phoneController;
  late final TextEditingController _licenseController;
  late final TextEditingController _notesController;

  UserModel? _user;
  SpecialistApplication? _application;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  SpecialistAdminRepository get _repo =>
      widget.adminRepository ?? sl<SpecialistAdminRepository>();

  AuthRepo? get _authRepo =>
      widget.authRepository ??
      (sl.isRegistered<AuthRepo>() ? sl<AuthRepo>() : null);

  @override
  void initState() {
    super.initState();
    _user =
        widget.initialUser ??
        (sl.isRegistered<AccountSession>() ? sl<AccountSession>().user : null);
    _nameController = TextEditingController(text: _user?.name ?? '');
    _organizationController = TextEditingController(
      text: _user?.organization ?? '',
    );
    _specialtyController = TextEditingController();
    _phoneController = TextEditingController();
    _licenseController = TextEditingController();
    _notesController = TextEditingController();
    _loadApplication();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _organizationController.dispose();
    _specialtyController.dispose();
    _phoneController.dispose();
    _licenseController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadApplication() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = _user ?? await _authRepo?.getCurrentUser();
      if (!mounted) return;
      _user = user;
      if (user == null) {
        setState(() => _loading = false);
        return;
      }
      final app = await _repo.getOwnApplication(user.id);
      if (!mounted) return;
      if (app != null) {
        _application = app;
        _nameController.text = app.name;
        _organizationController.text = app.organization ?? '';
        _specialtyController.text = app.specialty ?? '';
        _phoneController.text = app.phone ?? '';
        _licenseController.text = app.licenseNumber ?? '';
        _notesController.text = app.notes ?? '';
      } else {
        final now = DateTime.now();
        _application = SpecialistApplication(
          uid: user.id,
          name: user.name,
          email: user.email,
          organization: user.organization,
          status:
              user.applicationStatus ?? SpecialistApplicationStatus.incomplete,
          createdAt: now,
          updatedAt: now,
        );
      }
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل بيانات طلب الاعتماد: $e';
      });
    }
  }

  SpecialistApplication _buildDraftFromForm() {
    final user = _user!;
    final now = DateTime.now();
    final base =
        _application ??
        SpecialistApplication(
          uid: user.id,
          name: user.name,
          email: user.email,
          createdAt: now,
          updatedAt: now,
        );
    return base.copyWith(
      name: _nameController.text.trim(),
      email: user.email,
      organization: _organizationController.text.trim(),
      specialty: _specialtyController.text.trim(),
      phone: _phoneController.text.trim(),
      licenseNumber: _licenseController.text.trim(),
      notes: _notesController.text.trim(),
      clearRejectionReason: true,
      updatedAt: now,
    );
  }

  Future<void> _save({required bool submitNow}) async {
    if (_saving || _user == null) return;
    if (submitNow && !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final draft = _buildDraftFromForm();
      final saved = submitNow
          ? await _repo.submitOrResubmitApplication(draft)
          : await _repo.saveApplicationDraft(draft);
      if (!mounted) return;
      setState(() {
        _application = saved;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            submitNow
                ? 'تم إرسال طلب الاعتماد للمراجعة الإدارية.'
                : 'تم حفظ المسودة محليًا وعلى الخادم.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'تعذر حفظ الطلب: $e';
      });
    }
  }

  Future<void> _refreshPermissions() async {
    if (mounted) {
      AuthCubit? cubit;
      try {
        cubit = context.read<AuthCubit>();
      } on Object {
        cubit = null;
      }
      if (cubit != null) {
        await cubit.refreshSession();
        return;
      }
    }
    final res = await _authRepo?.refreshSession();
    if (!mounted) return;
    if (res != null && res.isSuccess && res.data != null) {
      setState(() => _user = res.data);
      final target = postAuthRouteForUser(res.data!);
      if (target == AppRoutes.specialistDashboard ||
          target == AppRoutes.adminSpecialists) {
        context.go(target);
      }
    } else if (res != null && !res.isSuccess) {
      setState(() => _error = res.error);
    }
  }

  Future<void> _logout() async {
    await _authRepo?.logout();
    if (mounted) context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final status =
        _application?.status ??
        _user?.applicationStatus ??
        SpecialistApplicationStatus.incomplete;
    final canEdit =
        status == SpecialistApplicationStatus.incomplete ||
        status == SpecialistApplicationStatus.rejected;

    final (statusLabel, statusColor, statusDesc) = switch (status) {
      SpecialistApplicationStatus.incomplete => (
        'ملف غير مكتمل',
        AppColors.secondary,
        'أكمل بياناتك المهنية وأرسل الطلب للمراجعة قبل فتح لوحة الحالات.',
      ),
      SpecialistApplicationStatus.pending => (
        'قيد المراجعة الإدارية',
        AppColors.primary,
        'تم إرسال طلبك وهو الآن قيد مراجعة إدارة المنصة. لن تفتح لوحة الحالات إلا بعد منح صلاحية الأخصائي من الخادم.',
      ),
      SpecialistApplicationStatus.rejected => (
        'يحتاج تعديل وإعادة إرسال',
        AppColors.error,
        'تمت مراجعة الطلب وهناك ملاحظات تستوجب التحديث ثم إعادة الإرسال.',
      ),
      SpecialistApplicationStatus.approved => (
        'تمت الموافقة المبدئية',
        AppColors.accentMintDark,
        'اضغط «تحديث الصلاحيات» لتحديث رمز التحقق والانتقال إلى مساحة الأخصائي.',
      ),
    };

    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthSuccess) {
          setState(() => _user = state.user);
          final target = postAuthRouteForUser(state.user);
          if (target == AppRoutes.specialistDashboard ||
              target == AppRoutes.adminSpecialists) {
            context.go(target);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('ما زالت الصلاحيات قيد المراجعة الإدارية.'),
              ),
            );
          }
        } else if (state is AuthFailure) {
          setState(() => _error = state.message);
        }
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('بوابة اعتماد الأخصائي'),
            actions: [
              IconButton(
                tooltip: 'تسجيل الخروج',
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ),
          body: PhonologicalBackground(
            variant: PhonologicalSceneVariant.specialistClean,
            child: SafeArea(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: EdgeInsets.all(AppSpacing.l.w),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              YasserSurfaceCard(
                                child: Padding(
                                  padding: EdgeInsets.all(AppSpacing.m.w),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: statusColor.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              statusLabel,
                                              style: AppTextStyles.labelLarge
                                                  .copyWith(
                                                    color: statusColor,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                          ),
                                          if (_user != null)
                                            Text(
                                              _user!.email,
                                              style: AppTextStyles.bodySmall
                                                  .copyWith(
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                            ),
                                        ],
                                      ),
                                      SizedBox(height: 10.h),
                                      Text(
                                        statusDesc,
                                        style: AppTextStyles.bodyMedium,
                                      ),
                                      if ((_application?.rejectionReason ?? '')
                                          .isNotEmpty) ...[
                                        SizedBox(height: 10.h),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: AppColors.error.withValues(
                                              alpha: 0.08,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            border: Border.all(
                                              color: AppColors.error.withValues(
                                                alpha: 0.3,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            'سبب الإرجاع: ${_application!.rejectionReason}',
                                            style: AppTextStyles.bodyMedium
                                                .copyWith(
                                                  color: AppColors.error,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                      SizedBox(height: 12.h),
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 8,
                                        children: [
                                          SizedBox(
                                            width: 220,
                                            child: SecondaryButton(
                                              label: 'تحديث الصلاحيات',
                                              icon: const Icon(
                                                Icons.refresh_rounded,
                                              ),
                                              onPressed: _refreshPermissions,
                                            ),
                                          ),
                                          SizedBox(
                                            width: 220,
                                            child: SecondaryButton(
                                              label:
                                                  'الذهاب لعالم الطفل التجريبي',
                                              icon: const Icon(
                                                Icons.explore_outlined,
                                              ),
                                              onPressed: () =>
                                                  context.go(AppRoutes.home),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_error != null) ...[
                                SizedBox(height: 12.h),
                                Text(
                                  _error!,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.error,
                                  ),
                                ),
                              ],
                              SizedBox(height: 16.h),
                              YasserSurfaceCard(
                                child: Padding(
                                  padding: EdgeInsets.all(AppSpacing.m.w),
                                  child: Form(
                                    key: _formKey,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          'البيانات المهنية لطلب الاعتماد',
                                          style: AppTextStyles.titleMedium
                                              .copyWith(
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        SizedBox(height: 12.h),
                                        YasserTextField(
                                          controller: _nameController,
                                          label: 'الاسم الكامل للأخصائي',
                                          enabled: canEdit && !_saving,
                                          validator: (v) =>
                                              (v == null || v.trim().isEmpty)
                                              ? 'أدخل الاسم الكامل'
                                              : null,
                                        ),
                                        SizedBox(height: 12.h),
                                        YasserTextField(
                                          controller: _organizationController,
                                          label: 'الجهة / العيادة / المدرسة',
                                          enabled: canEdit && !_saving,
                                          validator: (v) =>
                                              (v == null || v.trim().isEmpty)
                                              ? 'أدخل اسم الجهة أو المركز'
                                              : null,
                                        ),
                                        SizedBox(height: 12.h),
                                        YasserTextField(
                                          controller: _specialtyController,
                                          label: 'التخصص الدقيق',
                                          enabled: canEdit && !_saving,
                                          validator: (v) =>
                                              (v == null || v.trim().isEmpty)
                                              ? 'أدخل التخصص (مثل: تخاطب / تربية خاصة)'
                                              : null,
                                        ),
                                        SizedBox(height: 12.h),
                                        YasserTextField(
                                          controller: _phoneController,
                                          label: 'رقم الهاتف للتواصل',
                                          keyboardType: TextInputType.phone,
                                          enabled: canEdit && !_saving,
                                        ),
                                        SizedBox(height: 12.h),
                                        YasserTextField(
                                          controller: _licenseController,
                                          label:
                                              'رقم الترخيص / القيد المهني (إن وجد)',
                                          enabled: canEdit && !_saving,
                                        ),
                                        SizedBox(height: 12.h),
                                        YasserTextField(
                                          controller: _notesController,
                                          label: 'ملاحظات مهنية إضافية',
                                          variant:
                                              YasserFieldVariant.multilineNotes,
                                          keyboardType: TextInputType.multiline,
                                          textInputAction:
                                              TextInputAction.newline,
                                          maxLines: 3,
                                          enabled: canEdit && !_saving,
                                        ),
                                        if (canEdit) ...[
                                          SizedBox(height: 16.h),
                                          Wrap(
                                            spacing: 12,
                                            runSpacing: 10,
                                            children: [
                                              SizedBox(
                                                width: 240,
                                                child: SecondaryButton(
                                                  label: 'حفظ كمسودة',
                                                  icon: const Icon(
                                                    Icons.save_outlined,
                                                  ),
                                                  onPressed: _saving
                                                      ? null
                                                      : () => _save(
                                                          submitNow: false,
                                                        ),
                                                ),
                                              ),
                                              SizedBox(
                                                width: 260,
                                                child: PrimaryButton(
                                                  label:
                                                      status ==
                                                          SpecialistApplicationStatus
                                                              .rejected
                                                      ? 'إعادة إرسال للمراجعة'
                                                      : 'إرسال للمراجعة',
                                                  isLoading: _saving,
                                                  icon: const Icon(
                                                    Icons.send_rounded,
                                                  ),
                                                  onPressed: _saving
                                                      ? null
                                                      : () => _save(
                                                          submitNow: true,
                                                        ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
