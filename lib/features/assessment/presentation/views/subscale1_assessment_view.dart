import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/dependency_injection/service_locator.dart';
import '../../../../core/audio/yasser_audio_coordinator.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/phonological_background.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/yasser_surface_card.dart';
import '../../../specialist/data/models/specialist_models.dart';
import '../../data/subscale1_catalog.dart';
import '../../data/subscale1_scoring.dart';
import '../cubits/subscale1_cubit.dart';

/// Interactive Clinical & Child-Friendly Runner for Subscale 1:
/// «تعرف الكلمة وتمييز الأصوات» (`18` scored tasks + `2` unscored training cards).
class Subscale1AssessmentView extends StatefulWidget {
  final String caseId;
  final String? caseName;
  final VoidCallback? onCompletedExit;

  const Subscale1AssessmentView({
    super.key,
    required this.caseId,
    this.caseName,
    this.onCompletedExit,
  });

  @override
  State<Subscale1AssessmentView> createState() =>
      _Subscale1AssessmentViewState();
}

class _Subscale1AssessmentViewState extends State<Subscale1AssessmentView> {
  final TextEditingController _noteController = TextEditingController();
  String? _syncedNoteItemId;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _syncNoteController(Subscale1State state) {
    if (state.phase != Subscale1Phase.training &&
        state.phase != Subscale1Phase.scored) {
      return;
    }
    final item = state.currentItem;
    if (_syncedNoteItemId != item.itemId) {
      _syncedNoteItemId = item.itemId;
      _noteController.text = state.responseFor(item.itemId)?.notes ?? '';
    }
  }

