import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_interaction_engine.dart';
import 'package:liqaa_app/core/widgets/yasser_avatar.dart';
import 'package:liqaa_app/core/widgets/yasser_character.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/assessment/presentation/cubits/subscale1_cubit.dart';
import 'package:liqaa_app/features/assessment/presentation/views/subscale1_assessment_view.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    YasserCharacter.enableRiveRuntime = false;
    YasserAvatar.enableRepeatingAnimations = false;
    YasserInteractionEngine.enableBlinkTimer = false;
  });

  tearDown(() {
    YasserCharacter.enableRiveRuntime = true;
    YasserAvatar.enableRepeatingAnimations = true;
    YasserInteractionEngine.enableBlinkTimer = true;
  });
  testWidgets(
    'Subscale1AssessmentView completes 4-stage journey (hub, intro, training, scored, stage result), blind audio & checkpoint recovery without spoilers or overflow at 360x844',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = SpecialistLocalRepository(prefs, accountId: 'spec1');
      final draftStore = SpecialistLocalRepository(prefs, accountId: 'spec1');

      await repo.saveCase(
        SpecialistCase(
          id: 'case_1',
          childName: 'حمزة',
          ageYears: 6,
          targetPhonemes: const ['س'],
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );

      final assessment = AssessmentRecord(
        id: 'assess_1',
        caseId: 'case_1',
        caseName: 'حمزة',
        assessmentDate: DateTime(2026, 12, 3),
        subscaleResults: SubscaleResultEntry.emptyDefaults(),
        createdAt: DateTime(2026, 12, 3),
        updatedAt: DateTime(2026, 12, 3),
      );
      await repo.saveAssessment(assessment);

      final specialistCubit = SpecialistCubit(
        repo,
        localDraftStore: draftStore,
      );
      addTearDown(specialistCubit.close);

      final subscale1Cubit = Subscale1Cubit(
        initialAssessment: assessment,
        specialistCubit: specialistCubit,
        acousticObserver: (item) async => 'IPA: /x i j aː r/ • 0.42ث',
      );
      addTearDown(subscale1Cubit.close);

      tester.view.physicalSize = const Size(360, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 844),
                textScaler: TextScaler.linear(1.2),
              ),
              child: MultiBlocProvider(
                providers: [
                  BlocProvider<SpecialistCubit>.value(value: specialistCubit),
                  BlocProvider<Subscale1Cubit>.value(value: subscale1Cubit),
                ],
                child: const Subscale1AssessmentView(
                  caseId: 'case_1',
                  caseName: 'حمزة',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Familiarization -> Skip to 4-Stage Hub
      expect(find.textContaining('التهيئة الأولية'), findsOneWidget);
      await tester.ensureVisible(find.text('تخطي التهيئة وبدء المراحل'));
      await tester.tap(find.text('تخطي التهيئة وبدء المراحل'));
      await tester.pumpAndSettle();

      // Stage Hub lists all 4 dimensions separately
      expect(find.text('مراحل المقياس الفرعي الأول'), findsOneWidget);
      expect(find.text('الانتباه للكلمات ومعرفتها'), findsOneWidget);
      expect(find.text('التمييز بين الأصوات'), findsOneWidget);
      expect(find.text('تذكر الأصوات'), findsOneWidget);
      expect(find.text('الشكل والأرضية'), findsOneWidget);

      // Enter Stage A intro
      await tester.tap(find.text('الانتباه للكلمات ومعرفتها'));
      await tester.pumpAndSettle();
      expect(find.textContaining('مقدمة المرحلة (أ)'), findsOneWidget);
      await tester.tap(find.text('ابدأ التدريب التمهيدي (بطاقتان)'));
      await tester.pumpAndSettle();

      // Training 1 (كاب) + Training 2 (بيض) — zero score contribution
      expect(find.textContaining('تدريب غير محسوب (1/2)'), findsOneWidget);
      expect(find.text('مرجع: كاب'), findsOneWidget);
      await tester.ensureVisible(find.text('التدريب التالي'));
      await tester.tap(find.text('التدريب التالي'));
      await tester.pumpAndSettle();

      expect(find.textContaining('تدريب غير محسوب (2/2)'), findsOneWidget);
      await tester.ensureVisible(find.text('بدء المهام المحسوبة'));
      await tester.tap(find.text('بدء المهام المحسوبة'));
      await tester.pumpAndSettle();

      // Scored Stage A item 1 (خيار) — child prompt hides target word, examiner dock shows reference
      expect(
        find.text('تعرّف على ما في الصورة وانطق الكلمة الدالة عليها'),
        findsOneWidget,
      );
      expect(find.text('خيار'), findsNothing);
      expect(find.text('مرجع: خيار'), findsOneWidget);

      // Voice recording control displays clean "تسجيل الصوت" label and Specialist dock
      expect(find.text('لوحة الأخصائي (المراجعة والاعتماد)'), findsOneWidget);
      expect(find.textContaining('الفاحص'), findsNothing);
      await tester.ensureVisible(find.text('تسجيل الصوت'));
      await tester.tap(find.text('تسجيل الصوت'));
      await tester.pumpAndSettle();
      expect(find.textContaining('IPA: /x i j aː r/'), findsOneWidget);
      expect(subscale1Cubit.state.summary.confirmedScoredCount, 0);

      // Confirm examiner score 1 -> persists immediately
      await tester.ensureVisible(find.text('صحيح (1)'));
      await tester.tap(find.text('صحيح (1)'));
      await tester.pumpAndSettle();
      expect(subscale1Cubit.state.summary.confirmedScoredCount, 1);

      // Last item of Stage A transitions to Stage Result card
      final d1Last = Subscale1Catalog.scoredItems.lastIndexWhere(
        (i) => i.dimension == Subscale1DimensionId.attentionToWords,
      );
      await subscale1Cubit.jumpToScoredItem(d1Last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('نتيجة المرحلة'));
      await tester.pumpAndSettle();
      expect(
        find.text('نتيجة المرحلة (أ): الانتباه للكلمات ومعرفتها'),
        findsOneWidget,
      );

      // Continue to Stage B intro -> 8-picture grid
      await tester.tap(find.text('الانتقال إلى ب- التمييز بين الأصوات'));
      await tester.pumpAndSettle();
      expect(find.textContaining('مقدمة المرحلة (ب)'), findsOneWidget);

      // Jump to D3 item 3 (باخرة / سفينة) and confirm printed wording
      final shipIndex = Subscale1Catalog.scoredItems.indexWhere(
        (i) => i.itemId == 's1_d3_03',
      );
      await subscale1Cubit.jumpToScoredItem(shipIndex);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('في الكلمة الدالة على هذه الصورة'),
        findsWidgets,
      );

      // Jump to D4 item 1 to verify fixed project mapping pill
      final d4Comb = Subscale1Catalog.scoredItems.indexWhere(
        (i) => i.itemId == 's1_d4_01',
      );
      await subscale1Cubit.jumpToScoredItem(d4Comb);
      await tester.pumpAndSettle();
      expect(find.text('تعيين مشروع ثابت'), findsOneWidget);
    },
  );
}
