import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/app/dependency_injection/service_locator.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_interaction_engine.dart';
import 'package:liqaa_app/core/audio/yasser_audio_coordinator.dart';
import 'package:liqaa_app/core/constants/asset_paths.dart';
import 'package:liqaa_app/core/theme/app_theme.dart';
import 'package:liqaa_app/core/widgets/yasser_avatar.dart';
import 'package:liqaa_app/core/widgets/yasser_character.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/assessment/presentation/cubits/subscale1_cubit.dart';
import 'package:liqaa_app/features/assessment/presentation/views/subscale1_assessment_view.dart';
import 'package:liqaa_app/features/authentication/data/models/specialist_application.dart';
import 'package:liqaa_app/features/authentication/data/models/user_model.dart';
import 'package:liqaa_app/features/authentication/data/repos/auth_repo.dart';
import 'package:liqaa_app/features/authentication/presentation/cubits/auth_cubit.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_admin_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:liqaa_app/features/specialist/presentation/views/admin_specialist_review_view.dart';
import 'package:liqaa_app/features/specialist/presentation/views/case_detail_view.dart';
import 'package:liqaa_app/features/specialist/presentation/views/specialist_application_view.dart';
import 'package:liqaa_app/features/specialist/presentation/widgets/assessment_form_sheet.dart';
import 'package:liqaa_app/features/world/presentation/cubits/child_world_cubit.dart';
import 'package:liqaa_app/features/world/presentation/views/world_map_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCallableClient implements SpecialistCallableClient {
  @override
  Future<Map<String, dynamic>> call(
    String functionName,
    Map<String, dynamic> data,
  ) async => const {'ok': true};
}

class _ReportFakeAdminRepo extends SpecialistAdminRepository {
  _ReportFakeAdminRepo()
    : super(firestore: null, callableClient: _MockCallableClient());

  @override
  Future<SpecialistApplication?> getOwnApplication(String uid) async =>
      SpecialistApplication(
        uid: uid,
        name: 'د. سلمى عبد الرحمن',
        email: 'salma@clinic.invalid',
        organization: 'مركز البيان للتخاطب',
        specialty: 'تخاطب وتربية خاصة',
        phone: '01098765432',
        licenseNumber: 'EG-SLP-4421',
        status: SpecialistApplicationStatus.pending,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 3),
      );

  @override
  Future<List<SpecialistApplication>> listApplications() async => [
    SpecialistApplication(
      uid: 'u1',
      name: 'د. سلمى عبد الرحمن',
      email: 'salma@clinic.invalid',
      organization: 'مركز البيان للتخاطب',
      specialty: 'تخاطب وتربية خاصة',
      licenseNumber: 'EG-SLP-4421',
      status: SpecialistApplicationStatus.pending,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 3),
    ),
    SpecialistApplication(
      uid: 'u2',
      name: 'أ. كريم حسن',
      email: 'karim@school.invalid',
      organization: 'مدرسة الأمل للتربية الخاصة',
      specialty: 'أخصائي نطق وتخاطب',
      licenseNumber: 'EG-SLP-8190',
      status: SpecialistApplicationStatus.pending,
      createdAt: DateTime(2026, 12, 2),
      updatedAt: DateTime(2026, 12, 3),
    ),
  ];
}

class _ReportFakeAuthRepo implements AuthRepo {
  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<AuthResult<UserModel>> login({
    required String identity,
    required String password,
    UserRole? preferredRole,
  }) async => const AuthResult.failure('unused');

  @override
  Future<void> logout() async {}

  @override
  Future<AuthResult<UserModel>> refreshSession() async =>
      const AuthResult.failure('unused');

  @override
  Future<AuthResult<UserModel>> register({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.child,
    String? organization,
  }) async => const AuthResult.failure('unused');

  @override
  Future<AuthResult<bool>> resetPassword({
    required String email,
    required String newPassword,
  }) async => const AuthResult.failure('unused');

  @override
  Future<AuthResult<bool>> sendPasswordReset({required String email}) async =>
      const AuthResult.failure('unused');

  @override
  Future<AuthResult<bool>> verifyOtp({
    required String email,
    required String otp,
  }) async => const AuthResult.failure('unused');
}

Future<void> _loadFonts() async {
  Future<ByteData> loadFile(String path) async =>
      ByteData.sublistView(File(path).readAsBytesSync());

  await (FontLoader(
    'BalooBhaijaan2',
  )..addFont(loadFile('assets/fonts/BalooBhaijaan2.ttf'))).load();
  await (FontLoader('Tajawal')
        ..addFont(loadFile('assets/fonts/Tajawal-Regular.ttf'))
        ..addFont(loadFile('assets/fonts/Tajawal-Medium.ttf'))
        ..addFont(loadFile('assets/fonts/Tajawal-Bold.ttf')))
      .load();
  const candidates = [
    r'E:\Flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
    r'C:\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
  ];
  for (final path in candidates) {
    if (File(path).existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(loadFile(path))).load();
      break;
    }
  }
}