  void _openNavigatorSheet(BuildContext context, Subscale1State state) {
    final cubit = context.read<Subscale1Cubit>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
          ),
          decoration: ShapeDecoration(
            color: AppColors.background,
            shape: YasserShapes.squircle(AppSpacing.radiusXL),
          ),
          padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 24.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'خريطة البنود والمراجعة المباشرة',
                      style: AppTextStyles.titleLarge.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${state.summary.confirmedScoredCount} / 18',
                    style: AppTextStyles.labelLarge.copyWith(
                      color: AppColors.primaryDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              Expanded(
                child: ListView(
                  children: [
                    Text(
                      'بطاقات التدريب التمهيدي (غير محسوبة)',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.secondaryDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (
                          int i = 0;
                          i < Subscale1Catalog.trainingItems.length;
                          i++
                        )
                          ActionChip(
                            label: Text(
                              'تدريب ${i + 1}: ${Subscale1Catalog.trainingItems[i].stimulusLabelAr}',
                            ),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              cubit.goToTrainingIndex(i);
                            },
                          ),
                      ],
                    ),
                    SizedBox(height: 12.h),
                    for (final dim in Subscale1DimensionId.values) ...[
                      Text(
                        '${dim.displayHeading} (الدرجة القصوى ${dim.maxScore})',
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (
                            int idx = 0;
                            idx < Subscale1Catalog.scoredItems.length;
                            idx++
                          )
                            if (Subscale1Catalog.scoredItems[idx].dimension ==
                                dim)
                              _ItemStatusPill(
                                indexInDim: Subscale1Catalog
                                    .scoredItems[idx]
                                    .orderInDimension,
                                item: Subscale1Catalog.scoredItems[idx],
                                response: state.responseFor(
                                  Subscale1Catalog.scoredItems[idx].itemId,
                                ),
                                selected:
                                    state.phase == Subscale1Phase.scored &&
                                    state.scoredIndex == idx,
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  cubit.jumpToScoredItem(idx);
                                },
                              ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                    ],
                  ],
                ),
              ),
              SecondaryButton(
                label: 'عرض شاشة الملخص والدرجات',
                icon: const Icon(Icons.summarize_outlined),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  cubit.openSummary();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<Subscale1Cubit, Subscale1State>(
      listenWhen: (prev, curr) => prev.phase != curr.phase,
      listener: (context, state) {
        if (!sl.isRegistered<YasserAudioCoordinator>()) return;
        final coordinator = sl<YasserAudioCoordinator>();
        if (state.phase == Subscale1Phase.training) {
          coordinator.playLineOrFallback(
            scriptId: 's1_intro_friendly',
            arabicText:
                'ركز معايا يا بطل، هنبص على صور جميلة ونسمع صوت كل صورة سوا.',
          );
        } else if (state.phase == Subscale1Phase.scored) {
          coordinator.playLineOrFallback(
            scriptId: 's1_training_to_scored',
            arabicText:
                'شاطر جدًا في التدريب! دلوقتي جاهز نكمل بقية الصور بنفس الحماس؟',
          );
        } else if (state.phase == Subscale1Phase.summary &&
            state.summary.isComplete) {
          coordinator.playLineOrFallback(
            scriptId: 's1_completion_praise',
            arabicText:
                'برافو عليك يا بطل! خلصت رحلتنا النهاردة بنشاط وتركيز هايل.',
          );
        }
      },
      builder: (context, state) {
        _syncNoteController(state);

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                'المقياس الفرعي ١ • ${widget.caseName ?? state.assessment.caseName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  tooltip: 'قائمة البنود والمراجعة',
                  onPressed: () => _openNavigatorSheet(context, state),
                  icon: const Icon(Icons.grid_view_rounded),
                ),
              ],
            ),
            body: PhonologicalBackground(
              variant: PhonologicalSceneVariant.playfulHills,
              child: SafeArea(
                child: Column(
                  children: [
                    _Subscale1StatusHeader(state: state),
                    if (state.statusBannerMessage != null)
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 2.h),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: ShapeDecoration(
                          color: AppColors.primarySoft,
                          shape: YasserShapes.squircle(12),
                        ),
                        child: Text(
                          state.statusBannerMessage!,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.primaryDeep,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Expanded(
                      child: switch (state.phase) {
                        Subscale1Phase.familiarization => _FamiliarizationStep(
                          onStartTraining: () => context
                              .read<Subscale1Cubit>()
                              .completeFamiliarization(),
                          onSkip: () => context
                              .read<Subscale1Cubit>()
                              .completeFamiliarization(skipped: true),
                        ),
                        Subscale1Phase.training ||
                        Subscale1Phase.scored => _InteractiveItemStep(
                          state: state,
                          noteController: _noteController,
                        ),
                        Subscale1Phase.summary => _SummaryStep(
                          state: state,
                          onReviewItems: () =>
                              _openNavigatorSheet(context, state),
                          onDone:
                              widget.onCompletedExit ??
                              () {
                                if (context.canPop()) {
                                  context.pop();
                                }
                              },
                        ),
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Subscale1StatusHeader extends StatelessWidget {
  final Subscale1State state;

  const _Subscale1StatusHeader({required this.state});

  @override
  Widget build(BuildContext context) {
    final summary = state.summary;
    final syncColor = switch (state.syncState) {
      AssessmentSyncState.cloudConfirmed => AppColors.success,
      AssessmentSyncState.syncFailed => AppColors.error,
      _ => AppColors.primaryDeep,
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 4.h),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'تعرف الكلمة وتمييز الأصوات • المؤكد: ${summary.confirmedScoredCount} / 18',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: syncColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  state.syncState.arabicLabel,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: syncColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: summary.confirmedScoredCount / 18.0,
              backgroundColor: AppColors.borderSoft,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FamiliarizationStep extends StatefulWidget {
  final VoidCallback onStartTraining;
  final VoidCallback onSkip;

  const _FamiliarizationStep({
    required this.onStartTraining,
    required this.onSkip,
  });

  @override
  State<_FamiliarizationStep> createState() => _FamiliarizationStepState();
}

class _FamiliarizationStepState extends State<_FamiliarizationStep> {
  final Set<int> _checked = <int>{};

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: YasserSurfaceCard(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'التهيئة الأولية وتجهيز الطفل (اختيارية)',
              style: AppTextStyles.headlineSmall.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              'خطوة إرشادية للفاحص قبل عرض بطاقتي التدريب؛ لا تدخل في الدرجة ويمكن تخطيها مباشرة.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            SizedBox(height: 12.h),
            for (
              int i = 0;
              i < Subscale1Catalog.preliminaryFamiliarityChecklist.length;
              i++
            )
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _checked.contains(i),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _checked.add(i);
                  } else {
                    _checked.remove(i);
                  }
                }),
                title: Text(
                  Subscale1Catalog.preliminaryFamiliarityChecklist[i],
                  style: AppTextStyles.bodyMedium,
                ),
              ),
            SizedBox(height: 14.h),
            PrimaryButton(
              label: 'الانتقال لبطاقتي التدريب (غير محسوبتين)',
              icon: const Icon(Icons.play_arrow_rounded),
              onPressed: widget.onStartTraining,
            ),
            SizedBox(height: 8.h),
            SecondaryButton(
              label: 'تخطي التهيئة والبدء في التدريب',
              onPressed: widget.onSkip,
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveItemStep extends StatelessWidget {
  final Subscale1State state;
  final TextEditingController noteController;

  const _InteractiveItemStep({
    required this.state,
    required this.noteController,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<Subscale1Cubit>();
    final item = state.currentItem;
    final response = state.responseFor(item.itemId);
    final isTraining = item.isTraining;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Dimension + badge card
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isTraining
                            ? AppColors.secondarySoft
                            : AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        isTraining
                            ? 'تدريب غير محسوب (${state.trainingIndex + 1}/2)'
                            : '${item.dimension.displayHeading} • بند ${item.orderInDimension}/${item.dimension.maxScore}',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: isTraining
                              ? AppColors.secondaryDeep
                              : AppColors.primaryDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      item.sourcePageNote,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (item.fixedProjectMapping)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warningSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'تعيين مشروع ثابت (قرار الفاحص هو المرجع)',
                          style: AppTextStyles.labelSmall.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 10.h),
                Text(
                  item.stimulusLabelAr,
                  style: AppTextStyles.titleLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (item.targetPhonemeDisplay != null) ...[
                  SizedBox(height: 4.h),
                  Text(
                    'الصوت المستهدف للعرض الشفهي من الفاحص: ${item.targetPhonemeDisplay}',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.secondaryDeep,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                SizedBox(height: 8.h),
                Text(item.examinerPromptAr, style: AppTextStyles.bodyMedium),
                if (item.sourceCaveatAr != null) ...[
                  SizedBox(height: 8.h),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      item.sourceCaveatAr!,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          SizedBox(height: 12.h),

          // Child Stimulus Area
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            child: _StimulusArea(
              item: item,
              response: response,
              onSelectChoice: cubit.setSelectedChoice,
            ),
          ),

          SizedBox(height: 12.h),

          // Examiner Scoring & Observation Bar
          YasserSurfaceCard(
            padding: EdgeInsets.all(14.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isTraining
                      ? 'توثيق التدريب التمهيدي (بدون درجة)'
                      : 'تثبيت تقدير الفاحص (المرجع المعتمد)',
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (!isTraining) ...[
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      Expanded(
                        child: _ScoreActionButton(
                          label: 'صحيح (1)',
                          icon: Icons.check_circle_outline_rounded,
                          color: AppColors.success,
                          selected:
                              response?.isTechnicalRetry != true &&
                              response?.examinerScore == 1,
                          onTap: () => cubit.setExaminerScore(1),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: _ScoreActionButton(
                          label: 'خطأ / عدم استجابة (0)',
                          icon: Icons.cancel_outlined,
                          color: AppColors.error,
                          selected:
                              response?.isTechnicalRetry != true &&
                              response?.examinerScore == 0,
                          onTap: () => cubit.setExaminerScore(0),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  _ScoreActionButton(
                    label: 'إعادة تقنية (ضوضاء / لم يُسمع — لا يُحسب صفرًا)',
                    icon: Icons.replay_circle_filled_rounded,
                    color: AppColors.secondaryDeep,
                    selected: response?.isTechnicalRetry == true,
                    onTap: cubit.markTechnicalRetry,
                  ),
                ],
                if (item.interactionKind ==
                        Subscale1InteractionKind.pictureNaming ||
                    item.interactionKind ==
                        Subscale1InteractionKind.figureGroundIsolation ||
                    item.interactionKind ==
                        Subscale1InteractionKind.shipInsideWordProbe) ...[
                  SizedBox(height: 10.h),
                  SecondaryButton(
                    label: state.isObservingAudio
                        ? 'جارٍ الرصد الصوتي الاستئناسي...'
                        : 'رصد صوتي أعمى (مؤشر استئناسي للفاحص فقط)',
                    isLoading: state.isObservingAudio,
                    icon: const Icon(Icons.graphic_eq_rounded),
                    onPressed: state.isObservingAudio
                        ? null
                        : cubit.runBlindAcousticObservation,
                  ),
                  if ((response?.acousticSummary ?? '').isNotEmpty) ...[
                    SizedBox(height: 6.h),
                    Text(
                      'المؤشر الاستئناسي: ${response!.acousticSummary}',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.primaryDeep,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
                SizedBox(height: 10.h),
                TextField(
                  controller: noteController,
                  onChanged: cubit.setItemNotes,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظة الفاحص على استجابة الطفل (اختياري)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 14.h),

          // Step navigation buttons (safe Row with Expanded!)
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'السابق',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed:
                      (state.phase == Subscale1Phase.training &&
                          state.trainingIndex == 0)
                      ? null
                      : cubit.previousStep,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: PrimaryButton(
                  label: isTraining
                      ? (state.trainingIndex == 0
                            ? 'التدريب التالي'
                            : 'بدء البنود المحسوبة')
                      : (state.scoredIndex <
                                Subscale1Catalog.scoredItems.length - 1
                            ? 'البند التالي'
                            : 'إنهاء وعرض الملخص'),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  onPressed: cubit.nextStep,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StimulusArea extends StatelessWidget {
  final Subscale1ItemSpec item;
  final SubscaleItemResponse? response;
  final Future<void> Function(String? choice) onSelectChoice;

  const _StimulusArea({
    required this.item,
    required this.response,
    required this.onSelectChoice,
  });

  @override
  Widget build(BuildContext context) {
    switch (item.interactionKind) {
      case Subscale1InteractionKind.pictureNaming:
      case Subscale1InteractionKind.figureGroundIsolation:
        return Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                item.primaryAssetPath,
                height: 210,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  height: 160,
                  alignment: Alignment.center,
                  color: AppColors.surfaceVariant,
                  child: Text(item.stimulusLabelAr),
                ),
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              item.childResponseInstructionAr,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );

      case Subscale1InteractionKind.eightCardPairSelection:
        final selectedIds = (response?.selectedChoice ?? '')
            .split('+')
            .where((e) => e.isNotEmpty)
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'اختر صورتين حسب استجابة الطفل (${selectedIds.length} / 2 محدد):',
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: item.cardOptions.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.25,
              ),
              itemBuilder: (context, idx) {
                final card = item.cardOptions[idx];
                final isSelected = selectedIds.contains(card.id);
                return InkWell(
                  onTap: () {
                    final next = List<String>.from(selectedIds);
                    if (isSelected) {
                      next.remove(card.id);
                    } else {
                      if (next.length >= 2) next.removeAt(0);
                      next.add(card.id);
                    }
                    onSelectChoice(next.isEmpty ? null : next.join('+'));
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: ShapeDecoration(
                      color: isSelected
                          ? AppColors.primarySoft
                          : AppColors.surface,
                      shape: YasserShapes.squircle(
                        14,
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.borderSoft,
                          width: isSelected ? 2.2 : 1.2,
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Image.asset(
                            card.assetPath,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                Center(child: Text(card.labelAr)),
                          ),
                        ),
                        Text(
                          card.labelAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSmall.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );

      case Subscale1InteractionKind.fourCardSoundMatch:
        final selected = response?.selectedChoice;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'الصورة التي أشار إليها الطفل:',
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: item.cardOptions.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.25,
              ),
              itemBuilder: (context, idx) {
                final card = item.cardOptions[idx];
                final isSelected = selected == card.id;
                return InkWell(
                  onTap: () => onSelectChoice(card.id),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: ShapeDecoration(
                      color: isSelected
                          ? AppColors.primarySoft
                          : AppColors.surface,
                      shape: YasserShapes.squircle(
                        14,
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.borderSoft,
                          width: isSelected ? 2.2 : 1.2,
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Image.asset(
                            card.assetPath,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                Center(child: Text(card.labelAr)),
                          ),
                        ),
                        Text(
                          card.labelAr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelSmall.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        );

      case Subscale1InteractionKind.shipInsideWordProbe:
        final selected = response?.selectedChoice ?? '';
        return Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                item.primaryAssetPath,
                height: 180,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  height: 140,
                  alignment: Alignment.center,
                  child: const Text('باخرة / سفينة'),
                ),
              ),
            ),
            SizedBox(height: 10.h),
            Text(
              'التسمية المعتمدة حسب نطق الطفل واستجابته لوجود الصوت داخل الكلمة:',
              style: AppTextStyles.labelMedium.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final opt in const [
                  ('ship_baakhira_yes', 'باخرة — نعم (/خ/ في الكلمة)'),
                  ('ship_safeena_yes', 'سفينة — نعم (/ف/ في الكلمة)'),
                  ('ship_no', 'لا يوجد / إجابة غير دالة'),
                ])
                  ChoiceChip(
                    label: Text(opt.$2),
                    selected: selected == opt.$1,
                    onSelected: (_) => onSelectChoice(opt.$1),
                  ),
              ],
            ),
          ],
        );
    }
  }
}

class _ScoreActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ScoreActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        decoration: ShapeDecoration(
          color: selected ? color.withValues(alpha: 0.16) : AppColors.surface,
          shape: YasserShapes.squircle(
            14,
            side: BorderSide(
              color: selected ? color : AppColors.borderSoft,
              width: selected ? 2.0 : 1.2,
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.labelSmall.copyWith(
                  color: selected ? color : AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemStatusPill extends StatelessWidget {
  final int indexInDim;
  final Subscale1ItemSpec item;
  final SubscaleItemResponse? response;
  final bool selected;
  final VoidCallback onTap;

  const _ItemStatusPill({
    required this.indexInDim,
    required this.item,
    required this.response,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String statusText;
    final Color color;
    if (response?.isTechnicalRetry == true) {
      statusText = 'إعادة';
      color = AppColors.secondaryDeep;
    } else if (response?.examinerScore == 1) {
      statusText = '١';
      color = AppColors.success;
    } else if (response?.examinerScore == 0) {
      statusText = '٠';
      color = AppColors.error;
    } else {
      statusText = 'معلق';
      color = AppColors.textSecondary;
    }

    return ActionChip(
      side: BorderSide(
        color: selected ? AppColors.primary : color.withValues(alpha: 0.4),
        width: selected ? 2.2 : 1.2,
      ),
      backgroundColor: color.withValues(alpha: 0.10),
      label: Text('$indexInDim ($statusText)'),
      onPressed: onTap,
    );
  }
}

class _SummaryStep extends StatelessWidget {
  final Subscale1State state;
  final VoidCallback onReviewItems;
  final VoidCallback onDone;

  const _SummaryStep({
    required this.state,
    required this.onReviewItems,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final summary = state.summary;
    final conv = summary.conversionLookup;

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          YasserSurfaceCard(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ملخص نتائج المقياس الفرعي الأول',
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  summary.isComplete
                      ? 'اكتمل تأكيد جميع البنود الـ ١٨ المحسوبة.'
                      : 'تنبيه: ما زال هناك ${summary.pendingCount} بند معلق و ${summary.technicalRetryCount} إعادة تقنية — الدرجة الكلية والتحويلات تُعتمد فقط عند اكتمال الـ ١٨ بندًا.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: summary.isComplete
                        ? AppColors.success
                        : AppColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 12.h),
                for (final dim in Subscale1DimensionId.values)
                  Padding(
                    padding: EdgeInsets.only(bottom: 8.h),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            dim.displayHeading,
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${summary.dimensionRawScores[dim] ?? 0} / ${dim.maxScore}',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: AppColors.primaryDeep,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'الدرجة الخام الكلية للمقياس الفرعي الأول',
                        style: AppTextStyles.titleSmall.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      summary.isComplete
                          ? '${summary.totalRawScore} / 18'
                          : 'غير مكتمل (${summary.totalRawScore} مبدئي)',
                      style: AppTextStyles.titleMedium.copyWith(
                        color: AppColors.primaryDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          YasserSurfaceCard(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'تحويلات جدول (18) — العمود (1) (ص54)',
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8.h),
                if (conv == null)
                  Text(
                    'تظهر الرتبة المئينية والدرجة التائية والموزونة بعد استكمال تأكيد جميع البنود الـ ١٨.',
                    style: AppTextStyles.bodySmall,
                  )
                else ...[
                  Text('الرتبة المئينية: ${conv.percentileLabel}'),
                  Text('الدرجة التائية: ${conv.tScoreLabel}'),
                  Text('الدرجة الموزونة: ${conv.weightedScoreLabel}'),
                  if (conv.caveatAr != null) ...[
                    SizedBox(height: 6.h),
                    Text(
                      conv.caveatAr!,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.secondaryDeep,
                      ),
                    ),
                  ],
                ],
                SizedBox(height: 10.h),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    Subscale1Scoring.table18SourceCaveat,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),
          SecondaryButton(
            label: 'مراجعة وتعديل أي بند',
            icon: const Icon(Icons.edit_note_rounded),
            onPressed: onReviewItems,
          ),
          SizedBox(height: 10.h),
          PrimaryButton(
            label: 'العودة لملف الحالة',
            icon: const Icon(Icons.check_rounded),
            onPressed: onDone,
          ),
        ],
      ),
    );
  }
}
