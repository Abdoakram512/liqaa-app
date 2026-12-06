import '../../features/authentication/data/repos/firebase_auth_repo.dart';
import 'auth_route_guard.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/dependency_injection/service_locator.dart';
import '../../features/activities/presentation/views/complete_story_game_view.dart';
import '../../features/activities/presentation/views/discover_word_game_view.dart';
import '../../features/activities/presentation/views/hear_difference_game_view.dart';
import '../../features/activities/presentation/views/listen_and_choose_game_view.dart';
import '../../features/activities/presentation/views/mystery_sound_boxes_game_view.dart';
import '../../features/activities/presentation/views/repeat_after_yasser_game_view.dart';
import '../../features/activities/presentation/views/sound_detective_game_view.dart';
import '../../features/activities/presentation/widgets/activity_session_scaffold.dart';
import '../../features/assessment/data/subscale1_ai_evaluator.dart';
import '../../features/assessment/presentation/cubits/subscale1_cubit.dart';
import '../../features/assessment/presentation/views/subscale1_assessment_view.dart';
import '../../features/ai_lab/cubits/ai_lab_cubit.dart';
import '../../features/ai_lab/views/ai_benchmark_lab_view.dart';
import '../../features/ai_lab/views/ai_lab_hub_view.dart';
import '../../features/ai_lab/views/blind_phoneme_recognition_view.dart';
import '../../features/ai_lab/views/clinical_benchmark_view.dart';
import '../../features/ai_lab/views/diagnostic_negative_testing_view.dart';
import '../../features/ai_lab/views/full_pipeline_view.dart';
import '../../features/ai_lab/views/mic_vad_view.dart';
import '../../features/ai_lab/views/model_comparison_view.dart';
import '../../features/ai_lab/views/model_manager_view.dart';
import '../../features/ai_lab/views/noise_reduction_view.dart';
import '../../features/ai_lab/views/phase0_governance_view.dart';
import '../../features/ai_lab/views/phoneme_recognition_view.dart';
import '../../features/ai_lab/views/speech_to_text_view.dart';
import '../../features/animation_lab/presentation/views/animation_lab_view.dart';
import '../../features/animation_lab/presentation/views/rive_diagnostic_view.dart';
import '../../features/authentication/presentation/cubits/auth_cubit.dart';
import '../../features/authentication/presentation/views/auth_gateway_view.dart';
import '../../features/authentication/presentation/views/forgot_password_view.dart';
import '../../features/authentication/presentation/views/login_view.dart';
import '../../features/authentication/presentation/views/otp_verification_view.dart';
import '../../features/authentication/presentation/views/register_view.dart';
import '../../features/authentication/presentation/views/reset_password_view.dart';
import '../../features/home/data/child_progress_service.dart';
import '../../features/home/presentation/views/child_home_view.dart';
import '../../features/onboarding/presentation/views/onboarding_view.dart';
import '../../features/pronunciation_game/cubits/pronunciation_game_cubit.dart';
import '../../features/pronunciation_game/views/pronunciation_game_view.dart';
import '../../features/specialist/data/models/specialist_models.dart';
import '../../features/specialist/presentation/cubits/specialist_cubit.dart';
import '../../features/specialist/presentation/views/admin_specialist_review_view.dart';
import '../../features/specialist/presentation/views/case_detail_view.dart';
import '../../features/specialist/presentation/views/specialist_application_view.dart';
import '../../features/specialist/presentation/views/specialist_dashboard_view.dart';
import '../../features/about/presentation/views/about_scale_view.dart';
import '../../features/splash/presentation/views/splash_view.dart';
import '../../features/world/data/models/world_models.dart';
import '../../features/world/presentation/cubits/child_world_cubit.dart';
import '../../features/world/presentation/views/adventure_detail_view.dart';
import '../../features/world/presentation/views/profile_setup_view.dart';
import '../../features/world/presentation/views/world_map_view.dart';
import '../ai/models/pronunciation_assessment.dart';
import '../ai/pronunciation_repository.dart';
import '../audio/yasser_audio_coordinator.dart';
import 'app_routes.dart';
import 'yasser_page_transitions.dart';

