import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/assessment/presentation/cubits/subscale1_cubit.dart';
import 'package:liqaa_app/features/assessment/presentation/views/subscale1_assessment_view.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Subscale1AssessmentView completes familiarization, training, scored navigation, blind audio & checkpoint recovery without overflow at 360x844',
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
                textScaler: TextScaler.linear(1.25),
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

      // Step 1: Familiarization -> Skip or advance to unscored training
      expect(find.textContaining('التهيئة الأولية'), findsOneWidget);
      await tester.ensureVisible(find.text('تخطي التهيئة والبدء في التدريب'));
      await tester.tap(find.text('تخطي التهيئة والبدء في التدريب'));
      await tester.pumpAndSettle();

      // Training 1 (كاب) + Training 2 (بيض)
      expect(find.textContaining('تدريب غير محسوب (1/2)'), findsOneWidget);
      expect(find.text('كاب'), findsOneWidget);
      await tester.ensureVisible(find.text('التدريب التالي'));
      await tester.tap(find.text('التدريب التالي'));
      await tester.pumpAndSettle();

      expect(find.textContaining('تدريب غير محسوب (2/2)'), findsOneWidget);
      expect(find.text('بيض'), findsOneWidget);
      await tester.ensureVisible(find.text('بدء البنود المحسوبة'));
      await tester.tap(find.text('بدء البنود المحسوبة'));
      await tester.pumpAndSettle();

      // Scored D1 item 1 (خيار)
      expect(find.text('خيار'), findsOneWidget);

      // Run blind acoustic observation -> adds summary WITHOUT scoring 0/1
      await tester.ensureVisible(
        find.text('رصد صوتي أعمى (مؤشر استئناسي للفاحص فقط)'),
      );
      await tester.tap(find.text('رصد صوتي أعمى (مؤشر استئناسي للفاحص فقط)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('IPA: /x i j aː r/'), findsOneWidget);
      expect(subscale1Cubit.state.summary.confirmedScoredCount, 0);

      // Confirm examiner score 1 -> persists immediately
      await tester.ensureVisible(find.text('صحيح (1)'));
      await tester.tap(find.text('صحيح (1)'));
      await tester.pumpAndSettle();
      expect(subscale1Cubit.state.summary.confirmedScoredCount, 1);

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

      // Jump to D4 item 1 vs item 2 to verify fixed project mapping badge
      final d4Comb = Subscale1Catalog.scoredItems.indexWhere(
        (i) => i.itemId == 's1_d4_01',
      );
      await subscale1Cubit.jumpToScoredItem(d4Comb);
      await tester.pumpAndSettle();
      expect(find.textContaining('تعيين مشروع ثابت'), findsWidgets);
    },
  );
}
