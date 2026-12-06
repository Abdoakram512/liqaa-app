import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/dependency_injection/service_locator.dart';
import '../../../../core/routing/app_routes.dart';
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
import '../../data/repos/specialist_admin_repository.dart';

/// Admin-only review portal for approving/rejecting self-registered specialists
/// and provisioning platform-created specialist accounts via Cloud Functions.
class AdminSpecialistReviewView extends StatefulWidget {
  final SpecialistAdminRepository? adminRepository;
  final AuthRepo? authRepository;

  const AdminSpecialistReviewView({
    super.key,
    this.adminRepository,
    this.authRepository,
  });

  @override
  State<AdminSpecialistReviewView> createState() =>
      _AdminSpecialistReviewViewState();
}

class _AdminSpecialistReviewViewState extends State<AdminSpecialistReviewView> {
  List<SpecialistApplication> _applications = const [];
  SpecialistApplicationStatus? _filterStatus =
      SpecialistApplicationStatus.pending;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  SpecialistAdminRepository get _repo =>
      widget.adminRepository ?? sl<SpecialistAdminRepository>();

  AuthRepo? get _authRepo =>
      widget.authRepository ??
      (sl.isRegistered<AuthRepo>() ? sl<AuthRepo>() : null);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _repo.listApplications();
      if (!mounted) return;
      setState(() {
        _applications = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل طلبات الأخصائيين: $e';
      });
    }
  }

  Future<void> _approve(SpecialistApplication app) async {
    setState(() => _busy = true);
    try {
      await _repo.reviewApplication(targetUid: app.uid, decision: 'approve');
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم اعتماد ${app.name} ومنحه صلاحية الأخصائي.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(SpecialistApplication app) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('إرجاع طلب ${app.name}'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'سبب الرفض أو التعديل المطلوب (3 أحرف على الأقل)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().length < 3) return;
                Navigator.of(ctx).pop(controller.text.trim());
              },
              child: const Text('تأكيد الرفض'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await _repo.reviewApplication(
        targetUid: app.uid,
        decision: 'reject',
        reason: reason,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم إرجاع طلب ${app.name} مع حفظ سبب التعديل.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openInviteSheet() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final orgCtrl = TextEditingController();
    final specCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'إنشاء أو دعوة حساب أخصائي معتمد',
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  YasserTextField(
                    controller: nameCtrl,
                    label: 'الاسم الكامل',
                    validator: (v) =>
                        (v == null || v.trim().length < 2) ? 'مطلوب' : null,
                  ),
                  SizedBox(height: 10.h),
                  YasserTextField(
                    controller: emailCtrl,
                    label: 'البريد الإلكتروني',
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => (v == null || !v.contains('@'))
                        ? 'بريد غير صالح'
                        : null,
                  ),
                  SizedBox(height: 10.h),
                  YasserTextField(
                    controller: orgCtrl,
                    label: 'الجهة / العيادة (اختياري)',
                  ),
                  SizedBox(height: 10.h),
                  YasserTextField(
                    controller: specCtrl,
                    label: 'التخصص (اختياري)',
                  ),
                  SizedBox(height: 16.h),
                  PrimaryButton(
                    label: 'إنشاء وتفعيل الصلاحية',
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    onPressed: () {
                      if (formKey.currentState?.validate() ?? false) {
                        Navigator.of(ctx).pop(true);
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _busy = true);
      try {
        await _repo.createOrInviteSpecialist(
          name: nameCtrl.text,
          email: emailCtrl.text,
          organization: orgCtrl.text,
          specialty: specCtrl.text,
        );
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم إنشاء حساب الأخصائي وتفعيله عبر الخادم.'),
            ),
          );
        }
      } catch (e) {
        if (mounted) setState(() => _error = '$e');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }

    nameCtrl.dispose();
    emailCtrl.dispose();
    orgCtrl.dispose();
    specCtrl.dispose();
  }

  Future<void> _logout() async {
    await _authRepo?.logout();
    if (mounted) context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filterStatus == null
        ? _applications
        : _applications.where((a) => a.status == _filterStatus).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة اعتماد الأخصائيين'),
          actions: [
            IconButton(
              tooltip: 'تحديث القائمة',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton(
              tooltip: 'إنشاء حساب أخصائي',
              onPressed: _busy ? null : _openInviteSheet,
              icon: const Icon(Icons.person_add_alt_1_rounded),
            ),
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
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.m.w,
                    vertical: 10.h,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry
                            in <(SpecialistApplicationStatus?, String)>[
                              (
                                SpecialistApplicationStatus.pending,
                                'قيد المراجعة',
                              ),
                              (SpecialistApplicationStatus.approved, 'معتمد'),
                              (SpecialistApplicationStatus.rejected, 'مرفوض'),
                              (SpecialistApplicationStatus.incomplete, 'مسودة'),
                              (null, 'الكل'),
                            ])
                          Builder(
                            builder: (_) {
                              final count = entry.$1 == null
                                  ? _applications.length
                                  : _applications
                                        .where((a) => a.status == entry.$1)
                                        .length;
                              return ChoiceChip(
                                label: Text('${entry.$2} ($count)'),
                                selected: _filterStatus == entry.$1,
                                onSelected: (_) =>
                                    setState(() => _filterStatus = entry.$1),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.m.w),
                    child: Text(
                      _error!,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ),
                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : visible.isEmpty
                      ? Center(
                          child: Text(
                            'لا توجد طلبات مطابقة للفلتر المحدد.',
                            style: AppTextStyles.bodyLarge,
                          ),
                        )
                      : ListView.separated(
                          padding: EdgeInsets.all(AppSpacing.m.w),
                          itemCount: visible.length,
                          separatorBuilder: (_, _) => SizedBox(height: 10.h),
                          itemBuilder: (context, index) {
                            final app = visible[index];
                            final (
                              statusLabel,
                              statusColor,
                            ) = switch (app.status) {
                              SpecialistApplicationStatus.approved => (
                                'معتمد',
                                AppColors.success,
                              ),
                              SpecialistApplicationStatus.pending => (
                                'قيد المراجعة',
                                AppColors.primaryDeep,
                              ),
                              SpecialistApplicationStatus.rejected => (
                                'مرفوض',
                                AppColors.error,
                              ),
                              SpecialistApplicationStatus.incomplete => (
                                'مسودة',
                                AppColors.secondaryDeep,
                              ),
                            };
                            return YasserSurfaceCard(
                              child: Padding(
                                padding: EdgeInsets.all(AppSpacing.m.w),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            app.name,
                                            style: AppTextStyles.titleMedium
                                                .copyWith(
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
                                            color: statusColor.withValues(
                                              alpha: 0.14,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Text(
                                            statusLabel,
                                            style: AppTextStyles.labelSmall
                                                .copyWith(
                                                  color: statusColor,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 4.h),
                                    Text(
                                      '${app.email}${app.organization != null ? ' • ${app.organization}' : ''}',
                                      style: AppTextStyles.bodySmall.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    if ((app.specialty ?? '').isNotEmpty ||
                                        (app.licenseNumber ?? '')
                                            .isNotEmpty) ...[
                                      SizedBox(height: 4.h),
                                      Text(
                                        [
                                          if ((app.specialty ?? '').isNotEmpty)
                                            'التخصص: ${app.specialty}',
                                          if ((app.licenseNumber ?? '')
                                              .isNotEmpty)
                                            'ترخيص: ${app.licenseNumber}',
                                        ].join(' • '),
                                        style: AppTextStyles.bodySmall,
                                      ),
                                    ],
                                    SizedBox(height: 12.h),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: PrimaryButton(
                                            height: 44,
                                            label: 'اعتماد',
                                            icon: const Icon(
                                              Icons.check_circle_outline,
                                              size: 18,
                                            ),
                                            onPressed: _busy
                                                ? null
                                                : () => _approve(app),
                                          ),
                                        ),
                                        SizedBox(width: 8.w),
                                        Expanded(
                                          flex: 6,
                                          child: SecondaryButton(
                                            height: 44,
                                            label: 'رفض / تعديل',
                                            icon: const Icon(
                                              Icons.cancel_outlined,
                                              size: 18,
                                            ),
                                            onPressed: _busy
                                                ? null
                                                : () => _reject(app),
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
          ),
        ),
      ),
    );
  }
}