abstract final class AppRouter {
  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'root');

  static final GoRouter router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    refreshListenable: sl<AccountSession>(),
    redirect: (context, state) =>
        authRedirect(state.uri, sl<AccountSession>().user),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashView(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        pageBuilder: (context, state) => YasserPageTransitions.warmPortal(
          key: state.pageKey,
          child: const OnboardingView(),
        ),
      ),

      GoRoute(
        path: AppRoutes.about,
        name: 'about',
        pageBuilder: (context, state) => YasserPageTransitions.warmPortal(
          key: state.pageKey,
          child: const AboutScaleView(),
        ),
      ),

      // Authentication Portal & Flows
      GoRoute(
        path: AppRoutes.auth,
        name: 'auth',
        pageBuilder: (context, state) => YasserPageTransitions.warmPortal(
          key: state.pageKey,
          child: BlocProvider<AuthCubit>(
            create: (_) => sl<AuthCubit>(),
            child: const AuthGatewayView(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        pageBuilder: (context, state) => YasserPageTransitions.sharedAxis(
          key: state.pageKey,
          child: BlocProvider<AuthCubit>(
            create: (_) => sl<AuthCubit>(),
            child: const LoginView(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.register,
        name: 'register',
        pageBuilder: (context, state) => YasserPageTransitions.sharedAxis(
          key: state.pageKey,
          child: BlocProvider<AuthCubit>(
            create: (_) => sl<AuthCubit>(),
            child: const RegisterView(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        name: 'forgotPassword',
        pageBuilder: (context, state) => YasserPageTransitions.sharedAxis(
          key: state.pageKey,
          child: BlocProvider<AuthCubit>(
            create: (_) => sl<AuthCubit>(),
            child: const ForgotPasswordView(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.otpVerification,
        name: 'otpVerification',
        pageBuilder: (context, state) {
          final email = state.uri.queryParameters['email'] ?? '';
          return YasserPageTransitions.sharedAxis(
            key: state.pageKey,
            child: BlocProvider<AuthCubit>(
              create: (_) => sl<AuthCubit>(),
              child: OtpVerificationView(email: email),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        name: 'resetPassword',
        pageBuilder: (context, state) {
          final email = state.uri.queryParameters['email'] ?? '';
          return YasserPageTransitions.sharedAxis(
            key: state.pageKey,
            child: BlocProvider<AuthCubit>(
              create: (_) => sl<AuthCubit>(),
              child: ResetPasswordView(email: email),
            ),
          );
        },
      ),

      // Child & Parent World Hub
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        pageBuilder: (context, state) => YasserPageTransitions.warmPortal(
          key: state.pageKey,
          child: const ChildHomeView(),
        ),
      ),
      GoRoute(
        path: AppRoutes.world,
        name: 'world',
        pageBuilder: (context, state) {
          final qp = state.uri.queryParameters;
          return YasserPageTransitions.warmPortal(
            key: state.pageKey,
            child: BlocProvider<ChildWorldCubit>.value(
              value: sl<ChildWorldCubit>(),
              child: WorldMapView(
                caseId: qp['caseId'],
                caseName: qp['caseName'],
                assessmentId: qp['assessmentId'],
              ),
            ),
          );
        },
      ),

      // Optional Privacy-Conscious Child Customization & Multi-Profile Setup
      GoRoute(
        path: AppRoutes.profileSetup,
        name: 'profileSetup',
        pageBuilder: (context, state) => YasserPageTransitions.portalReveal(
          key: state.pageKey,
          child: BlocProvider<ChildWorldCubit>.value(
            value: sl<ChildWorldCubit>(),
            child: const ProfileSetupView(),
          ),
        ),
      ),

      // Interactive Adventure Chapter Overview
      GoRoute(
        path: AppRoutes.adventureDetail,
        name: 'adventureDetail',
        pageBuilder: (context, state) {
          final region = WorldRegionId.fromId(state.pathParameters['regionId']);
          return YasserPageTransitions.storybookTurn(
            key: state.pageKey,
            child: BlocProvider<ChildWorldCubit>.value(
              value: sl<ChildWorldCubit>(),
              child: AdventureDetailView(regionId: region),
            ),
          );
        },
      ),

      // Unified Mini-Game Launcher (All 8 Learning Games)
      GoRoute(
        path: AppRoutes.activity,
        name: 'activity',
        pageBuilder: (context, state) {
          final gameType = MiniGameType.fromId(
            state.pathParameters['gameType'],
          );
          final config = ActivityLaunchConfig.fromQuery(
            gameType,
            state.uri.queryParameters,
          );
          final Widget view = switch (gameType) {
            MiniGameType.discoverWord => DiscoverWordGameView(config: config),
            MiniGameType.hearDifference => HearDifferenceGameView(
              config: config,
            ),
            MiniGameType.listenAndChoose => ListenAndChooseGameView(
              config: config,
            ),
            MiniGameType.repeatAfterYasser => RepeatAfterYasserGameView(
              config: config,
            ),
            MiniGameType.nameThePicture => BlocProvider<PronunciationGameCubit>(
              create: (_) => PronunciationGameCubit(
                sl<PronunciationRepository>(),
                audioCoordinator: sl.isRegistered<YasserAudioCoordinator>()
                    ? sl<YasserAudioCoordinator>()
                    : null,
                progressService: sl.isRegistered<ChildProgressService>()
                    ? sl<ChildProgressService>()
                    : null,
                targetPhonemeFilter: config.targetPhonemes.isNotEmpty
                    ? config.targetPhonemes
                    : null,
                onAttemptEvaluated: (word, assessment) async {
                  if (!sl.isRegistered<ChildWorldCubit>()) return;
                  final passed =
                      assessment.passed &&
                      assessment.errorType == AssessmentErrorType.correct;
                  await sl<ChildWorldCubit>().recordActivityOutcome(
                    ActivityOutcomeRecord(
                      id: 'out_${DateTime.now().microsecondsSinceEpoch}',
                      activityId: config.stepId ?? 'name_the_picture',
                      gameType: MiniGameType.nameThePicture,
                      regionId: config.regionId,
                      timestamp: DateTime.now(),
                      completed: passed,
                      pronunciationPassed: passed,
                      inconclusiveTechnicalCount:
                          assessment.errorType.isInconclusiveOrTechnical
                          ? 1
                          : 0,
                      targetPhonemes: [word.targetPhoneme],
                    ),
                    stepIdToMarkComplete: passed ? config.stepId : null,
                    rewardCollectibleId: passed
                        ? config.rewardCollectibleId
                        : null,
                    markAdventureCompleteId:
                        passed && config.rewardCollectibleId != null,
                    adventureId: config.adventureId,
                  );
                },
              ),
              child: const PronunciationGameView(),
            ),
            MiniGameType.mysterySoundBoxes => MysterySoundBoxesGameView(
              config: config,
            ),
            MiniGameType.soundDetective => SoundDetectiveGameView(
              config: config,
            ),
            MiniGameType.completeTheStory => CompleteStoryGameView(
              config: config,
            ),
          };

          return YasserPageTransitions.activityLaunch(
            key: state.pageKey,
            child: BlocProvider<ChildWorldCubit>.value(
              value: sl<ChildWorldCubit>(),
              child: view,
            ),
          );
        },
      ),

      // Specialist Clinical Workspace, Application Gate, & Admin Review
      GoRoute(
        path: AppRoutes.specialistApplication,
        name: 'specialistApplication',
        pageBuilder: (context, state) => YasserPageTransitions.specialistCalm(
          key: state.pageKey,
          child: BlocProvider<AuthCubit>(
            create: (_) => sl<AuthCubit>(),
            child: const SpecialistApplicationView(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.adminSpecialists,
        name: 'adminSpecialists',
        pageBuilder: (context, state) => YasserPageTransitions.specialistCalm(
          key: state.pageKey,
          child: const AdminSpecialistReviewView(),
        ),
      ),
      GoRoute(
        path: AppRoutes.specialistDashboard,
        name: 'specialistDashboard',
        pageBuilder: (context, state) => YasserPageTransitions.specialistCalm(
          key: state.pageKey,
          child: BlocProvider<SpecialistCubit>.value(
            value: sl<SpecialistCubit>(),
            child: const SpecialistDashboardView(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.specialistCaseDetail,
        name: 'specialistCaseDetail',
        pageBuilder: (context, state) {
          final caseId = state.pathParameters['caseId'] ?? '';
          return YasserPageTransitions.specialistCalm(
            key: state.pageKey,
            child: BlocProvider<SpecialistCubit>.value(
              value: sl<SpecialistCubit>(),
              child: CaseDetailView(caseId: caseId),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.specialistSubscale1,
        name: 'specialistSubscale1',
        pageBuilder: (context, state) {
          final caseId = state.pathParameters['caseId'] ?? '';
          final assessmentId = state.uri.queryParameters['assessmentId'];
          final specialistCubit = sl<SpecialistCubit>();
          final targetCase = specialistCubit.state.caseById(caseId);
          final assessments = specialistCubit.state.assessmentsForCase(caseId);
          final AssessmentRecord initialAssessment =
              assessments
                  .where((a) => assessmentId != null && a.id == assessmentId)
                  .firstOrNull ??
              assessments.firstOrNull ??
              AssessmentRecord(
                id: 'assess_${DateTime.now().microsecondsSinceEpoch}',
                caseId: caseId,
                caseName: targetCase?.childName ?? 'حالة جديدة',
                assessmentDate: DateTime.now(),
                birthDate: targetCase?.birthDate,
                chronologicalAge: targetCase?.birthDate != null
                    ? ChronologicalAge.calculate(
                        birthDate: targetCase!.birthDate!,
                        assessmentDate: DateTime.now(),
                      )
                    : null,
                gender: targetCase?.gender,
                caseType: targetCase?.caseType,
                caseTypeDetail: targetCase?.caseTypeDetail,
                subscaleResults: SubscaleResultEntry.emptyDefaults(),
                createdAt: DateTime.now(),
                updatedAt: DateTime.now(),
              );

          return YasserPageTransitions.activityLaunch(
            key: state.pageKey,
            child: MultiBlocProvider(
              providers: [
                BlocProvider<SpecialistCubit>.value(value: specialistCubit),
                BlocProvider<Subscale1Cubit>(
                  create: (_) => Subscale1Cubit(
                    initialAssessment: initialAssessment,
                    specialistCubit: specialistCubit,
                    recordingStarter: sl.isRegistered<PronunciationRepository>()
                        ? (item) async {
                            final repo = sl<PronunciationRepository>();
                            final coordinator =
                                sl.isRegistered<YasserAudioCoordinator>()
                                ? sl<YasserAudioCoordinator>()
                                : null;
                            await coordinator?.enterRecordingSession();
                            try {
                              await repo.recorder.startOwnedRecording(
                                'subscale1_${item.itemId}',
                              );
                            } catch (e) {
                              coordinator?.exitRecordingSession(
                                playStopChime: false,
                              );
                              rethrow;
                            }
                          }
                        : null,
                    aiRecordingEvaluator:
                        sl.isRegistered<PronunciationRepository>()
                        ? (item, currentSelectedChoice) async {
                            final repo = sl<PronunciationRepository>();
                            final coordinator =
                                sl.isRegistered<YasserAudioCoordinator>()
                                ? sl<YasserAudioCoordinator>()
                                : null;
                            try {
                              final wavBytes = await repo.recorder
                                  .stopOwnedRecording(
                                    'subscale1_${item.itemId}',
                                  );
                              final obs = await repo.observeAcousticUtterance(
                                rawAudioBytes: wavBytes,
                              );
                              return Subscale1AiEvaluator.evaluateAcousticObservation(
                                item: item,
                                observation: obs,
                                currentSelectedChoice: currentSelectedChoice,
                              );
                            } finally {
                              coordinator?.exitRecordingSession(
                                playStopChime: false,
                              );
                            }
                          }
                        : null,
                    recordingCanceller:
                        sl.isRegistered<PronunciationRepository>()
                        ? () async {
                            final repo = sl<PronunciationRepository>();
                            final coordinator =
                                sl.isRegistered<YasserAudioCoordinator>()
                                ? sl<YasserAudioCoordinator>()
                                : null;
                            try {
                              await repo.recorder.cancelRecording();
                            } finally {
                              coordinator?.exitRecordingSession(
                                playStopChime: false,
                              );
                            }
                          }
                        : null,
                  ),
                ),
              ],
              child: Subscale1AssessmentView(
                caseId: caseId,
                caseName: targetCase?.childName ?? initialAssessment.caseName,
              ),
            ),
          );
        },
      ),

      // Speak With Yasser Training Studio (Standalone Child Mode OR Specialist Guided Session)
      GoRoute(
        path: AppRoutes.game,
        name: 'game',
        pageBuilder: (context, state) {
          final category = state.uri.queryParameters['category'];
          final caseId = state.uri.queryParameters['caseId'];
          final sessionId = state.uri.queryParameters['sessionId'];
          final caseName = state.uri.queryParameters['caseName'];
          final phonemesParam = state.uri.queryParameters['phonemes'];
          final targetPhonemes =
              (phonemesParam != null && phonemesParam.isNotEmpty)
              ? phonemesParam.split(',')
              : null;

          return YasserPageTransitions.activityLaunch(
            key: state.pageKey,
            child: BlocProvider<PronunciationGameCubit>(
              create: (_) => PronunciationGameCubit(
                sl<PronunciationRepository>(),
                audioCoordinator: sl.isRegistered<YasserAudioCoordinator>()
                    ? sl<YasserAudioCoordinator>()
                    : null,
                progressService: sl.isRegistered<ChildProgressService>()
                    ? sl<ChildProgressService>()
                    : null,
                categoryFilter: category,
                targetPhonemeFilter: targetPhonemes,
                activeCaseName: caseName,
                onAttemptEvaluated:
                    (caseId != null &&
                        sessionId != null &&
                        sl.isRegistered<SpecialistCubit>())
                    ? (word, assessment) =>
                          sl<SpecialistCubit>().recordEvaluatedAttempt(
                            caseId: caseId,
                            sessionId: sessionId,
                            word: word,
                            assessment: assessment,
                          )
                    : null,
              ),
              child: const PronunciationGameView(),
            ),
          );
        },
      ),

      // Developer Animation Lab Routes
      GoRoute(
        path: AppRoutes.animationLab,
        name: 'animationLab',
        builder: (context, state) => const AnimationLabView(),
      ),
      GoRoute(
        path: AppRoutes.riveDiagnostic,
        name: 'riveDiagnostic',
        builder: (context, state) => const RiveDiagnosticView(),
      ),

      // AI Lab Hub & Developer Screens (debug builds only; release ships
      // just the models used by the child activities and Subscale 1).
      if (kDebugMode)
        GoRoute(
          path: AppRoutes.aiLab,
          name: 'aiLab',
          builder: (context, state) => BlocProvider.value(
            value: sl<AiLabCubit>(),
            child: const AiLabHubView(),
          ),
          routes: [
            GoRoute(
              path: 'models',
              name: 'aiLabModels',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const ModelManagerView(),
              ),
            ),
            GoRoute(
              path: 'vad',
              name: 'aiLabVad',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const MicVadView(),
              ),
            ),
            GoRoute(
              path: 'noise',
              name: 'aiLabNoise',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const NoiseReductionView(),
              ),
            ),
            GoRoute(
              path: 'phonemes',
              name: 'aiLabPhonemes',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const PhonemeRecognitionView(),
              ),
            ),
            GoRoute(
              path: 'stt',
              name: 'aiLabStt',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const SpeechToTextView(),
              ),
            ),
            GoRoute(
              path: 'compare',
              name: 'aiLabCompare',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const ModelComparisonView(),
              ),
            ),
            GoRoute(
              path: 'pipeline',
              name: 'aiLabPipeline',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const FullPipelineView(),
              ),
            ),
            GoRoute(
              path: 'benchmark',
              name: 'aiLabBenchmark',
              builder: (context, state) => const ClinicalBenchmarkView(),
            ),
            GoRoute(
              path: 'blind',
              name: 'aiLabBlind',
              builder: (context, state) => BlocProvider.value(
                value: sl<AiLabCubit>(),
                child: const BlindPhonemeRecognitionView(),
              ),
            ),
            GoRoute(
              path: 'negative',
              name: 'aiLabNegative',
              builder: (context, state) =>
                  const DiagnosticNegativeTestingView(),
            ),
            GoRoute(
              path: 'suite',
              name: 'aiLabSuite',
              builder: (context, state) => const AiBenchmarkLabView(),
            ),
            GoRoute(
              path: 'governance',
              name: 'aiLabGovernance',
              builder: (context, state) => const Phase0GovernanceView(),
            ),
          ],
        ),
    ],
  );
}
