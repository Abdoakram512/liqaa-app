import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/dependency_injection/service_locator.dart';
import '../../../../core/animation/yasser/yasser_animation_state.dart';
import '../../../../core/audio/yasser_audio_coordinator.dart';
import '../../../../core/audio/yasser_encouragement_pool.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/yasser_design_tokens.dart';
import '../../../../core/widgets/phonological_background.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/yasser_buttons.dart';
import '../../../../core/widgets/yasser_character.dart';
import '../../../../core/widgets/yasser_speech_bubble.dart';
import '../../../../core/widgets/yasser_surface_card.dart';
import '../../../pronunciation_game/models/yasser_prompt.dart';
import '../../../specialist/data/models/specialist_models.dart';
import '../../data/subscale1_catalog.dart';
import '../../data/subscale1_scoring.dart';
import '../cubits/subscale1_cubit.dart';

enum _AudioPlaybackUiState { idle, loading, playing, error }

/// Interactive 4-stage Clinical & Child-Friendly Runner for Subscale 1:
/// «تعرف الكلمة وتمييز الأصوات» (`2` unscored training cards + `18` scored tasks
/// separated into Stage A, Stage B, Stage C, and Stage D).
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

class _Subscale1AssessmentViewState extends State<Subscale1AssessmentView>
    with WidgetsBindingObserver {
  final TextEditingController _noteController = TextEditingController();
  String? _syncedNoteItemId;
  _AudioPlaybackUiState _playbackState = _AudioPlaybackUiState.idle;
  String? _playbackError;
  Subscale1Cubit? _cachedCubit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cachedCubit ??= context.read<Subscale1Cubit>();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _stopInstructionAudio();
      _cachedCubit?.cancelInteractiveRecordingIfActive();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (sl.isRegistered<YasserAudioCoordinator>()) {
      sl<YasserAudioCoordinator>().stopVoice();
    }
    _cachedCubit?.cancelInteractiveRecordingIfActive();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _stopInstructionAudio() async {
    if (sl.isRegistered<YasserAudioCoordinator>()) {
      await sl<YasserAudioCoordinator>().stopVoice();
    }
    if (mounted && _playbackState != _AudioPlaybackUiState.idle) {
      setState(() => _playbackState = _AudioPlaybackUiState.idle);
    }
  }

  Future<void> _playNonScoredInstruction({
    required String scriptId,
    required String fallbackAr,
  }) async {
    if (!sl.isRegistered<YasserAudioCoordinator>()) {
      if (mounted) {
        setState(() {
          _playbackState = _AudioPlaybackUiState.error;
          _playbackError = 'مشغل الصوت غير مسجل حاليًا.';
        });
      }
      return;
    }

    setState(() {
      _playbackState = _AudioPlaybackUiState.loading;
      _playbackError = null;
    });

    try {
      final coordinator = sl<YasserAudioCoordinator>();
      await coordinator.stopVoice();
      if (!mounted) return;
      setState(() => _playbackState = _AudioPlaybackUiState.playing);
      await coordinator.playLineOrFallback(
        scriptId: scriptId,
        arabicText: fallbackAr,
      );
      if (mounted) {
        setState(() => _playbackState = _AudioPlaybackUiState.idle);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _playbackState = _AudioPlaybackUiState.error;
          _playbackError = 'تعذّر تشغيل الصوت ($e)';
        });
      }
    }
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
                      'خريطة المراحل والبنود',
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
                      'بطاقات التدريب التمهيدي — المرحلة أ (غير محسوبة)',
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${dim.displayHeading} (${dim.maxScore} درجات)',
                              style: AppTextStyles.labelLarge.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              cubit.enterStage(dim);
                            },
                            child: const Text('مقدمة المرحلة'),
                          ),
                        ],
                      ),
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
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'خريطة المراحل الأربع',
                      icon: const Icon(Icons.layers_outlined),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        cubit.openStageHub();
                      },
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: PrimaryButton(
                      label: 'الملخص النهائي',
                      icon: const Icon(Icons.summarize_outlined),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        cubit.openSummary();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openExaminerDetailsSheet(
    BuildContext context,
    Subscale1ItemSpec item,
    SubscaleItemResponse? response,
  ) {
    final cubit = context.read<Subscale1Cubit>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: ShapeDecoration(
              color: AppColors.background,
              shape: YasserShapes.squircle(AppSpacing.radiusXL),
            ),
            padding: EdgeInsets.fromLTRB(18.w, 16.h, 18.w, 22.h),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'تعليمات الأخصائي وملاحظاته',
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    '${item.dimension.displayHeading} • ${item.sourcePageNote}',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: ShapeDecoration(
                      color: AppColors.surface,
                      shape: YasserShapes.squircle(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'إجراء العرض للأخصائي:',
                          style: AppTextStyles.labelMedium.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDeep,
                          ),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          item.examinerPromptAr,
                          style: AppTextStyles.bodyMedium,
                        ),
                        if (item.sourceCaveatAr != null) ...[
                          SizedBox(height: 8.h),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.warningSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              item.sourceCaveatAr!,
                              style: AppTextStyles.bodySmall,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),
                  TextField(
                    controller: _noteController,
                    maxLines: 3,
                    onChanged: cubit.setItemNotes,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظة الأخصائي على استجابة الطفل (اختياري)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  PrimaryButton(
                    label: 'حفظ وإغلاق',
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  (String, String) _stageIntroCueFor(Subscale1DimensionId dim) {
    return switch (dim) {
      Subscale1DimensionId.attentionToWords => (
        's1_intro_friendly',
        'ركز معايا، هنبص على صور جميلة ونسمع صوت كل صورة سوا.',
      ),
      Subscale1DimensionId.soundDiscrimination => (
        's1_stage_b_intro',
        'في اللعبة دي هنختار صورتين مع بعض، ركز مع الأخصائي كويس!',
      ),
      Subscale1DimensionId.soundRecall => (
        's1_stage_c_intro',
        'دلوقتي هنسمع الصوت كويس ونختار الصورة الصح سوا!',
      ),
      Subscale1DimensionId.figureGround => (
        's1_stage_d_intro',
        'وصلنا لآخر مرحلة! اسمع الصوت المطلوب وركز فيه كويس!',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<Subscale1Cubit, Subscale1State>(
      listenWhen: (prev, curr) =>
          prev.phase != curr.phase ||
          prev.activeDimension != curr.activeDimension,
      listener: (context, state) {
        if (!sl.isRegistered<YasserAudioCoordinator>()) return;
        final coordinator = sl<YasserAudioCoordinator>();
        if (state.phase == Subscale1Phase.stageIntro) {
          final (scriptId, textAr) = _stageIntroCueFor(state.activeDimension);
          coordinator.playLineOrFallback(
            scriptId: scriptId,
            arabicText: textAr,
          );
        } else if (state.phase == Subscale1Phase.scored &&
            state.scoredIndex == 0) {
          coordinator.playLineOrFallback(
            scriptId: 's1_training_to_scored',
            arabicText:
                'شاطر جدًا في التدريب! دلوقتي جاهز نكمل بقية الصور بنفس الحماس؟',
          );
        } else if (state.phase == Subscale1Phase.stageResult) {
          coordinator.playLineOrFallback(
            scriptId: 's1_stage_complete_praise',
            arabicText:
                'يا سلام عليك! خلصت المرحلة دي بنجاح، جاهز للمرحلة الجاية؟',
          );
        } else if (state.phase == Subscale1Phase.summary &&
            state.summary.isComplete) {
          coordinator.playLineOrFallback(
            scriptId: 's1_completion_praise',
            arabicText:
                'إيه الشطارة دي كلها! خلصت رحلتنا النهاردة بنشاط وتركيز هايل.',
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
                  tooltip: 'مراحل المقياس الفرعي',
                  onPressed: () =>
                      context.read<Subscale1Cubit>().openStageHub(),
                  icon: const Icon(Icons.layers_outlined),
                ),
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
                        Subscale1Phase.stageHub => _StageHubStep(state: state),
                        Subscale1Phase.stageIntro => _StageIntroStep(
                          state: state,
                          playbackState: _playbackState,
                          playbackError: _playbackError,
                          onPlayCue: () {
                            final (scriptId, textAr) = _stageIntroCueFor(
                              state.activeDimension,
                            );
                            _playNonScoredInstruction(
                              scriptId: scriptId,
                              fallbackAr: textAr,
                            );
                          },
                          onStopCue: _stopInstructionAudio,
                        ),
                        Subscale1Phase.training ||
                        Subscale1Phase.scored => _InteractiveStageTaskStep(
                          state: state,
                          onOpenExaminerSheet: (item, resp) =>
                              _openExaminerDetailsSheet(context, item, resp),
                        ),
                        Subscale1Phase.stageResult => _StageResultStep(
                          state: state,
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
                  state.phase == Subscale1Phase.stageHub
                      ? 'المراحل الأربع للمقياس • المؤكد: ${summary.confirmedScoredCount} / 18'
                      : '${state.activeDimension.displayHeading} • المؤكد: ${summary.confirmedScoredCount} / 18',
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
              minHeight: 6,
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
              'خطوة سريعة للأخصائي قبل فتح مراحل المقياس الأربع؛ لا تدخل في الدرجة ويمكن تخطيها مباشرة.',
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
              label: 'الانتقال إلى مراحل المقياس الأربع',
              icon: const Icon(Icons.layers_rounded),
              onPressed: widget.onStartTraining,
            ),
            SizedBox(height: 8.h),
            SecondaryButton(
              label: 'تخطي التهيئة وبدء المراحل',
              onPressed: widget.onSkip,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows Subscale 1's four independent assessment dimensions as structured stages.
class _StageHubStep extends StatelessWidget {
  final Subscale1State state;

  const _StageHubStep({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<Subscale1Cubit>();
    final summary = state.summary;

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
                  'مراحل المقياس الفرعي الأول',
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  'تعرف الكلمة وتمييز الأصوات — أربعة أبعاد منفصلة (الحد الأقصى ١٨ درجة، والتدريب التمهيدي غير محسوب).',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          for (int i = 0; i < Subscale1DimensionId.values.length; i++) ...[
            _DimensionStageCard(
              index: i + 1,
              dimension: Subscale1DimensionId.values[i],
              isActive:
                  Subscale1DimensionId.values[i] == state.activeDimension &&
                  !state.isDimensionCompleted(Subscale1DimensionId.values[i]),
              isCompleted: state.isDimensionCompleted(
                Subscale1DimensionId.values[i],
              ),
              confirmedCount: state.dimensionConfirmedCount(
                Subscale1DimensionId.values[i],
              ),
              earnedScore:
                  summary.dimensionRawScores[Subscale1DimensionId.values[i]] ??
                  0,
              onOpen: () => cubit.enterStage(Subscale1DimensionId.values[i]),
            ),
            SizedBox(height: 10.h),
          ],
          if (summary.confirmedScoredCount > 0) ...[
            SizedBox(height: 4.h),
            SecondaryButton(
              label: summary.isComplete
                  ? 'عرض النتيجة النهائية للمقياس الفرعي ١'
                  : 'عرض التقدم الحالي (${summary.confirmedScoredCount}/18)',
              icon: const Icon(Icons.assessment_outlined),
              onPressed: cubit.openSummary,
            ),
          ],
        ],
      ),
    );
  }
}

class _DimensionStageCard extends StatelessWidget {
  final int index;
  final Subscale1DimensionId dimension;
  final bool isActive;
  final bool isCompleted;
  final int confirmedCount;
  final int earnedScore;
  final VoidCallback onOpen;

  const _DimensionStageCard({
    required this.index,
    required this.dimension,
    required this.isActive,
    required this.isCompleted,
    required this.confirmedCount,
    required this.earnedScore,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final Color statusColor = isCompleted
        ? AppColors.success
        : (isActive ? AppColors.primaryDeep : AppColors.secondaryDeep);
    final String statusLabel = isCompleted
        ? 'مكتمل'
        : (isActive
              ? 'نشط حاليًا'
              : (confirmedCount > 0 ? 'قيد التقدم' : 'مرحلة مستقلة'));

    return YasserSurfaceCard(
      borderColor: isActive
          ? AppColors.primary
          : (isCompleted ? AppColors.success : AppColors.borderSoft),
      padding: EdgeInsets.all(14.w),
      onTap: onOpen,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: ShapeDecoration(
              color: statusColor.withValues(alpha: 0.14),
              shape: YasserShapes.squircle(14),
            ),
            alignment: Alignment.center,
            child: Text(
              dimension.arabicPrefix,
              style: AppTextStyles.titleMedium.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w900,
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
                        dimension.titleAr,
                        style: AppTextStyles.titleSmall.copyWith(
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
                        color: statusColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        statusLabel,
                        style: AppTextStyles.labelSmall.copyWith(
                          color: statusColor,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  dimension == Subscale1DimensionId.attentionToWords
                      ? 'بطاقتا تدريب (غير محسوبتين) + ٤ مهام • الدرجة: $earnedScore / ${dimension.maxScore}'
                      : '${dimension.maxScore} مهام • المؤكد: $confirmedCount من ${dimension.maxScore} • الدرجة: $earnedScore / ${dimension.maxScore}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_left_rounded,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _StageIntroStep extends StatelessWidget {
  final Subscale1State state;
  final _AudioPlaybackUiState playbackState;
  final String? playbackError;
  final VoidCallback onPlayCue;
  final VoidCallback onStopCue;

  const _StageIntroStep({
    required this.state,
    required this.playbackState,
    required this.playbackError,
    required this.onPlayCue,
    required this.onStopCue,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<Subscale1Cubit>();
    final dim = state.activeDimension;
    final hasTraining = dim == Subscale1DimensionId.attentionToWords;

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          YasserSurfaceCard(
            padding: EdgeInsets.all(18.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'مقدمة المرحلة (${dim.arabicPrefix}) • ${dim.maxScore} درجات',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.primaryDeep,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                Text(
                  dim.displayHeading,
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  dim.instructionAr,
                  style: AppTextStyles.bodyMedium.copyWith(height: 1.5),
                ),
                if (hasTraining) ...[
                  SizedBox(height: 10.h),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.secondarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'تبدأ هذه المرحلة ببطاقتي تدريب تمهيديتين (كاب، بيض) للتأكد من فهم الطفل، ولا تُحسبان في الدرجة النهائية إطلاقًا.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.secondaryDeep,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                SizedBox(height: 12.h),
                // Non-scored friendly orientation audio only (never target test words)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.volume_up_rounded,
                        color: AppColors.primaryDeep,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          playbackState == _AudioPlaybackUiState.playing
                              ? 'جارٍ تشغيل الترحيب التمهيدي غير المحسوب...'
                              : 'ترحيب ياسر التمهيدي (غير محسوب — بدون كشف كلمات)',
                          style: AppTextStyles.labelSmall.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (playbackState == _AudioPlaybackUiState.playing)
                        TextButton(
                          onPressed: onStopCue,
                          child: const Text('إيقاف'),
                        )
                      else
                        TextButton(
                          onPressed:
                              playbackState == _AudioPlaybackUiState.loading
                              ? null
                              : onPlayCue,
                          child: const Text('تشغيل'),
                        ),
                    ],
                  ),
                ),
                if (playbackError != null) ...[
                  SizedBox(height: 6.h),
                  Text(
                    playbackError!,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: 14.h),
          PrimaryButton(
            label: hasTraining
                ? 'ابدأ التدريب التمهيدي (بطاقتان)'
                : 'ابدأ مهام المرحلة (${dim.maxScore} مهام)',
            icon: const Icon(Icons.play_arrow_rounded),
            onPressed: () => cubit.beginStageTasks(),
          ),
          if (hasTraining && state.trainingCompleted) ...[
            SizedBox(height: 8.h),
            SecondaryButton(
              label: 'الانتقال مباشرة للمهام المحسوبة (٤ صور)',
              onPressed: () => cubit.beginStageTasks(skipTrainingIfDone: true),
            ),
          ],
          SizedBox(height: 8.h),
          TextButton.icon(
            onPressed: cubit.openStageHub,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('العودة لقائمة المراحل الأربع'),
          ),
        ],
      ),
    );
  }
}

class _InteractiveStageTaskStep extends StatelessWidget {
  final Subscale1State state;
  final void Function(Subscale1ItemSpec item, SubscaleItemResponse? response)
  onOpenExaminerSheet;

  const _InteractiveStageTaskStep({
    required this.state,
    required this.onOpenExaminerSheet,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<Subscale1Cubit>();
    final item = state.currentItem;
    final response = state.responseFor(item.itemId);
    final isTraining = item.isTraining;
    final dimItems = Subscale1Catalog.itemsForDimension(item.dimension);

    return Column(
      children: [
        // 1. Scrollable Calm Child-Facing Canvas (ZERO target word spoilers!)
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Concise Child-Safe Prompt Header
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 10.h,
                  ),
                  decoration: ShapeDecoration(
                    color: AppColors.surface,
                    shape: YasserShapes.squircle(
                      16,
                      side: BorderSide(color: AppColors.borderSoft),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isTraining
                                  ? AppColors.secondarySoft
                                  : AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              isTraining
                                  ? 'تدريب غير محسوب (${state.trainingIndex + 1}/2)'
                                  : '${item.dimension.displayHeading} • بند ${item.orderInDimension} من ${dimItems.length}',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: isTraining
                                    ? AppColors.secondaryDeep
                                    : AppColors.primaryDeep,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () =>
                                onOpenExaminerSheet(item, response),
                            icon: const Icon(
                              Icons.info_outline_rounded,
                              size: 16,
                            ),
                            label: const Text('تعليمات وملاحظة'),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        _childSafePromptHeading(item),
                        style: AppTextStyles.titleMedium.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 10.h),
                YasserSurfaceCard(
                  padding: EdgeInsets.all(14.w),
                  child: _ChildStimulusCanvas(
                    item: item,
                    response: response,
                    onSelectChoice: cubit.setSelectedChoice,
                    disableAudioPlayback:
                        state.isRecordingAudio || state.isObservingAudio,
                  ),
                ),
                SizedBox(height: 10.h),
                _YasserAssessmentCompanionRow(
                  item: item,
                  state: state,
                  response: response,
                ),
              ],
            ),
          ),
        ),

        // 2. Visually Separated Dedicated Examiner Dock
        _ExaminerControlDock(state: state, item: item, response: response),
      ],
    );
  }

  /// Never leaks the answer word on Stage A or training cards!
  String _childSafePromptHeading(Subscale1ItemSpec item) {
    if (item.isTraining) {
      return 'تدريب تمهيدي: انظر إلى الصورة وتعرّف عليها';
    }
    switch (item.interactionKind) {
      case Subscale1InteractionKind.pictureNaming:
        return 'تعرّف على ما في الصورة وانطق الكلمة الدالة عليها';
      case Subscale1InteractionKind.eightCardPairSelection:
        return item.stimulusLabelAr;
      case Subscale1InteractionKind.fourCardSoundMatch:
        return item.stimulusLabelAr;
      case Subscale1InteractionKind.shipInsideWordProbe:
        return item.stimulusLabelAr;
      case Subscale1InteractionKind.figureGroundIsolation:
        return 'عيّن الصوت المطلوب وعزله عن باقي أصوات الكلمة';
    }
  }
}

/// Interactive, strictly spoiler-free Yasser companion strip inspired by the
/// core pronunciation stage — keeps Yasser expressive alongside the task card
/// without ever revealing answer words in Stage A/B or scored items.
class _YasserAssessmentCompanionRow extends StatefulWidget {
  final Subscale1ItemSpec item;
  final Subscale1State state;
  final SubscaleItemResponse? response;

  const _YasserAssessmentCompanionRow({
    required this.item,
    required this.state,
    required this.response,
  });

  @override
  State<_YasserAssessmentCompanionRow> createState() =>
      _YasserAssessmentCompanionRowState();
}

class _YasserAssessmentCompanionRowState
    extends State<_YasserAssessmentCompanionRow> {
  String? _tapOverrideLine;
  YasserAnimationState? _tapOverridePose;

  @override
  void didUpdateWidget(covariant _YasserAssessmentCompanionRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.itemId != widget.item.itemId ||
        widget.state.isRecordingAudio != oldWidget.state.isRecordingAudio ||
        widget.response?.examinerScore != oldWidget.response?.examinerScore) {
      _tapOverrideLine = null;
      _tapOverridePose = null;
    }
  }

  void _handleTapYasser() {
    if (widget.state.isRecordingAudio || widget.state.isObservingAudio) return;
    final reaction = YasserEncouragementPool.instance.nextTapReaction();
    setState(() {
      _tapOverrideLine = reaction.arabicText;
      _tapOverridePose = reaction.pose;
    });
    if (sl.isRegistered<YasserAudioCoordinator>()) {
      sl<YasserAudioCoordinator>().playLineOrFallback(
        scriptId: reaction.scriptId,
        arabicText: reaction.arabicText,
      );
    }
  }

  YasserAnimationState get _pose {
    if (widget.state.isRecordingAudio) return YasserAnimationState.listening;
    if (widget.state.isObservingAudio) return YasserAnimationState.thinking;
    if (_tapOverridePose != null) return _tapOverridePose!;
    if (widget.response?.examinerScore == 1 &&
        widget.response?.isTechnicalRetry != true) {
      return YasserAnimationState.celebrating;
    }
    return YasserAnimationState.encouraging;
  }

  String get _spoilerFreeLine {
    if (widget.state.isRecordingAudio) {
      return 'أنا سامعك كويس.. اتكلم براحتك وبصوت واضح!';
    }
    if (widget.state.isObservingAudio) {
      return 'ثانية واحدة.. بنسمع صوتك الجميل!';
    }
    if (_tapOverrideLine != null) {
      return _tapOverrideLine!;
    }
    if (widget.response?.examinerScore == 1 &&
        widget.response?.isTechnicalRetry != true) {
      const praiseVariants = [
        'يا سلام عليك! كمّل بنفس التركيز الجميل!',
        'إيه الشطارة دي! شغلك رائع ومرتب!',
        'هايل جداً! مبسوط بتركيزك النهاردة!',
        'الله ينوّر عليك! خطوة جميلة قوي!',
      ];
      return praiseVariants[widget.item.itemId.hashCode.abs() %
          praiseVariants.length];
    }
    if (widget.item.isTraining) {
      return 'أهلاً بيك! بص على الصورة كويس وقولي شايف إيه!';
    }
    return switch (widget.item.dimension) {
      Subscale1DimensionId.attentionToWords =>
        'بص على الصورة كويس.. وقولي دي صورة إيه!',
      Subscale1DimensionId.soundDiscrimination =>
        'ركّز كويس! اختار الصورتين اللي طلبهم الأخصائي سوا!',
      Subscale1DimensionId.soundRecall =>
        'اسمع الصوت كويس عشان تختار الصورة الصح!',
      Subscale1DimensionId.figureGround =>
        'ركّز في الصوت المطلوب واسمع الأخصائي بهدوء!',
    };
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = widget.state.isRecordingAudio
        ? AppColors.accentCoral
        : (widget.response?.examinerScore == 1 &&
                  widget.response?.isTechnicalRetry != true
              ? AppColors.success
              : AppColors.primary);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        YasserCharacter(
          state: _pose,
          width: 72.w.clamp(62.0, 82.0),
          height: 98.h.clamp(84.0, 112.0),
          enableTapReaction: !widget.state.isRecordingAudio,
          onTap: _handleTapYasser,
          showShadow: true,
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: YasserSpeechBubble(
            tailDirection: SpeechBubbleTailDirection.start,
            borderColor: accent.withValues(alpha: 0.35),
            lipColor: accent.withValues(alpha: 0.25),
            padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 10.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ياسر',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.primaryDeep,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 2.h),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    _spoilerFreeLine,
                    key: ValueKey(_spoilerFreeLine),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

void _playSubscaleAudioClip({
  required String scriptId,
  required String fallbackLabel,
}) {
  if (!sl.isRegistered<YasserAudioCoordinator>()) return;
  sl<YasserAudioCoordinator>().playLineOrFallback(
    scriptId: scriptId,
    arabicText: fallbackLabel,
  );
}

class _ChildStimulusCanvas extends StatelessWidget {
  final Subscale1ItemSpec item;
  final SubscaleItemResponse? response;
  final Future<void> Function(String? choice) onSelectChoice;
  final bool disableAudioPlayback;

  const _ChildStimulusCanvas({
    required this.item,
    required this.response,
    required this.onSelectChoice,
    this.disableAudioPlayback = false,
  });

  @override
  Widget build(BuildContext context) {
    switch (item.interactionKind) {
      case Subscale1InteractionKind.pictureNaming:
      case Subscale1InteractionKind.figureGroundIsolation:
        final phonemeScriptId = item.targetPhonemeDisplay != null
            ? YasserPrompt.scriptIdForPhoneme(item.targetPhonemeDisplay!)
            : null;
        return Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.asset(
                item.primaryAssetPath,
                height: 220,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  height: 180,
                  alignment: Alignment.center,
                  color: AppColors.surfaceVariant,
                  child: const Icon(
                    Icons.image_not_supported_outlined,
                    size: 40,
                  ),
                ),
              ),
            ),
            if (item.interactionKind ==
                    Subscale1InteractionKind.figureGroundIsolation &&
                item.targetPhonemeDisplay != null) ...[
              SizedBox(height: 8.h),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: (disableAudioPlayback || phonemeScriptId == null)
                    ? null
                    : () => _playSubscaleAudioClip(
                        scriptId: phonemeScriptId,
                        fallbackLabel: item.targetPhonemeDisplay!,
                      ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (phonemeScriptId != null) ...[
                        const Icon(
                          Icons.volume_up_rounded,
                          size: 16,
                          color: AppColors.secondaryDeep,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          item.fixedProjectMapping
                              ? 'الصوت المقترح من الأخصائي: ${item.targetPhonemeDisplay}'
                              : 'الصوت المطلوب عزله: ${item.targetPhonemeDisplay}',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.secondaryDeep,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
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
              'اختر صورتين (${selectedIds.length} من 2):',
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
                childAspectRatio: 1.28,
              ),
              itemBuilder: (context, idx) {
                final card = item.cardOptions[idx];
                final isSelected = selectedIds.contains(card.id);
                final cardScriptId = YasserPrompt.bundledWordScriptIds[card.id];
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
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        if (cardScriptId != null)
                          Positioned(
                            top: 0,
                            left: 0,
                            child: _MiniCardAudioButton(
                              tooltip: 'استماع لكلمة ${card.labelAr}',
                              onTap: disableAudioPlayback
                                  ? null
                                  : () => _playSubscaleAudioClip(
                                      scriptId: cardScriptId,
                                      fallbackLabel: card.labelAr,
                                    ),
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
        final phonemeScriptId = item.targetPhonemeDisplay != null
            ? YasserPrompt.scriptIdForPhoneme(item.targetPhonemeDisplay!)
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'الصورة التي اختارها الطفل:',
                  style: AppTextStyles.labelMedium.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (phonemeScriptId != null &&
                    item.targetPhonemeDisplay != null)
                  ActionChip(
                    avatar: const Icon(
                      Icons.volume_up_rounded,
                      size: 16,
                      color: AppColors.primaryDeep,
                    ),
                    backgroundColor: AppColors.primarySoft,
                    label: Text(
                      'سماع صوت ${item.targetPhonemeDisplay}',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.primaryDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed: disableAudioPlayback
                        ? null
                        : () => _playSubscaleAudioClip(
                            scriptId: phonemeScriptId,
                            fallbackLabel: item.targetPhonemeDisplay!,
                          ),
                  ),
              ],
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
                final cardScriptId = YasserPrompt.bundledWordScriptIds[card.id];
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
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.labelSmall.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        if (cardScriptId != null)
                          Positioned(
                            top: 0,
                            left: 0,
                            child: _MiniCardAudioButton(
                              tooltip: 'استماع لكلمة ${card.labelAr}',
                              onTap: disableAudioPlayback
                                  ? null
                                  : () => _playSubscaleAudioClip(
                                      scriptId: cardScriptId,
                                      fallbackLabel: card.labelAr,
                                    ),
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
                height: 185,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  height: 150,
                  alignment: Alignment.center,
                  child: const Text('باخرة / سفينة'),
                ),
              ),
            ),
            SizedBox(height: 8.h),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                for (final clip in const [
                  ('s1w_ship', 'كلمة باخرة'),
                  ('ph_kh', 'صوت /خ/'),
                  ('s1w_safeena', 'كلمة سفينة'),
                  ('ph_f', 'صوت /ف/'),
                ])
                  ActionChip(
                    avatar: const Icon(
                      Icons.volume_up_rounded,
                      size: 15,
                      color: AppColors.primaryDeep,
                    ),
                    backgroundColor: AppColors.primarySoft,
                    label: Text(
                      clip.$2,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.primaryDeep,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed: disableAudioPlayback
                        ? null
                        : () => _playSubscaleAudioClip(
                            scriptId: clip.$1,
                            fallbackLabel: clip.$2,
                          ),
                  ),
              ],
            ),
            SizedBox(height: 10.h),
            Text(
              'تسجيل استجابة الطفل حسب الكلمة التي نطقها (داخل الكلمة):',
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

class _MiniCardAudioButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback? onTap;

  const _MiniCardAudioButton({required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.primarySoft.withValues(alpha: 0.92),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const Padding(
            padding: EdgeInsets.all(5),
            child: Icon(
              Icons.volume_up_rounded,
              size: 15,
              color: AppColors.primaryDeep,
            ),
          ),
        ),
      ),
    );
  }
}

class _ExaminerControlDock extends StatelessWidget {
  final Subscale1State state;
  final Subscale1ItemSpec item;
  final SubscaleItemResponse? response;

  const _ExaminerControlDock({
    required this.state,
    required this.item,
    required this.response,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<Subscale1Cubit>();
    final isTraining = item.isTraining;
    final dimItems = Subscale1Catalog.itemsForDimension(item.dimension);
    final isLastInDim = !isTraining && item.orderInDimension == dimItems.length;
    final itemWordScriptId = YasserPrompt.bundledWordScriptIds[item.itemId];
    final itemPhonemeScriptId = item.targetPhonemeDisplay != null
        ? YasserPrompt.scriptIdForPhoneme(item.targetPhonemeDisplay!)
        : null;
    final disablePlayback = state.isRecordingAudio || state.isObservingAudio;
    final hasAiOutput =
        response?.aiEvaluatedScore != null ||
        (response?.aiRationaleAr ?? '').isNotEmpty ||
        (response?.acousticSummary ?? '').isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.borderSoft)),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowWarm,
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 12.h),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Specialist reference & audio playback bar (kept out of Stage A child canvas)
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isTraining
                      ? 'تدريب تمهيدي (بدون درجة)'
                      : 'لوحة الأخصائي (المراجعة والاعتماد)',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.primaryDeep,
                    fontWeight: FontWeight.w800,
                    fontSize: 10.5,
                  ),
                ),
              ),
              Text(
                item.referenceTargetLabel != null
                    ? 'مرجع: ${item.referenceTargetLabel}'
                    : 'بدون مفتاح إجابة حصري',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (itemWordScriptId != null)
                _DockAudioChip(
                  label: 'سماع الكلمة',
                  onTap: disablePlayback
                      ? null
                      : () => _playSubscaleAudioClip(
                          scriptId: itemWordScriptId,
                          fallbackLabel:
                              item.referenceTargetLabel ?? item.stimulusLabelAr,
                        ),
                ),
              if (itemPhonemeScriptId != null &&
                  item.targetPhonemeDisplay != null)
                _DockAudioChip(
                  label: 'صوت ${item.targetPhonemeDisplay}',
                  onTap: disablePlayback
                      ? null
                      : () => _playSubscaleAudioClip(
                          scriptId: itemPhonemeScriptId,
                          fallbackLabel: item.targetPhonemeDisplay!,
                        ),
                ),
              if (item.fixedProjectMapping)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'تعيين مشروع ثابت',
                    style: AppTextStyles.labelSmall.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),

          if (!isTraining) ...[
            SizedBox(height: 8.h),
            Row(
              children: [
                Expanded(
                  flex: 3,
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
                SizedBox(width: 6.w),
                Expanded(
                  flex: 5,
                  child: _ScoreActionButton(
                    label: 'خطأ / لا إجابة (0)',
                    icon: Icons.cancel_outlined,
                    color: AppColors.error,
                    selected:
                        response?.isTechnicalRetry != true &&
                        response?.examinerScore == 0,
                    onTap: () => cubit.setExaminerScore(0),
                  ),
                ),
                SizedBox(width: 6.w),
                Expanded(
                  flex: 3,
                  child: _CompactRetryButton(
                    selected: response?.isTechnicalRetry == true,
                    onTap: cubit.markTechnicalRetry,
                  ),
                ),
              ],
            ),
          ],

          SizedBox(height: 8.h),
          // Designated child voice recording & primary AI evaluation control
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
            decoration: ShapeDecoration(
              color: state.isRecordingAudio
                  ? AppColors.accentCoralSoft.withValues(alpha: 0.55)
                  : AppColors.background,
              shape: YasserShapes.squircle(
                16,
                side: BorderSide(
                  color: state.isRecordingAudio
                      ? AppColors.accentCoral.withValues(alpha: 0.45)
                      : AppColors.primary.withValues(alpha: 0.28),
                ),
              ),
            ),
            child: Row(
              children: [
                YasserRecordingButton(
                  size: 48,
                  showStatusLabel: false,
                  state: state.isRecordingAudio
                      ? RecordingOrbState.recording
                      : (state.isObservingAudio
                            ? RecordingOrbState.processing
                            : RecordingOrbState.idle),
                  statusLabel: state.isRecordingAudio
                      ? 'إيقاف التسجيل والتحليل'
                      : (state.isObservingAudio
                            ? 'جارٍ التقييم الصوتي...'
                            : 'تسجيل الصوت'),
                  onTap: state.isObservingAudio
                      ? null
                      : (state.isRecordingAudio
                            ? cubit.stopInteractiveRecordingAndAnalyze
                            : cubit.runBlindAcousticObservation),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: state.isObservingAudio
                        ? null
                        : (state.isRecordingAudio
                              ? cubit.stopInteractiveRecordingAndAnalyze
                              : cubit.runBlindAcousticObservation),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            state.isRecordingAudio
                                ? 'إيقاف التسجيل والتحليل'
                                : (state.isObservingAudio
                                      ? 'جارٍ التقييم الصوتي...'
                                      : 'تسجيل الصوت'),
                            style: AppTextStyles.labelLarge.copyWith(
                              color: state.isRecordingAudio
                                  ? AppColors.accentCoralDark
                                  : AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            state.isRecordingAudio
                                ? 'اضغط على زر الإيقاف فور انتهاء نطق الطفل'
                                : 'اضغط على المايك لتسجيل صوت الطفل',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (state.isRecordingAudio) ...[
                  SizedBox(width: 6.w),
                  OutlinedButton(
                    onPressed: cubit.cancelInteractiveRecordingIfActive,
                    child: const Text('إلغاء'),
                  ),
                ],
              ],
            ),
          ),

          if (hasAiOutput) ...[
            SizedBox(height: 6.h),
            _AiEvaluationStatusCard(response: response!),
          ],

          SizedBox(height: 8.h),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  height: 44,
                  label: 'السابق',
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  onPressed: cubit.previousStep,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: PrimaryButton(
                  height: 44,
                  label: isTraining
                      ? (state.trainingIndex == 0
                            ? 'التدريب التالي'
                            : 'بدء المهام المحسوبة')
                      : (isLastInDim ? 'نتيجة المرحلة' : 'البند التالي'),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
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

class _DockAudioChip extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _DockAudioChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.secondarySoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.volume_up_rounded,
              size: 13,
              color: AppColors.secondaryDeep,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.secondaryDeep,
                fontWeight: FontWeight.w800,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiEvaluationStatusCard extends StatelessWidget {
  final SubscaleItemResponse response;

  const _AiEvaluationStatusCard({required this.response});

  @override
  Widget build(BuildContext context) {
    final bool overridden = response.specialistOverridden;
    final int? aiScore = response.aiEvaluatedScore;
    final Color accent = overridden
        ? AppColors.secondaryDeep
        : (response.isTechnicalRetry
              ? AppColors.secondaryDeep
              : (aiScore == 1
                    ? AppColors.success
                    : (aiScore == 0
                          ? AppColors.error
                          : AppColors.primaryDeep)));

    final String headerText = overridden
        ? 'تم التعديل بواسطة الأخصائي'
        : 'اقتراح الذكاء الاصطناعي';

    final String? aiScoreLabel = aiScore == 1
        ? 'صحيح (1)'
        : (aiScore == 0 ? 'خطأ (0)' : null);
    final String? scoreBadge = response.isTechnicalRetry
        ? 'إعادة تقنية'
        : (overridden && aiScoreLabel != null
              ? 'كان الاقتراح: $aiScoreLabel'
              : aiScoreLabel);

    final String? confText = response.aiConfidence != null
        ? '${(response.aiConfidence! * 100).round()}%'
        : null;

    final String detailText = (response.aiRationaleAr ?? '').isNotEmpty
        ? response.aiRationaleAr!
        : (response.acousticSummary ?? '');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: 0.08),
        shape: YasserShapes.squircle(
          12,
          side: BorderSide(color: accent.withValues(alpha: 0.30)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                overridden
                    ? Icons.verified_user_rounded
                    : Icons.auto_awesome_rounded,
                size: 14,
                color: accent,
              ),
              Text(
                headerText,
                style: AppTextStyles.labelSmall.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (scoreBadge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    scoreBadge,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              if (confText != null)
                Text(
                  'ثقة $confText',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          if (detailText.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              detailText,
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (!overridden && aiScoreLabel != null) ...[
            const SizedBox(height: 3),
            Text(
              'الدرجة اقتراح من الذكاء الاصطناعي؛ راجعها واعتمدها أو عدّلها من أزرار التقييم.',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StageResultStep extends StatelessWidget {
  final Subscale1State state;

  const _StageResultStep({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<Subscale1Cubit>();
    final dim = state.activeDimension;
    final items = Subscale1Catalog.itemsForDimension(dim);
    final score = state.summary.dimensionRawScores[dim] ?? 0;
    const dims = Subscale1DimensionId.values;
    final dimIdx = dims.indexOf(dim);
    final hasNext = dimIdx >= 0 && dimIdx < dims.length - 1;

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          YasserSurfaceCard(
            padding: EdgeInsets.all(18.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'نتيجة المرحلة (${dim.arabicPrefix}): ${dim.titleAr}',
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 8.h),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text('الدرجة المحققة في هذا البُعد'),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$score / ${dim.maxScore}',
                        style: AppTextStyles.headlineSmall.copyWith(
                          color: AppColors.primaryDeep,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 12.h),
                for (final item in items)
                  Builder(
                    builder: (_) {
                      final r = state.responseFor(item.itemId);
                      final badgeText = r?.isTechnicalRetry == true
                          ? 'إعادة تقنية'
                          : (r?.examinerScore == 1
                                ? 'صحيح (1)'
                                : (r?.examinerScore == 0
                                      ? 'خطأ (0)'
                                      : 'غير مكتمل'));
                      return Padding(
                        padding: EdgeInsets.only(bottom: 6.h),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${item.orderInDimension}. ${item.referenceTargetLabel ?? item.stimulusLabelAr}',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              badgeText,
                              style: AppTextStyles.labelSmall.copyWith(
                                fontWeight: FontWeight.w800,
                                color: r?.examinerScore == 1
                                    ? AppColors.success
                                    : (r?.examinerScore == 0
                                          ? AppColors.error
                                          : AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          SizedBox(height: 14.h),
          PrimaryButton(
            label: hasNext
                ? 'الانتقال إلى ${dims[dimIdx + 1].displayHeading}'
                : 'عرض الملخص النهائي للمقياس الفرعي ١',
            icon: const Icon(Icons.arrow_forward_rounded),
            onPressed: cubit.continueToNextStageOrSummary,
          ),
          SizedBox(height: 8.h),
          SecondaryButton(
            label: 'العودة لقائمة المراحل الأربع',
            onPressed: cubit.openStageHub,
          ),
        ],
      ),
    );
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
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: ShapeDecoration(
          color: selected
              ? color.withValues(alpha: 0.16)
              : AppColors.background,
          shape: YasserShapes.squircle(
            12,
            side: BorderSide(
              color: selected ? color : AppColors.borderSoft,
              width: selected ? 2.0 : 1.2,
            ),
          ),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                maxLines: 1,
                style: AppTextStyles.labelSmall.copyWith(
                  color: selected ? color : AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactRetryButton extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;

  const _CompactRetryButton({required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'إعادة تقنية (ضوضاء / لم يُسمع — لا يُحسب صفرًا)',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: ShapeDecoration(
            color: selected ? AppColors.secondarySoft : AppColors.background,
            shape: YasserShapes.squircle(
              12,
              side: BorderSide(
                color: selected
                    ? AppColors.secondaryDeep
                    : AppColors.borderSoft,
                width: selected ? 2.0 : 1.2,
              ),
            ),
          ),
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.replay_rounded,
                  size: 17,
                  color: AppColors.secondaryDeep,
                ),
                SizedBox(width: 4),
                Text(
                  'إعادة تقنية',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.secondaryDeep,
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

class _ItemStatusPill extends StatelessWidget {
  final int indexInDim;
  final SubscaleItemResponse? response;
  final bool selected;
  final VoidCallback onTap;

  const _ItemStatusPill({
    required this.indexInDim,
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
