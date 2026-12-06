import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/authentication/data/repos/firebase_auth_repo.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/ai/ai_model_manager.dart';
import '../../core/ai/audio_preprocessor.dart';
import '../../core/ai/audio_recorder_service.dart';
import '../../core/ai/phoneme_recognition_engine.dart';
import '../../core/ai/pronunciation_evaluator.dart';
import '../../core/ai/pronunciation_repository.dart';
import '../../core/ai/rnnoise_denoiser_engine.dart';
import '../../core/ai/silero_vad_engine.dart';
import '../../core/ai/speech_to_text_engine.dart';
import '../../core/animation/yasser/yasser_companion_controller.dart';
import '../../core/audio/yasser_audio_coordinator.dart';
import '../../core/networking/api_client.dart';
import '../../core/networking/dio_factory.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../core/storage/shared_prefs_service.dart';
import '../../features/ai_lab/cubits/ai_lab_cubit.dart';
import '../../features/authentication/data/models/user_model.dart';
import '../../features/authentication/data/repos/auth_repo.dart';
import '../../features/authentication/presentation/cubits/auth_cubit.dart';
import '../../features/home/data/child_progress_service.dart';
import '../../features/onboarding/data/repos/onboarding_repo.dart';
import '../../features/onboarding/data/src/onboarding_local_data_source.dart';
import '../../features/onboarding/presentation/cubits/onboarding_cubit.dart';
import '../../features/pronunciation_game/cubits/pronunciation_game_cubit.dart';
import '../../features/specialist/data/repos/firestore_specialist_repository.dart';
import '../../features/specialist/data/repos/specialist_admin_repository.dart';
import '../../features/specialist/data/repos/specialist_repository.dart';
import '../../features/specialist/presentation/cubits/specialist_cubit.dart';
import '../../features/splash/presentation/cubits/splash_cubit.dart';
import '../../features/world/data/child_world_repository.dart';
import '../../features/world/presentation/cubits/child_world_cubit.dart';

final sl = GetIt.instance;

Future<void> setupServiceLocator() async {
  // Local Storage
  final sharedPreferences = await SharedPreferences.getInstance();
  sl.registerLazySingleton<SharedPreferences>(() => sharedPreferences);
  sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(sl()));
  sl.registerLazySingleton<SecureStorageService>(
    () => const SecureStorageService(),
  );

  // Audio, Voice & Haptics Coordinator
  sl.registerLazySingleton<YasserAudioCoordinator>(
    () => YasserAudioCoordinator(prefs: sl()),
  );
  sl.registerLazySingleton<YasserCompanionController>(
    () => YasserCompanionController(audioCoordinator: sl()),
  );

  // Networking
  sl.registerLazySingleton<Dio>(() => DioFactory.createDio());
  sl.registerLazySingleton<ApiClient>(() => ApiClient(sl()));

  // Data Sources & Repositories
  final session = AccountSession();
  sl.registerSingleton<AccountSession>(session);
  final ready = Firebase.apps.isNotEmpty;
  sl.registerLazySingleton<AuthRepo>(
    () => FirebaseAuthRepo(
      ready ? FirebaseAuth.instance : null,
      ready ? FirebaseFirestore.instance : null,
      session,
    ),
  );
  session.onAccountChanged = () async {
    await sl.resetLazySingleton<ChildWorldCubit>(
      disposingFunction: (c) => c.close(),
    );
    await sl.resetLazySingleton<ChildWorldRepository>();
    await sl.resetLazySingleton<ChildProgressService>(
      disposingFunction: (c) => c.dispose(),
    );
    await sl.resetLazySingleton<SpecialistCubit>(
      disposingFunction: (c) => c.close(),
    );
    await sl.resetLazySingleton<SpecialistRepository>();
    await sl.resetLazySingleton<SpecialistAdminRepository>();
  };
  sl.registerLazySingleton<OnboardingLocalDataSource>(
    () => OnboardingLocalDataSourceImpl(sl()),
  );
  sl.registerLazySingleton<OnboardingRepo>(() => OnboardingRepo(sl()));
  sl.registerLazySingleton<ChildProgressService>(
    () =>
        ChildProgressService(sl(), accountId: session.user?.id ?? 'signed-out'),
  );
  sl.registerLazySingleton<ChildWorldRepository>(
    () =>
        ChildWorldRepository(sl(), accountId: session.user?.id ?? 'signed-out'),
  );
  sl.registerLazySingleton<ChildWorldCubit>(() => ChildWorldCubit(sl()));
  sl.registerLazySingleton<SpecialistRepository>(() {
    final user = session.user;
    if (ready && user != null && user.role == UserRole.specialist) {
      return FirestoreSpecialistRepository(
        firestore: FirebaseFirestore.instance,
        specialistUid: user.id,
      );
    }
    return SpecialistLocalRepository(sl(), accountId: user?.id ?? 'signed-out');
  });
  sl.registerLazySingleton<SpecialistCallableClient>(
    () => DioSpecialistCallableClient(
      dio: sl(),
      auth: ready ? FirebaseAuth.instance : null,
    ),
  );
  sl.registerLazySingleton<SpecialistAdminRepository>(
    () => SpecialistAdminRepository(
      firestore: ready ? FirebaseFirestore.instance : null,
      callableClient: sl(),
      auth: ready ? FirebaseAuth.instance : null,
    ),
  );

  // AI & Speech Subsystem
  sl.registerLazySingleton<AudioRecorderService>(() => AudioRecorderService());
  sl.registerLazySingleton<AudioPreprocessor>(() => const AudioPreprocessor());
  sl.registerLazySingleton<SileroVadEngine>(() => SileroVadEngine());
  sl.registerLazySingleton<RnnoiseDenoiserEngine>(
    () => RnnoiseDenoiserEngine(preprocessor: sl()),
  );
  sl.registerLazySingleton<PhonemeRecognitionEngine>(
    () => PhonemeRecognitionEngine(),
  );
  sl.registerLazySingleton<PronunciationEvaluator>(
    () => const PronunciationEvaluator(),
  );
  sl.registerLazySingleton<SpeechToTextEngine>(
    () => SpeechToTextEngine(preprocessor: sl()),
  );
  sl.registerLazySingleton<AiModelManager>(() => AiModelManager());
  sl.registerLazySingleton<PronunciationRepository>(
    () => PronunciationRepository(
      recorder: sl(),
      preprocessor: sl(),
      vadEngine: sl(),
      denoiserEngine: sl(),
      phonemeEngine: sl(),
      evaluator: sl(),
      sttEngine: sl(),
      modelManager: sl(),
      useBackgroundWorker: true,
    ),
  );

  // Cubits
  sl.registerFactory<SplashCubit>(() => SplashCubit(sl(), sl()));
  sl.registerFactory<OnboardingCubit>(() => OnboardingCubit(sl()));
  sl.registerFactory<AuthCubit>(() => AuthCubit(sl()));
  sl.registerLazySingleton<SpecialistCubit>(() {
    final user = session.user;
    final draftStore = SpecialistLocalRepository(
      sl(),
      accountId: user?.id ?? 'signed-out',
    );
    final legacyCount = draftStore.countSavedCasesSync();
    return SpecialistCubit(
      sl(),
      legacyLocalCasesCount: legacyCount,
      localDraftStore: draftStore,
    );
  });
  sl.registerLazySingleton<AiLabCubit>(() => AiLabCubit(sl()));
  sl.registerFactory<PronunciationGameCubit>(
    () => PronunciationGameCubit(
      sl(),
      audioCoordinator: sl(),
      progressService: sl(),
    ),
  );
}