Future<void> _captureScreen(
  WidgetTester tester, {
  required String outPath,
  required Widget child,
  List<String> precacheAssets = const [],
}) async {
  final boundaryKey = GlobalKey();
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 844);

  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        builder: (_, inner) =>
            Directionality(textDirection: ui.TextDirection.rtl, child: inner!),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            disableAnimations: true,
          ),
          child: RepaintBoundary(key: boundaryKey, child: child),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 250));
  if (precacheAssets.isNotEmpty) {
    await tester.runAsync(() async {
      final ctx = boundaryKey.currentContext!;
      for (final asset in precacheAssets) {
        await precacheImage(AssetImage(asset), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 200));
  }
  await tester.runAsync(() async {
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes != null) {
      final file = File(outPath);
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes.buffer.asUint8List());
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    await _loadFonts();
    await sl.reset();
    sl.allowReassignment = true;
    await setupServiceLocator();
    sl.registerLazySingleton<YasserAudioCoordinator>(
      () => YasserAudioCoordinator(
        enablePlatformAudio: false,
        observeAppLifecycle: false,
      ),
    );
    YasserCharacter.enableRiveRuntime = false;
    YasserAvatar.enableRepeatingAnimations = false;
    YasserInteractionEngine.enableBlinkTimer = false;
  });

  tearDownAll(() async {
    YasserCharacter.enableRiveRuntime = true;
    YasserAvatar.enableRepeatingAnimations = true;
    YasserInteractionEngine.enableBlinkTimer = true;
    await sl.reset();
  });

  testWidgets('Capture AFTER & feature screenshots for Arabic HTML report', (
    tester,
  ) async {
    final worldCubit = sl<ChildWorldCubit>();
    final specialistCubit = sl<SpecialistCubit>();
    await specialistCubit.loadWorkspace();

    final createdCase = await specialistCubit.createCase(
      childName: 'عمر طارق',
      ageYears: 6,
      birthDate: DateTime(2020, 3, 14),
      gender: CaseGender.male,
      caseType: CaseClassification.normal,
      targetPhonemes: const ['س', 'ر', 'ك'],
      clinicalNotes: 'حالة نموذجية لتوثيق رحلة المقياس الفرعي الأول.',
    );

    final initialAssessment = await specialistCubit.createAssessment(
      caseId: createdCase.id,
      caseName: createdCase.childName,
      assessmentDate: DateTime(2026, 12, 3),
      birthDate: DateTime(2020, 3, 14),
      gender: CaseGender.male,
      caseType: CaseClassification.normal,
      respondentName: 'والدة عمر',
      examinerName: 'د. سلمى عبد الرحمن',
    );

    // 1. Living World Map (After)
    await _captureScreen(
      tester,
      outPath: 'screenshots/report/map_after.png',
      precacheAssets: [AssetPaths.yasserWalking],
      child: BlocProvider<ChildWorldCubit>.value(
        value: worldCubit,
        child: WorldMapView(
          caseId: createdCase.id,
          caseName: createdCase.childName,
          assessmentId: initialAssessment.id,
        ),
      ),
    );

    // 2. Subscale 1 D1 (خيار + blind acoustic cue)
    final s1Cubit = Subscale1Cubit(
      initialAssessment: initialAssessment,
      specialistCubit: specialistCubit,
    );
    addTearDown(s1Cubit.close);
    await s1Cubit.completeFamiliarization();
    await s1Cubit.startScoredItems(index: 0);
    await s1Cubit.setExaminerScore(1);

    await _captureScreen(
      tester,
      outPath: 'screenshots/report/subscale1_d1.png',
      precacheAssets: [Subscale1Catalog.scoredItems[0].primaryAssetPath],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<SpecialistCubit>.value(value: specialistCubit),
          BlocProvider<Subscale1Cubit>.value(value: s1Cubit),
        ],
        child: Subscale1AssessmentView(
          caseId: createdCase.id,
          caseName: createdCase.childName,
        ),
      ),
    );

    // 3. Subscale 1 D2 (8-card discrimination grid)
    final d2Idx = Subscale1Catalog.scoredItems.indexWhere(
      (i) => i.itemId == 's1_d2_01',
    );
    await s1Cubit.jumpToScoredItem(d2Idx);
    await s1Cubit.setSelectedChoice('d2_lantern+d2_mouse');

    await _captureScreen(
      tester,
      outPath: 'screenshots/report/subscale1_d2.png',
      precacheAssets: [
        for (final c in Subscale1Catalog.dimension2EightCards) c.assetPath,
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<SpecialistCubit>.value(value: specialistCubit),
          BlocProvider<Subscale1Cubit>.value(value: s1Cubit),
        ],
        child: Subscale1AssessmentView(
          caseId: createdCase.id,
          caseName: createdCase.childName,
        ),
      ),
    );

    // 4. Subscale 1 D4 (مشط with fixed project mapping chip)
    final d4Idx = Subscale1Catalog.scoredItems.indexWhere(
      (i) => i.itemId == 's1_d4_01',
    );
    await s1Cubit.jumpToScoredItem(d4Idx);

    await _captureScreen(
      tester,
      outPath: 'screenshots/report/subscale1_d4.png',
      precacheAssets: [Subscale1Catalog.scoredItems[d4Idx].primaryAssetPath],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<SpecialistCubit>.value(value: specialistCubit),
          BlocProvider<Subscale1Cubit>.value(value: s1Cubit),
        ],
        child: Subscale1AssessmentView(
          caseId: createdCase.id,
          caseName: createdCase.childName,
        ),
      ),
    );

    // Finish all 18 items cleanly so CaseDetailView After shows filled Table Section 1!
    for (int i = 0; i < Subscale1Catalog.scoredItems.length; i++) {
      await s1Cubit.jumpToScoredItem(i);
      await s1Cubit.setExaminerScore(i == d2Idx + 1 ? 0 : 1);
    }

    // 5. Case Detail (After)
    await _captureScreen(
      tester,
      outPath: 'screenshots/report/case_detail_after.png',
      child: BlocProvider<SpecialistCubit>.value(
        value: specialistCubit,
        child: CaseDetailView(caseId: createdCase.id),
      ),
    );

    // Capture scrolled lower section of CaseDetailView showing filled Subscale 1 tables & buttons
    final scrolledKey = GlobalKey();
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          builder: (_, inner) => Directionality(
            textDirection: ui.TextDirection.rtl,
            child: inner!,
          ),
          home: RepaintBoundary(
            key: scrolledKey,
            child: BlocProvider<SpecialistCubit>.value(
              value: specialistCubit,
              child: CaseDetailView(caseId: createdCase.id),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    final tablesHeading = find.text(
      'القسم الأول: أداء الطفل على المقاييس الفرعية',
    );
    await tester.scrollUntilVisible(
      tablesHeading,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(tablesHeading);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.runAsync(() async {
      final boundary =
          scrolledKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes != null) {
        File('screenshots/report/case_detail_tables_after.png')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(bytes.buffer.asUint8List());
      }
    });

    // 6. Specialist Application View
    final adminRepo = _ReportFakeAdminRepo();
    final authRepo = _ReportFakeAuthRepo();
    final authCubit = AuthCubit(authRepo);
    addTearDown(authCubit.close);
    await _captureScreen(
      tester,
      outPath: 'screenshots/report/specialist_application.png',
      child: BlocProvider<AuthCubit>.value(
        value: authCubit,
        child: SpecialistApplicationView(
          adminRepository: adminRepo,
          authRepository: authRepo,
          initialUser: UserModel(
            id: 'app1',
            name: 'د. سلمى عبد الرحمن',
            email: 'salma@clinic.invalid',
            role: UserRole.child,
            requestedRole: UserRole.specialist,
            applicationStatus: SpecialistApplicationStatus.pending,
            createdAt: DateTime(2026, 12, 1),
          ),
        ),
      ),
    );

    // 7. Admin Specialist Review View
    await _captureScreen(
      tester,
      outPath: 'screenshots/report/admin_review.png',
      child: AdminSpecialistReviewView(
        adminRepository: adminRepo,
        authRepository: authRepo,
      ),
    );

    // 8. Editable Age Sheet
    final overlayKey = GlobalKey();
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          builder: (_, inner) => Directionality(
            textDirection: ui.TextDirection.rtl,
            child: RepaintBoundary(key: overlayKey, child: inner!),
          ),
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    showAssessmentFormSheet(
                      ctx,
                      parentCase: createdCase,
                      existingAssessment: specialistCubit.state
                          .assessmentsForCase(createdCase.id)
                          .first,
                    );
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      final boundary =
          overlayKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes != null) {
        File('screenshots/report/editable_age_form.png')
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(bytes.buffer.asUint8List());
      }
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await sl<YasserAudioCoordinator>().stopVoice();
    await tester.pump(const Duration(seconds: 2));
  });
}
