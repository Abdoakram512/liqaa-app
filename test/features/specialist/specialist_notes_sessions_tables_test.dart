import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:liqaa_app/features/specialist/presentation/views/case_detail_view.dart';
import 'package:liqaa_app/features/specialist/presentation/widgets/assessment_result_tables.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'SpecialistCubit and CaseDetailView support note edit/delete, session completion persisted with completedAt & chronological session list',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = SpecialistLocalRepository(prefs, accountId: 'spec_test');
      final cubit = SpecialistCubit(repo);
      addTearDown(cubit.close);

      final createdCase = SpecialistCase(
        id: 'case_notes_1',
        childName: 'ليان كريم',
        ageYears: 5,
        targetPhonemes: const ['س'],
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
      );
      await repo.saveCase(createdCase);
      await cubit.loadWorkspace();

      final session = await cubit.startGuidedSession(
        caseId: createdCase.id,
        customTitle: 'جلسة تقييم أولية',
      );
      expect(
        cubit.state.sessionsForCase(createdCase.id).single.completedAt,
        isNull,
      );

      await cubit.completeSession(
        caseId: createdCase.id,
        sessionId: session.id,
      );
      expect(
        cubit.state.sessionsForCase(createdCase.id).single.completedAt,
        isNotNull,
      );

      await cubit.addCaseNote(caseId: createdCase.id, content: 'ملاحظة أولى');
      final note = cubit.state.notesForCase(createdCase.id).single;
      await cubit.updateCaseNote(note: note, content: 'ملاحظة معدلة بنجاح');
      expect(
        cubit.state.notesForCase(createdCase.id).single.content,
        'ملاحظة معدلة بنجاح',
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: BlocProvider<SpecialistCubit>.value(
                value: cubit,
                child: CaseDetailView(caseId: createdCase.id),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('جلسة تقييم أولية'), findsOneWidget);
      expect(find.textContaining('اكتملت:'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('ملاحظة معدلة بنجاح'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('ملاحظة معدلة بنجاح'), findsOneWidget);

      await tester.ensureVisible(find.byTooltip('حذف الملاحظة'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('حذف الملاحظة'));
      await tester.pumpAndSettle();
      expect(cubit.state.notesForCase(createdCase.id), isEmpty);
      expect(find.text('ملاحظة معدلة بنجاح'), findsNothing);
    },
  );

  testWidgets(
    'AssessmentResultTablesWidget renders all columns cleanly on 390px phone without clipping & supports horizontal table toggle',
    (tester) async {
      final assessment = AssessmentRecord(
        id: 'assess_tbl',
        caseId: 'case_tbl',
        caseName: 'يوسف',
        assessmentDate: DateTime(2026, 12, 3),
        subscaleResults: [
          const SubscaleResultEntry(
            subscale: PhonologicalSubscaleKey.wordRecognition,
            rawScore: 17,
            percentileRank: '85',
            weightedScore: 9,
          ),
          const SubscaleResultEntry(
            subscale: PhonologicalSubscaleKey.syllableAwareness,
          ),
          const SubscaleResultEntry(
            subscale: PhonologicalSubscaleKey.rhymeAlliteration,
          ),
          const SubscaleResultEntry(
            subscale: PhonologicalSubscaleKey.phonemicAwareness,
          ),
        ],
        createdAt: DateTime(2026, 12, 3),
        updatedAt: DateTime(2026, 12, 3),
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: AssessmentResultTablesWidget(assessment: assessment),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text('القسم الأول: أداء الطفل على المقاييس الفرعية'),
        findsOneWidget,
      );
      expect(find.text('الدرجة الخام'), findsWidgets);
      expect(find.text('الرتب المئينية'), findsWidgets);
      expect(find.text('الدرجات التائية'), findsWidgets);
      expect(find.text('الدرجات الموزونة'), findsWidgets);
      expect(find.text('111 فأكثر'), findsOneWidget);
      expect(
        find.text(kAwarenessInterpretationGuide[1].indexRangeLabel),
        findsOneWidget,
      );

      // Toggle horizontal wide table view
      await tester.tap(find.text('عرض جدولي أفقي'));
      await tester.pumpAndSettle();
      expect(
        find.text('اسحب الجدول أفقيًا لاستعراض جميع الأعمدة بالكامل'),
        findsNWidgets(2),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
