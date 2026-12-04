import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/phonological_background.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/yasser_buttons.dart';
import '../../../../core/widgets/yasser_surface_card.dart';
import '../../../../core/widgets/yasser_text_field.dart';
import '../../../../app/dependency_injection/service_locator.dart';
import '../../../authentication/data/repos/auth_repo.dart';
import '../../data/models/specialist_models.dart';
import '../cubits/specialist_cubit.dart';
import '../cubits/specialist_state.dart';
import '../widgets/assessment_form_sheet.dart';
import '../widgets/assessment_result_tables.dart';
import '../widgets/case_form_sheet.dart';
import '../widgets/case_progress_chart.dart';

/// Individual Child Case Profile screen displaying real progress trajectories,
/// guided training session launcher, full attempt history, and specialist notes.
class CaseDetailView extends StatefulWidget {
  final String caseId;

  const CaseDetailView({super.key, required this.caseId});

  @override
  State<CaseDetailView> createState() => _CaseDetailViewState();
}

class _CaseDetailViewState extends State<CaseDetailView> {
  final TextEditingController _noteController = TextEditingController();
  String? _selectedAssessmentId;
  String? _specialistName;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<SpecialistCubit>();
    if (cubit.state.caseById(widget.caseId) == null) {
      cubit.loadCaseById(widget.caseId);
    }
    _loadSpecialistName();
  }

  Future<void> _loadSpecialistName() async {
    if (!sl.isRegistered<AuthRepo>()) return;
    final user = await sl<AuthRepo>().getCurrentUser();
    if (mounted) {
      setState(() => _specialistName = user?.name);
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _handleStartGuidedSession(SpecialistCase item) async {
    final cubit = context.read<SpecialistCubit>();
    final session = await cubit.startGuidedSession(
      caseId: item.id,
      targetPhonemes: item.targetPhonemes,
    );
    if (!mounted) return;
    final uri = Uri(
      path: AppRoutes.game,
      queryParameters: {
        'caseId': item.id,
        'sessionId': session.id,
        'caseName': item.childName,
        if (item.targetPhonemes.isNotEmpty)
          'phonemes': item.targetPhonemes.join(','),
      },
    );
    await context.push(uri.toString());
    if (mounted) {
      await cubit.completeSession(caseId: item.id, sessionId: session.id);
    }
  }

  Future<void> _handleEditCase(SpecialistCase item) async {
    final result = await showCaseFormSheet(
      context,
      existingCase: item,
      defaultExaminerName: _specialistName,
      onSubmit: (form) async {
        await context.read<SpecialistCubit>().updateCase(
          item.copyWith(
            childName: form.childName,
            ageYears: form.ageYears,
            birthDate: form.birthDate,
            clearBirthDate: form.birthDate == null,
            gender: form.gender,
            clearGender: form.gender == null,
            caseType: form.caseType,
            clearCaseType: form.caseType == null,
            caseTypeDetail: form.caseTypeDetail,
            clearCaseTypeDetail: form.caseTypeDetail == null,
            guardianPhone: form.guardianPhone,
            targetPhonemes: form.targetPhonemes,
            clinicalNotes: form.clinicalNotes,
            status: form.status,
          ),
        );
      },
    );
    if (result != null && mounted) {
      showYasserSnackBar(context, message: 'تم تحديث بيانات الحالة بنجاح');
    }
  }

  Future<void> _handleCreateAssessment(SpecialistCase item) async {
    AssessmentRecord? created;
    final cubit = context.read<SpecialistCubit>();
    final result = await showAssessmentFormSheet(
      context,
      parentCase: item,
      defaultExaminerName: _specialistName,
      onSubmit: (form) async {
        created = await cubit.createAssessment(
          caseId: item.id,
          caseName: form.caseName,
          assessmentDate: form.assessmentDate,
          birthDate: form.birthDate,
          chronologicalAge: form.chronologicalAge,
          ageManuallyEdited: form.ageManuallyEdited,
          gender: form.gender,
          caseType: form.caseType,
          caseTypeDetail: form.caseTypeDetail,
          respondentName: form.respondentName,
          respondentAddress: form.respondentAddress,
          relationshipDays: form.relationshipDays,
          relationshipMonths: form.relationshipMonths,
          examinerName: form.examinerName,
          examinerAddress: form.examinerAddress,
        );
      },
    );
    if (result != null && created != null && mounted) {
      setState(() => _selectedAssessmentId = created!.id);
      showYasserSnackBar(context, message: 'تم تسجيل استمارة التقييم بنجاح');
    }
  }

  Future<void> _handleEditAssessment(
    SpecialistCase item,
    AssessmentRecord assessment,
  ) async {
    final result = await showAssessmentFormSheet(
      context,
      parentCase: item,
      existingAssessment: assessment,
      defaultExaminerName: _specialistName,
      onSubmit: (form) async {
        await context.read<SpecialistCubit>().updateAssessment(
          assessment.copyWith(
            caseName: form.caseName,
            assessmentDate: form.assessmentDate,
            birthDate: form.birthDate,
            clearBirthDate: form.birthDate == null,
            chronologicalAge: form.chronologicalAge,
            clearChronologicalAge: form.chronologicalAge == null,
            ageManuallyEdited: form.ageManuallyEdited,
            gender: form.gender,
            clearGender: form.gender == null,
            caseType: form.caseType,
            clearCaseType: form.caseType == null,
            caseTypeDetail: form.caseTypeDetail,
            clearCaseTypeDetail: form.caseTypeDetail == null,
            respondentName: form.respondentName,
            respondentAddress: form.respondentAddress,
            relationshipDays: form.relationshipDays,
            clearRelationshipDays: form.relationshipDays == null,
            relationshipMonths: form.relationshipMonths,
            clearRelationshipMonths: form.relationshipMonths == null,
            examinerName: form.examinerName,
            examinerAddress: form.examinerAddress,
          ),
        );
      },
    );
    if (result != null && mounted) {
      showYasserSnackBar(context, message: 'تم تحديث بيانات التقييم بنجاح');
    }
  }

  Future<void> _handleDeleteCase(SpecialistCase item) async {
    final isCloud = context.read<SpecialistCubit>().isCloudSynced;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف ملف الحالة؟'),
        content: Text(
          isCloud
              ? 'سيتم حذف ملف "${item.childName}" وجميع الجلسات والمحاولات المرتبطة به نهائياً من السحابة.'
              : 'سيتم حذف ملف "${item.childName}" وجميع الجلسات والمحاولات المرتبطة به نهائياً من هذا الجهاز.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'حذف نهائي',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<SpecialistCubit>().deleteCase(item.id);
    if (mounted) {
      context.go(AppRoutes.specialistDashboard);
    }
  }

  Future<void> _handleAddNote(String caseId) async {
    final text = _noteController.text.trim();
    if (text.isEmpty) return;
    await context.read<SpecialistCubit>().addCaseNote(
      caseId: caseId,
      content: text,
    );
    _noteController.clear();
    if (mounted) {
      FocusScope.of(context).unfocus();
      showYasserSnackBar(context, message: 'تم حفظ ملاحظة الأخصائي');
    }
  }

  Future<void> _handleEditNote(SpecialistNoteEntry note) async {
    final controller = TextEditingController(text: note.content);
    final updatedText = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('تعديل الملاحظة الإكلينيكية'),
          content: TextField(
            controller: controller,
            maxLines: 4,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'نص الملاحظة',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final t = controller.text.trim();
                if (t.isNotEmpty) Navigator.of(ctx).pop(t);
              },
              child: const Text('حفظ التعديل'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (updatedText == null || !mounted) return;
    await context.read<SpecialistCubit>().updateCaseNote(
      note: note,
      content: updatedText,
    );
    if (mounted) {
      showYasserSnackBar(context, message: 'تم تحديث الملاحظة');
    }
  }

  Future<void> _handleDeleteNote(SpecialistNoteEntry note) async {
    await context.read<SpecialistCubit>().deleteCaseNote(
      caseId: note.caseId,
      noteId: note.id,
    );
    if (mounted) {
      showYasserSnackBar(context, message: 'تم حذف الملاحظة');
    }
  }

  String _formatDate(DateTime dt) {
    final y = dt.year;
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$y/$m/$d • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PhonologicalBackground(
        variant: PhonologicalSceneVariant.calmClinical,
        child: SafeArea(
          child: BlocBuilder<SpecialistCubit, SpecialistState>(
            builder: (context, state) {
              final item = state.caseById(widget.caseId);
              if (state.isLoading && item == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (item == null) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.all(24.w),
                    child: YasserEmptyState(
                      icon: state.errorMessage != null
                          ? Icons.cloud_off_rounded
                          : Icons.person_off_rounded,
                      title: state.errorMessage != null
                          ? 'تعذّر تحميل ملف الحالة'
                          : 'ملف الحالة غير موجود',
                      subtitle:
                          state.errorMessage ??
                          'ربما تم حذف هذا الملف أو لم يعد متوفراً.',
                      action: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PrimaryButton(
                            label: 'إعادة المحاولة',
                            icon: const Icon(Icons.refresh_rounded),
                            onPressed: () => context
                                .read<SpecialistCubit>()
                                .loadCaseById(widget.caseId),
                          ),
                          SizedBox(height: 10.h),
                          YasserOutlineButton(
                            label: 'العودة للوحة الأخصائي',
                            onPressed: () =>
                                context.go(AppRoutes.specialistDashboard),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final summary = state.summaryForCase(item.id);
              final sessions = state.sessionsForCase(item.id);
              final attempts = state.attemptsForCase(item.id);
              final notes = state.notesForCase(item.id);
              final assessments = state.assessmentsForCase(item.id);
              final activeAssessment = assessments.isEmpty
                  ? null
                  : assessments.firstWhere(
                      (a) => a.id == _selectedAssessmentId,
                      orElse: () => assessments.first,
                    );

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 32.h),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _buildHeaderBar(context, item),
                        SizedBox(height: 14.h),
                        _buildIdentityCard(item),
                        SizedBox(height: 12.h),
                        _buildStatsAndPhonemesCard(item, summary),
                        SizedBox(height: 14.h),

                        // Guided Session CTA
                        YasserGameActionButton(
                          label: 'بدء جلسة تدريب نطق موجهة',
                          subtitle: item.targetPhonemes.isNotEmpty
                              ? 'تركيز على الأصوات: ${item.targetPhonemes.join(" ، ")}'
                              : 'جميع بطاقات التدريب الصوتي',
                          icon: Icons.mic_external_on_rounded,
                          onPressed: () => _handleStartGuidedSession(item),
                        ),

                        SizedBox(height: 20.h),

                        // Chronological Session History
                        Text(
                          'سجل الجلسات التدريبية (${sessions.length})',
                          style: AppTextStyles.headlineSmall,
                        ),
                        SizedBox(height: 8.h),
                        if (sessions.isEmpty)
                          YasserSurfaceCard(
                            backgroundColor: AppColors.surfaceVariant,
                            padding: EdgeInsets.all(14.w),
                            radius: AppSpacing.radiusM,
                            lipDepth: 2.0,
                            child: Text(
                              'لم تبدأ جلسات تدريب نطق لهذه الحالة بعد.',
                              style: AppTextStyles.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          )
                        else
                          for (final session in sessions)
                            Padding(
                              padding: EdgeInsets.only(bottom: 8.h),
                              child: _SessionHistoryTile(
                                session: session,
                                linkedAttemptsCount: attempts
                                    .where((a) => a.sessionId == session.id)
                                    .length,
                                formatDate: _formatDate,
                                onCompleteSession: session.completedAt == null
                                    ? () => context
                                          .read<SpecialistCubit>()
                                          .completeSession(
                                            caseId: item.id,
                                            sessionId: session.id,
                                          )
                                    : null,
                              ),
                            ),

                        SizedBox(height: 20.h),

                        // Real Progress Chart
                        CaseProgressChart(
                          scoredAttempts: summary.scoredTrajectory,
                        ),

                        SizedBox(height: 20.h),

                        // Specialist Clinical Observations Section
                        Text(
                          'الملاحظات الإكلينيكية للأخصائي',
                          style: AppTextStyles.headlineSmall,
                        ),
                        SizedBox(height: 8.h),
                        YasserSurfaceCard(
                          padding: EdgeInsets.all(14.w),
                          radius: AppSpacing.radiusL,
                          lipDepth: 3.0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              YasserTextField(
                                controller: _noteController,
                                variant: YasserFieldVariant.multilineNotes,
                                hint:
                                    'أضف ملاحظة جلسة أو توصية منزلية لولي الأمر...',
                              ),
                              SizedBox(height: 10.h),
                              PrimaryButton(
                                label: 'إضافة ملاحظة للسجل',
                                height: 48,
                                icon: const Icon(Icons.note_add_rounded),
                                onPressed: () => _handleAddNote(item.id),
                              ),
                              if (notes.isNotEmpty) ...[
                                SizedBox(height: 14.h),
                                const Divider(color: AppColors.borderSoft),
                                for (final n in notes)
                                  Padding(
                                    padding: EdgeInsets.only(top: 10.h),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                _formatDate(n.createdAt),
                                                textDirection:
                                                    TextDirection.ltr,
                                                style: AppTextStyles.labelSmall
                                                    .copyWith(
                                                      color: AppColors
                                                          .secondaryDark,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                              SizedBox(height: 2.h),
                                              Text(
                                                n.content,
                                                style: AppTextStyles.bodySmall
                                                    .copyWith(
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'تعديل الملاحظة',
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                          ),
                                          onPressed: () => _handleEditNote(n),
                                        ),
                                        IconButton(
                                          tooltip: 'حذف الملاحظة',
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: AppColors.error,
                                          ),
                                          onPressed: () => _handleDeleteNote(n),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),

                        SizedBox(height: 20.h),

                        // Chronological Attempt History
                        Text(
                          'سجل المحاولات الصوتية المسجلة (${attempts.length})',
                          style: AppTextStyles.headlineSmall,
                        ),
                        SizedBox(height: 8.h),
                        if (attempts.isEmpty)
                          YasserSurfaceCard(
                            backgroundColor: AppColors.surfaceVariant,
                            padding: EdgeInsets.all(18.w),
                            radius: AppSpacing.radiusM,
                            lipDepth: 2.0,
                            child: Text(
                              'لم تُسجّل أي محاولات لهذه الحالة بعد. عند تشغيل جلسة تدريب نطق موجهة، ستُحفظ كل محاولة هنا تلقائياً.',
                              style: AppTextStyles.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          )
                        else
                          ...attempts.map(
                            (attempt) => Padding(
                              padding: EdgeInsets.only(bottom: 10.h),
                              child: _AttemptHistoryTile(
                                attempt: attempt,
                                formattedTime: _formatDate(attempt.timestamp),
                              ),
                            ),
                          ),

                        SizedBox(height: 20.h),

                        // Detailed Performance Separation (Scored vs Inconclusive vs Total)
                        _DetailedOutcomeSummaryCard(
                          totalSessions: summary.totalSessions,
                          attempts: attempts,
                        ),

                        SizedBox(height: 20.h),

                        // Specialist Personalized Adventure Assignment (Phase 0.2)
                        _SpecialistAssignmentsCard(
                          item: item,
                          assignments: state.assignmentsForCase(item.id),
                          onAssign:
                              ({
                                required String regionId,
                                required List<String> phonemes,
                                required int difficulty,
                              }) {
                                final regionLabel =
                                    _SpecialistAssignmentsCard
                                        .regionLabels[regionId] ??
                                    regionId;
                                context
                                    .read<SpecialistCubit>()
                                    .assignPersonalizedAdventure(
                                      caseId: item.id,
                                      title:
                                          'مغامرة $regionLabel (${item.childName})',
                                      targetPhonemes: phonemes,
                                      difficultyLevel: difficulty,
                                      assignedRegionId: regionId,
                                    );
                              },
                          onRemove: (assignmentId) {
                            context.read<SpecialistCubit>().removeAssignment(
                              assignmentId,
                            );
                          },
                        ),
                        SizedBox(height: 20.h),

                        // Original Assessment Records & Result Tables
                        _buildAssessmentsSection(
                          context,
                          item: item,
                          assessments: assessments,
                          activeAssessment: activeAssessment,
                        ),
                      ]),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderBar(BuildContext context, SpecialistCase item) {
    return Row(
      children: [
        YasserIconButton(
          icon: Icons.arrow_back_rounded,
          tooltip: 'رجوع',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.specialistDashboard);
            }
          },
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Text(
            'ملف الحالة التدريبي',
            style: AppTextStyles.headlineSmall,
          ),
        ),
        YasserIconButton(
          icon: Icons.edit_rounded,
          tooltip: 'تعديل البيانات',
          onPressed: () => _handleEditCase(item),
        ),
        SizedBox(width: 8.w),
        YasserIconButton(
          icon: Icons.delete_outline_rounded,
          iconColor: AppColors.error,
          tooltip: 'حذف الحالة',
          onPressed: () => _handleDeleteCase(item),
        ),
      ],
    );
  }

  Widget _buildIdentityCard(SpecialistCase item) {
    return YasserSurfaceCard(
      padding: EdgeInsets.all(16.w),
      radius: AppSpacing.radiusXL,
      lipDepth: 3.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: ShapeDecoration(
                  color: AppColors.secondarySoft,
                  shape: YasserShapes.squircle(16),
                ),
                child: Center(
                  child: Text(
                    item.childName.characters.first,
                    style: AppTextStyles.headlineMedium.copyWith(
                      color: AppColors.secondaryDark,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.childName,
                            style: AppTextStyles.headlineSmall.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            item.status.arabicLabel,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.primaryDeep,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      item.birthDate != null
                          ? 'تاريخ الميلاد: ${_formatDayMonthYear(item.birthDate!)}'
                          : 'العمر المسجل: ${item.ageYears > 0 ? "${item.ageYears} سنوات" : "غير محدد"}',
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Text(
            'النوع: ${item.gender?.arabicLabel ?? "غير محدد"} • نوع الحالة: ${item.caseType?.arabicLabel ?? "غير محدد"}${item.caseTypeDetail?.isNotEmpty == true ? " (${item.caseTypeDetail})" : ""}',
            style: AppTextStyles.labelSmall,
          ),
          Text(
            'هاتف ولي الأمر: ${item.guardianPhone?.isNotEmpty == true ? item.guardianPhone : "غير مسجل"}',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (item.clinicalNotes.trim().isNotEmpty) ...[
            SizedBox(height: 8.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(10.w),
              decoration: ShapeDecoration(
                color: AppColors.surfaceVariant,
                shape: YasserShapes.squircle(10),
              ),
              child: Text(item.clinicalNotes, style: AppTextStyles.bodySmall),
            ),
          ],
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.only(bottom: 4.h),
              title: Text(
                'تواريخ التسجيل والتحديث',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.secondaryDeep,
                  fontWeight: FontWeight.w800,
                ),
              ),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    'تاريخ التسجيل: ${_formatDate(item.createdAt)}\nآخر تحديث: ${_formatDate(item.updatedAt)}',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsAndPhonemesCard(
    SpecialistCase item,
    CaseProgressSummary summary,
  ) {
    return YasserSurfaceCard(
      padding: EdgeInsets.all(16.w),
      radius: AppSpacing.radiusXL,
      lipDepth: 3.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (item.targetPhonemes.isNotEmpty) ...[
            Text(
              'الأصوات المستهدفة للتدريب',
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: [
                for (final ph in item.targetPhonemes)
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: AppColors.primarySoft,
                      shape: YasserShapes.squircle(10),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      child: Text(
                        'حرف ($ph)',
                        style: AppTextStyles.labelMedium.copyWith(
                          color: AppColors.primaryDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(color: AppColors.borderSoft, height: 20),
          ],
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'الجلسات',
                  value: '${summary.totalSessions}',
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'المحاولات',
                  value: '${summary.totalAttempts}',
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'مطابقة',
                  value: '${summary.passedAttemptsCount}',
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'المتوسط',
                  value: summary.averageScoreIndicator != null
                      ? '${summary.averageScoreIndicator!.round()}%'
                      : '—',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDayMonthYear(DateTime d) {
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    return '$day / $month / ${d.year}';
  }

  Widget _buildAssessmentsSection(
    BuildContext context, {
    required SpecialistCase item,
    required List<AssessmentRecord> assessments,
    required AssessmentRecord? activeAssessment,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'استمارات وتقييمات المقياس',
                style: AppTextStyles.headlineSmall,
              ),
            ),
            SizedBox(
              width: 140.w,
              child: YasserOutlineButton(
                label: 'تقييم جديد',
                height: 44,
                icon: const Icon(
                  Icons.assignment_add,
                  color: AppColors.primaryDark,
                ),
                onPressed: () => _handleCreateAssessment(item),
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        if (assessments.isEmpty || activeAssessment == null)
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            radius: AppSpacing.radiusL,
            lipDepth: 2.5,
            child: Text(
              'لم تُسجل استمارة تقييم لهذه الحالة بعد. اضغط على «تقييم جديد» لتسجيل بيانات التقييم الأولي وجداول النتائج.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          )
        else ...[
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              for (int i = 0; i < assessments.length; i++)
                ChoiceChip(
                  label: Text(
                    'تقييم #${assessments.length - i} • ${_formatDayMonthYear(assessments[i].assessmentDate)}',
                  ),
                  selected: assessments[i].id == activeAssessment.id,
                  selectedColor: AppColors.primarySoft,
                  onSelected: (_) =>
                      setState(() => _selectedAssessmentId = assessments[i].id),
                ),
            ],
          ),
          SizedBox(height: 10.h),
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            radius: AppSpacing.radiusL,
            lipDepth: 3.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'بيانات التقييم المسجلة',
                        style: AppTextStyles.titleSmall.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      tooltip: 'تعديل هذا التقييم',
                      onPressed: () =>
                          _handleEditAssessment(item, activeAssessment),
                    ),
                  ],
                ),
                _detailRow('اسم الحالة', activeAssessment.caseName),
                _detailRow(
                  'تاريخ التقييم',
                  _formatDayMonthYear(activeAssessment.assessmentDate),
                ),
                _detailRow(
                  'تاريخ الميلاد',
                  activeAssessment.birthDate != null
                      ? _formatDayMonthYear(activeAssessment.birthDate!)
                      : 'غير محدد',
                ),
                _detailRow(
                  'العمر الزمني (يوم / شهر / سنة)',
                  activeAssessment.chronologicalAge?.formattedArabic ??
                      'غير محدد',
                ),
                _detailRow(
                  'النوع',
                  activeAssessment.gender?.arabicLabel ?? 'غير محدد',
                ),
                _detailRow(
                  'نوع الحالة',
                  activeAssessment.caseType == null
                      ? 'غير محدد'
                      : '${activeAssessment.caseType!.arabicLabel}${activeAssessment.caseTypeDetail?.isNotEmpty == true ? " — ${activeAssessment.caseTypeDetail}" : ""}',
                ),
                const Divider(color: AppColors.borderSoft, height: 14),
                _detailRow(
                  'اسم القائم بالاستجابة',
                  activeAssessment.respondentName ?? 'غير مسجل',
                ),
                _detailRow(
                  'عنوانه',
                  activeAssessment.respondentAddress ?? 'غير مسجل',
                ),
                _detailRow(
                  'على علاقة بالحالة منذ (يوم / شهر)',
                  (activeAssessment.relationshipDays == null &&
                          activeAssessment.relationshipMonths == null)
                      ? 'غير مسجل'
                      : '${activeAssessment.relationshipDays ?? 0} يوم / ${activeAssessment.relationshipMonths ?? 0} شهر',
                ),
                const Divider(color: AppColors.borderSoft, height: 14),
                _detailRow(
                  'اسم الأخصائي',
                  activeAssessment.examinerName ?? 'غير مسجل',
                ),
                _detailRow(
                  'عنوان الأخصائي',
                  activeAssessment.examinerAddress ?? 'غير مسجل',
                ),
                SizedBox(height: 12.h),
                Wrap(
                  spacing: 10.w,
                  runSpacing: 8.h,
                  children: [
                    SizedBox(
                      width: 250.w,
                      child: PrimaryButton(
                        label:
                            activeAssessment.completionStatus ==
                                AssessmentCompletionStatus.inProgress
                            ? 'متابعة المقياس الفرعي الأول (${activeAssessment.itemResponses?.where((r) => r.isConfirmedScored).length ?? 0}/18)'
                            : activeAssessment.completionStatus ==
                                  AssessmentCompletionStatus.completed
                            ? 'مراجعة المقياس الفرعي الأول'
                            : 'بدء المقياس الفرعي الأول',
                        icon: const Icon(Icons.assignment_turned_in_outlined),
                        onPressed: () => context.push(
                          AppRoutes.specialistSubscale1Path(
                            item.id,
                            assessmentId: activeAssessment.id,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 210.w,
                      child: SecondaryButton(
                        label: 'فتح عالم ياسر للحالة',
                        icon: const Icon(Icons.public_rounded),
                        onPressed: () => context.push(
                          AppRoutes.specialistWorldPath(
                            caseId: item.id,
                            caseName: item.childName,
                            assessmentId: activeAssessment.id,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          AssessmentResultTablesWidget(assessment: activeAssessment),
        ],
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 3.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$label: ',
            style: AppTextStyles.labelSmall.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textSecondary,
            ),
          ),
          Expanded(child: Text(value, style: AppTextStyles.labelSmall)),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _MiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(label, style: AppTextStyles.labelSmall),
      ],
    );
  }
}

class _AttemptHistoryTile extends StatelessWidget {
  final PronunciationAttemptRecord attempt;
  final String formattedTime;

  const _AttemptHistoryTile({
    required this.attempt,
    required this.formattedTime,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = attempt.passed
        ? AppColors.successDark
        : attempt.scoreIndicator == null
        ? AppColors.info
        : AppColors.primaryDeep;
    final Color bg = attempt.passed
        ? AppColors.successSoft
        : attempt.scoreIndicator == null
        ? AppColors.infoSoft
        : AppColors.accentGoldSoft;

    return YasserSurfaceCard(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      radius: AppSpacing.radiusM,
      lipDepth: 2.5,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: ShapeDecoration(
              color: bg,
              shape: YasserShapes.squircle(12),
            ),
            child: Center(
              child: Text(
                attempt.targetPhoneme,
                style: AppTextStyles.titleMedium.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'كلمة "${attempt.wordArabic}" • ${attempt.arabicOutcomeLabel}',
                  style: AppTextStyles.titleSmall,
                ),
                Text(
                  formattedTime,
                  textDirection: TextDirection.ltr,
                  style: AppTextStyles.labelSmall,
                ),
              ],
            ),
          ),
          Text(
            attempt.scoreIndicator != null
                ? '${attempt.scoreIndicator!.round()}%'
                : 'غير مقاس',
            style: AppTextStyles.titleSmall.copyWith(
              color: accent,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailedOutcomeSummaryCard extends StatelessWidget {
  final int totalSessions;
  final List<PronunciationAttemptRecord> attempts;

  const _DetailedOutcomeSummaryCard({
    required this.totalSessions,
    required this.attempts,
  });

  @override
  Widget build(BuildContext context) {
    final passedCount = attempts.where((a) => a.passed).length;
    final needsPracticeCount = attempts
        .where((a) => a.scoreIndicator != null && !a.passed)
        .length;
    final inconclusiveCount = attempts
        .where((a) => a.scoreIndicator == null)
        .length;

    return YasserSurfaceCard(
      padding: EdgeInsets.all(16.w),
      radius: AppSpacing.radiusL,
      lipDepth: 3.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.analytics_outlined,
                color: AppColors.secondary,
                size: 20,
              ),
              SizedBox(width: 8.w),
              Text('ملخص الأداء المفصّل', style: AppTextStyles.titleMedium),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            'فصل واضح بين محاولات النطق المقيّمة والمحاولات غير الحاسمة تقنياً',
            style: AppTextStyles.bodySmall,
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: _MiniStat(label: 'جلسات', value: '$totalSessions'),
              ),
              Expanded(
                child: _MiniStat(label: 'ناجحة', value: '$passedCount'),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'تحتاج تمرين',
                  value: '$needsPracticeCount',
                ),
              ),
              Expanded(
                child: _MiniStat(
                  label: 'غير حاسمة',
                  value: '$inconclusiveCount',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpecialistAssignmentsCard extends StatefulWidget {
  static const Map<String, String> regionLabels = {
    'sound_garden': 'حديقة الأصوات',
    'animal_forest': 'غابة الحيوانات',
    'word_island': 'جزيرة الكلمات',
    'story_city': 'مدينة الحكايات',
    'hero_castle': 'قلعة الأبطال',
  };

  final SpecialistCase item;
  final List<SpecialistActivityAssignment> assignments;
  final void Function({
    required String regionId,
    required List<String> phonemes,
    required int difficulty,
  })
  onAssign;
  final ValueChanged<String> onRemove;

  const _SpecialistAssignmentsCard({
    required this.item,
    required this.assignments,
    required this.onAssign,
    required this.onRemove,
  });

  @override
  State<_SpecialistAssignmentsCard> createState() =>
      _SpecialistAssignmentsCardState();
}

class _SpecialistAssignmentsCardState
    extends State<_SpecialistAssignmentsCard> {
  String _selectedRegionId = 'sound_garden';
  int _difficulty = 1;
  late List<String> _selectedPhonemes;

  static const _phonemeChoices = ['س', 'ش', 'ر', 'ق', 'ك', 'ب'];

  @override
  void initState() {
    super.initState();
    _selectedPhonemes = widget.item.targetPhonemes.isNotEmpty
        ? [...widget.item.targetPhonemes]
        : ['س', 'ر'];
  }

  @override
  Widget build(BuildContext context) {
    return YasserSurfaceCard(
      padding: EdgeInsets.all(16.w),
      radius: AppSpacing.radiusL,
      lipDepth: 3.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.explore_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'تخصيص مسار المغامرة (الأخصائي)',
                  style: AppTextStyles.titleMedium,
                ),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            'حدد وجهة وحروف التدريب لتوجيه ألعاب الطفل دون كشف التقييم الطبي له.',
            style: AppTextStyles.bodySmall,
          ),
          SizedBox(height: 10.h),
          Wrap(
            spacing: 6.w,
            runSpacing: 6.h,
            children: _SpecialistAssignmentsCard.regionLabels.entries.map((e) {
              final selected = _selectedRegionId == e.key;
              return ChoiceChip(
                label: Text(e.value),
                selected: selected,
                selectedColor: AppColors.primaryContainer,
                onSelected: (_) => setState(() => _selectedRegionId = e.key),
              );
            }).toList(),
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 6.w,
            runSpacing: 6.h,
            children: _phonemeChoices.map((ph) {
              final active = _selectedPhonemes.contains(ph);
              return FilterChip(
                label: Text('حرف $ph'),
                selected: active,
                selectedColor: AppColors.secondaryContainer,
                onSelected: (checked) {
                  setState(() {
                    if (checked) {
                      if (!_selectedPhonemes.contains(ph)) {
                        _selectedPhonemes.add(ph);
                      }
                    } else if (_selectedPhonemes.length > 1) {
                      _selectedPhonemes.remove(ph);
                    }
                  });
                },
              );
            }).toList(),
          ),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 6.w,
            runSpacing: 6.h,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('المستوى:', style: AppTextStyles.labelMedium),
              for (final level in [1, 2, 3])
                ChoiceChip(
                  label: Text('مستوى $level'),
                  selected: _difficulty == level,
                  onSelected: (_) => setState(() => _difficulty = level),
                ),
            ],
          ),
          SizedBox(height: 10.h),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.add_task_rounded),
              label: const Text('تعيين مغامرة مخصصة للطفل'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                widget.onAssign(
                  regionId: _selectedRegionId,
                  phonemes: List<String>.from(_selectedPhonemes),
                  difficulty: _difficulty,
                );
              },
            ),
          ),
          if (widget.assignments.isNotEmpty) ...[
            SizedBox(height: 12.h),
            const Divider(color: AppColors.borderSoft),
            SizedBox(height: 6.h),
            ...widget.assignments.map((a) {
              final regionTitle =
                  _SpecialistAssignmentsCard.regionLabels[a.assignedRegionId] ??
                  a.assignedRegionId;
              return Padding(
                padding: EdgeInsets.only(bottom: 6.h),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${a.title} • $regionTitle • ${a.targetPhonemes.join("، ")}',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: AppColors.error,
                      ),
                      tooltip: 'إزالة التخصيص',
                      onPressed: () => widget.onRemove(a.id),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _SessionHistoryTile extends StatelessWidget {
  final TrainingSessionRecord session;
  final int linkedAttemptsCount;
  final String Function(DateTime dt) formatDate;
  final VoidCallback? onCompleteSession;

  const _SessionHistoryTile({
    required this.session,
    required this.linkedAttemptsCount,
    required this.formatDate,
    this.onCompleteSession,
  });

  @override
  Widget build(BuildContext context) {
    final completed = session.completedAt != null;
    return YasserSurfaceCard(
      padding: EdgeInsets.all(12.w),
      radius: AppSpacing.radiusM,
      lipDepth: 2.0,
      child: Row(
        children: [
          Icon(
            completed ? Icons.check_circle_rounded : Icons.timelapse_rounded,
            color: completed ? AppColors.success : AppColors.primaryDeep,
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.title,
                  style: AppTextStyles.labelLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'بدأت: ${formatDate(session.startedAt)} • محاولات مرتبطة: $linkedAttemptsCount',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  completed
                      ? 'اكتملت: ${formatDate(session.completedAt!)}'
                      : 'الحالة: قيد التنفيذ',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: completed
                        ? AppColors.success
                        : AppColors.primaryDeep,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (!completed && onCompleteSession != null)
            TextButton(
              onPressed: onCompleteSession,
              child: const Text('إنهاء'),
            ),
        ],
      ),
    );
  }
}
