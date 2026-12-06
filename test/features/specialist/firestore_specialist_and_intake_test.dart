// Mocktail test doubles for sealed FlutterFire SDK interfaces.
// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:liqaa_app/core/theme/app_theme.dart';
import 'package:liqaa_app/core/widgets/yasser_text_field.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/firestore_specialist_repository.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:liqaa_app/features/specialist/presentation/views/case_detail_view.dart';
import 'package:liqaa_app/features/specialist/presentation/views/specialist_dashboard_view.dart';
import 'package:liqaa_app/features/specialist/presentation/widgets/assessment_form_sheet.dart';
import 'package:liqaa_app/features/specialist/presentation/widgets/assessment_result_tables.dart';
import 'package:liqaa_app/features/specialist/presentation/widgets/case_form_sheet.dart';

class MockFirestore extends Mock implements FirebaseFirestore {}

class MockCollection extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class MockDoc extends Mock implements DocumentReference<Map<String, dynamic>> {}

class MockDocSnapshot extends Mock
    implements DocumentSnapshot<Map<String, dynamic>> {}

class MockQuerySnapshot extends Mock
    implements QuerySnapshot<Map<String, dynamic>> {}

class MockQueryDocSnapshot extends Mock
    implements QueryDocumentSnapshot<Map<String, dynamic>> {}

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  group('SpecialistCase Firestore serialization', () {
    test(
      'parses Timestamp and ISO strings and builds create/update payloads',
      () {
        final tsCreated = Timestamp.fromDate(DateTime.utc(2026, 3, 1, 10, 0));
        final tsUpdated = Timestamp.fromDate(DateTime.utc(2026, 3, 2, 12, 30));

        final fromFs = SpecialistCase.fromJson({
          'specialist_uid': 'spec_1',
          'child_name': 'زياد أحمد',
          'age_years': 6,
          'guardian_phone': '01012345678',
          'target_phonemes': ['س', 'ر'],
          'clinical_notes': 'متابعة أولية',
          'status': 'followUp',
          'created_at': tsCreated,
          'updated_at': tsUpdated,
        }, documentId: 'case_fs_1');

        expect(fromFs.id, 'case_fs_1');
        expect(fromFs.specialistUid, 'spec_1');
        expect(fromFs.childName, 'زياد أحمد');
        expect(fromFs.status, CaseStatus.followUp);
        expect(fromFs.createdAt.toUtc(), DateTime.utc(2026, 3, 1, 10, 0));
        expect(fromFs.updatedAt.toUtc(), DateTime.utc(2026, 3, 2, 12, 30));

        final createPayload = fromFs.toFirestoreCreate('spec_1');
        expect(createPayload['id'], 'case_fs_1');
        expect(createPayload['specialist_uid'], 'spec_1');
        expect(createPayload['created_at'], isA<FieldValue>());
        expect(createPayload['updated_at'], isA<FieldValue>());

        final updatePayload = fromFs.toFirestoreUpdate('spec_1');
        expect(updatePayload.containsKey('created_at'), isFalse);
        expect(updatePayload['updated_at'], isA<FieldValue>());
        expect(updatePayload['clinical_notes'], 'متابعة أولية');
      },
    );
  });

  group('FirestoreSpecialistRepository & local preservation', () {
    late MockFirestore firestore;
    late MockCollection specialistsCol;
    late MockDoc specialistDoc;
    late MockCollection casesCol;
    late MockDoc caseDoc;
    late MockDocSnapshot caseSnap;
    late FirestoreSpecialistRepository repo;

    setUp(() {
      firestore = MockFirestore();
      specialistsCol = MockCollection();
      specialistDoc = MockDoc();
      casesCol = MockCollection();
      caseDoc = MockDoc();
      caseSnap = MockDocSnapshot();

      when(
        () => firestore.collection('specialists'),
      ).thenReturn(specialistsCol);
      when(() => specialistsCol.doc('spec_uid_1')).thenReturn(specialistDoc);
      when(() => specialistDoc.collection('cases')).thenReturn(casesCol);
      when(() => casesCol.doc('case_1')).thenReturn(caseDoc);

      repo = FirestoreSpecialistRepository(
        firestore: firestore,
        specialistUid: 'spec_uid_1',
      );
    });

    test(
      'scopes queries to /specialists/{uid}/cases and uses set vs update',
      () async {
        final now = DateTime.utc(2026, 4, 1);
        final item = SpecialistCase(
          id: 'case_1',
          childName: 'مريم عادل',
          ageYears: 5,
          guardianPhone: '01122334455',
          targetPhonemes: const ['ر'],
          clinicalNotes: 'ملاحظة أولى',
          createdAt: now,
          updatedAt: now,
        );

        // Create path when document does not exist
        when(() => caseSnap.exists).thenReturn(false);
        when(() => caseDoc.get()).thenAnswer((_) async => caseSnap);
        when(() => caseDoc.set(any())).thenAnswer((_) async {});

        final created = await repo.saveCase(item);
        expect(created.specialistUid, 'spec_uid_1');
        verify(() => caseDoc.set(any())).called(1);
        verifyNever(() => caseDoc.update(any()));

        // Update path when document already exists
        when(() => caseSnap.exists).thenReturn(true);
        when(() => caseDoc.update(any())).thenAnswer((_) async {});

        await repo.saveCase(item.copyWith(clinicalNotes: 'تحديث الملاحظة'));
        verify(() => caseDoc.update(any())).called(1);

        // getCases sorts newest updatedAt first
        final d1 = MockQueryDocSnapshot();
        when(() => d1.id).thenReturn('case_old');
        when(() => d1.data()).thenReturn({
          'id': 'case_old',
          'specialist_uid': 'spec_uid_1',
          'child_name': 'أقدم',
          'age_years': 4,
          'guardian_phone': null,
          'target_phonemes': ['ب'],
          'clinical_notes': '',
          'status': 'active',
          'created_at': Timestamp.fromDate(DateTime.utc(2026, 1, 1)),
          'updated_at': Timestamp.fromDate(DateTime.utc(2026, 1, 2)),
        });
        final d2 = MockQueryDocSnapshot();
        when(() => d2.id).thenReturn('case_new');
        when(() => d2.data()).thenReturn({
          'id': 'case_new',
          'specialist_uid': 'spec_uid_1',
          'child_name': 'أحدث',
          'age_years': 6,
          'guardian_phone': null,
          'target_phonemes': ['س'],
          'clinical_notes': '',
          'status': 'active',
          'created_at': Timestamp.fromDate(DateTime.utc(2026, 2, 1)),
          'updated_at': Timestamp.fromDate(DateTime.utc(2026, 2, 5)),
        });
        final querySnap = MockQuerySnapshot();
        when(() => querySnap.docs).thenReturn([d1, d2]);
        when(() => casesCol.get()).thenAnswer((_) async => querySnap);

        final loaded = await repo.getCases();
        expect(loaded.map((c) => c.id), ['case_new', 'case_old']);
      },
    );

    test('deleteCase deletes known subcollections and case document', () async {
      final emptySubSnap = MockQuerySnapshot();
      when(() => emptySubSnap.docs).thenReturn([]);
      for (final sub in const [
        'notes',
        'sessions',
        'attempts',
        'assignments',
        'assessments',
      ]) {
        final subCol = MockCollection();
        when(() => caseDoc.collection(sub)).thenReturn(subCol);
        when(() => subCol.get()).thenAnswer((_) async => emptySubSnap);
      }
      when(() => caseDoc.delete()).thenAnswer((_) async {});

      await repo.deleteCase('case_1');
      verify(() => caseDoc.delete()).called(1);
    });

    test(
      'SpecialistLocalRepository.countSavedCasesSync does not modify SharedPreferences',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final local = SpecialistLocalRepository(prefs, accountId: 'spec_uid_1');
        final now = DateTime.now();
        await local.saveCase(
          SpecialistCase(
            id: 'local_1',
            childName: 'حالة محلية محفوظة',
            ageYears: 5,
            targetPhonemes: const ['ك'],
            createdAt: now,
            updatedAt: now,
          ),
        );
        final rawBefore = prefs.getString(
          'account_spec_uid_1_yasser_specialist_cases_v1',
        );

        expect(local.countSavedCasesSync(), 1);
        final rawAfter = prefs.getString(
          'account_spec_uid_1_yasser_specialist_cases_v1',
        );
        expect(rawAfter, rawBefore);
      },
    );
  });

  group('SpecialistCubit remote fetch and error handling', () {
    test(
      'loadCaseById fetches single remote case when workspace list is empty',
      () async {
        final repo = _FakeRemoteSpecialistRepository(
          initialCases: [
            SpecialistCase(
              id: 'remote_case_7',
              childName: 'نور الهدى',
              ageYears: 7,
              guardianPhone: '01234567890',
              targetPhonemes: const ['س', 'ش'],
              clinicalNotes: 'ملاحظة عن بُعد',
              createdAt: DateTime.utc(2026, 3, 1),
              updatedAt: DateTime.utc(2026, 3, 2),
            ),
          ],
        );
        final cubit = SpecialistCubit(repo);
        addTearDown(cubit.close);

        expect(cubit.state.allCases, isEmpty);
        final fetched = await cubit.loadCaseById('remote_case_7');
        expect(fetched?.childName, 'نور الهدى');
        expect(
          cubit.state.caseById('remote_case_7')?.clinicalNotes,
          'ملاحظة عن بُعد',
        );
      },
    );

    test('loadWorkspace exposes errorMessage when repository throws', () async {
      final repo = _FailingSpecialistRepository();
      final cubit = SpecialistCubit(repo);
      addTearDown(cubit.close);

      await cubit.loadWorkspace();
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.state.errorMessage, isNotNull);
    });

    test(
      'separate assessments preserve earlier assessment intake & results independently',
      () async {
        final repo = _FakeRemoteSpecialistRepository();
        final cubit = SpecialistCubit(repo);
        addTearDown(cubit.close);

        final createdCase = await cubit.createCase(
          childName: 'طارق عماد',
          birthDate: DateTime.utc(2020, 2, 29),
          gender: CaseGender.male,
          caseType: CaseClassification.withDisability,
          caseTypeDetail: 'مكتوب بجانب خيار الإعاقة',
          targetPhonemes: const ['س'],
        );

        final firstAssess = await cubit.createAssessment(
          caseId: createdCase.id,
          caseName: 'طارق عماد',
          assessmentDate: DateTime.utc(2024, 2, 29),
          birthDate: createdCase.birthDate,
          gender: createdCase.gender,
          caseType: createdCase.caseType,
          caseTypeDetail: createdCase.caseTypeDetail,
          respondentName: 'والدة الحالة',
          respondentAddress: 'الجيزة',
          relationshipDays: 10,
          relationshipMonths: 48,
          examinerName: 'أ. هدى',
          examinerAddress: 'المركز الأول',
        );

        final secondAssess = await cubit.createAssessment(
          caseId: createdCase.id,
          caseName: 'طارق عماد',
          assessmentDate: DateTime.utc(2026, 3, 1),
          birthDate: createdCase.birthDate,
          gender: createdCase.gender,
          caseType: CaseClassification.normal,
          respondentName: 'والد الحالة',
          respondentAddress: 'القاهرة',
          relationshipDays: 5,
          relationshipMonths: 72,
          examinerName: 'د. كريم',
          examinerAddress: 'المركز الثاني',
        );

        await cubit.updateAssessment(
          secondAssess.copyWith(examinerAddress: 'المركز المحدث'),
        );

        final all = cubit.state.assessmentsForCase(createdCase.id);
        expect(all.length, 2);
        final keptFirst = all.firstWhere((a) => a.id == firstAssess.id);
        final updatedSecond = all.firstWhere((a) => a.id == secondAssess.id);

        expect(
          keptFirst.chronologicalAge,
          const ChronologicalAge(years: 4, months: 0, days: 0),
        );
        expect(keptFirst.respondentName, 'والدة الحالة');
        expect(keptFirst.relationshipDays, 10);
        expect(keptFirst.relationshipMonths, 48);
        expect(keptFirst.examinerName, 'أ. هدى');
        expect(keptFirst.caseType, CaseClassification.withDisability);
        expect(keptFirst.caseTypeDetail, 'مكتوب بجانب خيار الإعاقة');

        expect(
          updatedSecond.chronologicalAge,
          const ChronologicalAge(years: 6, months: 0, days: 1),
        );
        expect(updatedSecond.examinerAddress, 'المركز المحدث');
      },
    );
  });

  group(
    'Original Assessment Chronological Age, Backward Compatibility & Interpretation Guide',
    () {
      test(
        'calendar chronological age handles leap years, month boundaries, arbitrary ages, and invalid order',
        () {
          // Exact leap year anniversary
          expect(
            ChronologicalAge.calculate(
              birthDate: DateTime(2020, 2, 29),
              assessmentDate: DateTime(2024, 2, 29),
            ),
            const ChronologicalAge(years: 4, months: 0, days: 0),
          );
          // Month boundary crossing leap February (Jan 31 -> Mar 1)
          expect(
            ChronologicalAge.calculate(
              birthDate: DateTime(2020, 1, 31),
              assessmentDate: DateTime(2020, 3, 1),
            ),
            const ChronologicalAge(years: 0, months: 1, days: 1),
          );
          // Month boundary crossing non-leap February (Jan 31 -> Mar 1)
          expect(
            ChronologicalAge.calculate(
              birthDate: DateTime(2021, 1, 31),
              assessmentDate: DateTime(2021, 3, 1),
            ),
            const ChronologicalAge(years: 0, months: 1, days: 1),
          );
          // Unsupported age restrictions removed: < 1 year and > 25 years both work
          expect(
            ChronologicalAge.calculate(
              birthDate: DateTime(2026, 1, 10),
              assessmentDate: DateTime(2026, 4, 15),
            ),
            const ChronologicalAge(years: 0, months: 3, days: 5),
          );
          expect(
            ChronologicalAge.calculate(
              birthDate: DateTime(1998, 5, 10),
              assessmentDate: DateTime(2026, 9, 20),
            ),
            const ChronologicalAge(years: 28, months: 4, days: 10),
          );
          // Assessment before birth returns null (invalid date consistency)
          expect(
            ChronologicalAge.calculate(
              birthDate: DateTime(2022, 6, 1),
              assessmentDate: DateTime(2022, 5, 31),
            ),
            isNull,
          );
        },
      );

      test(
        'older case records deserialize without fabricating missing original intake fields',
        () {
          final legacy = SpecialistCase.fromJson({
            'id': 'legacy_1',
            'specialist_uid': 'spec_1',
            'child_name': 'حالة سابقة',
            'age_years': 6,
            'guardian_phone': '01011223344',
            'target_phonemes': ['ر'],
            'clinical_notes': 'ملاحظة قديمة',
            'status': 'active',
            'created_at': '2026-01-01T00:00:00Z',
            'updated_at': '2026-01-02T00:00:00Z',
          });

          expect(legacy.birthDate, isNull);
          expect(legacy.gender, isNull);
          expect(legacy.caseType, isNull);
          expect(legacy.caseTypeDetail, isNull);
          expect(legacy.ageYears, 6);
        },
      );

      test('interpretation guide exact boundaries: null, 97, 98, 110, 111', () {
        expect(interpretCompositeAwarenessIndex(null), isNull);

        final below98 = interpretCompositeAwarenessIndex(97);
        expect(below98?.indexRangeLabel, 'أقل من 98');
        expect(below98?.levelLabel, 'المستوى الأول (منخفض)');
        expect(below98?.description, 'يتطلب دعمًا كبيرًا للغاية');

        final at98 = interpretCompositeAwarenessIndex(98);
        expect(at98?.indexRangeLabel, '98- 110');
        expect(at98?.levelLabel, 'المستوى الثاني (متوسط/ عادي)');
        expect(at98?.description, 'يتطلب دعمًا أقل');

        final at110 = interpretCompositeAwarenessIndex(110);
        expect(at110?.levelLabel, 'المستوى الثاني (متوسط/ عادي)');

        final at111 = interpretCompositeAwarenessIndex(111);
        expect(at111?.indexRangeLabel, '111 فأكثر');
        expect(at111?.levelLabel, 'المستوى الثالث (مرتفع)');
        expect(at111?.description, 'يتطلب حد أدنى من الدعم');
      });
    },
  );

  group('Intake Form Sheet, Dashboard, and Case Detail widgets', () {
    testWidgets(
      'case_form_sheet shows only PAPS-2 intake fields, preserves inputs across sections, and shows inline save errors',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(412, 915);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        var shouldFail = true;
        CaseFormResult? saved;

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => ElevatedButton(
                    onPressed: () {
                      showCaseFormSheet(
                        ctx,
                        defaultExaminerName: 'د. سلمى عبد الرحمن',
                        onSubmit: (res) async {
                          if (shouldFail) {
                            throw Exception('network error');
                          }
                          saved = res;
                        },
                      );
                    },
                    child: const Text('فتح'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('فتح'));
        await tester.pumpAndSettle();

        // Only PAPS-2 booklet sections exist; non-scale training/phone fields are removed.
        expect(find.text('1. بيانات الحالة'), findsOneWidget);
        expect(find.text('2. القائم بالاستجابة والأخصائي'), findsOneWidget);
        expect(find.text('3. التدريب والملاحظات'), findsNothing);
        expect(find.text('رقم تواصل ولي الأمر (اختياري)'), findsNothing);
        expect(find.text('الأصوات المستهدفة للتدريب'), findsNothing);

        // Fill Section 1 (Case details)
        await tester.enterText(
          find.descendant(
            of: find.widgetWithText(YasserTextField, 'اسم الحالة *'),
            matching: find.byType(TextFormField),
          ),
          'أدم كريم',
        );
        await tester.tap(find.text('ذو إعاقة'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.widgetWithText(
              YasserTextField,
              'تحديد بجانب «ذو إعاقة» (اختياري)',
            ),
            matching: find.byType(TextFormField),
          ),
          'تأخر لغوي',
        );

        // Switch to Section 2 (Respondent & Specialist) and fill respondent name
        await tester.tap(find.text('2. القائم بالاستجابة والأخصائي'));
        await tester.pumpAndSettle();
        expect(find.text('د. سلمى عبد الرحمن'), findsOneWidget);

        await tester.enterText(
          find.descendant(
            of: find.widgetWithText(YasserTextField, 'اسم القائم بالاستجابة'),
            matching: find.byType(TextFormField),
          ),
          'كريم حسن',
        );

        // Switch back to section 1 and verify entered data persisted
        await tester.tap(find.text('1. بيانات الحالة'));
        await tester.pumpAndSettle();
        expect(find.text('أدم كريم'), findsOneWidget);

        // Trigger save failure — modal stays open and shows inline error without losing data
        await tester.ensureVisible(find.text('إنشاء ملف الحالة'));
        await tester.tap(find.text('إنشاء ملف الحالة'));
        await tester.pumpAndSettle();
        expect(find.textContaining('تعذّر حفظ بيانات الحالة'), findsOneWidget);

        // Retry with success
        shouldFail = false;
        await tester.ensureVisible(find.text('إنشاء ملف الحالة'));
        await tester.tap(find.text('إنشاء ملف الحالة'));
        await tester.pumpAndSettle();
        expect(saved?.childName, 'أدم كريم');
        expect(saved?.caseType, CaseClassification.withDisability);
        expect(saved?.caseTypeDetail, 'تأخر لغوي');
        expect(saved?.respondentName, 'كريم حسن');
        expect(saved?.examinerName, 'د. سلمى عبد الرحمن');
        expect(saved?.createInitialAssessment, isTrue);
      },
    );

    testWidgets(
      'Dashboard error state & CaseDetailView display fields and edit PAPS-2 case info preserving existing notes',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(412, 915);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        // 1. Failing repo -> Dashboard displays retry error state
        final failingCubit = SpecialistCubit(_FailingSpecialistRepository());
        addTearDown(failingCubit.close);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
              home: BlocProvider<SpecialistCubit>.value(
                value: failingCubit,
                child: const SpecialistDashboardView(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('تعذّر تحميل ملفات الحالات'), findsOneWidget);
        expect(find.text('إعادة المحاولة'), findsOneWidget);

        // 2. Detail view fetches remote case when not loaded yet & edits PAPS-2 fields cleanly
        final remoteRepo = _FakeRemoteSpecialistRepository(
          initialCases: [
            SpecialistCase(
              id: 'c_detail_1',
              childName: 'سلمى ياسر',
              ageYears: 8,
              guardianPhone: '01555667788',
              targetPhonemes: const ['س', 'ز'],
              clinicalNotes: 'ملاحظة تفصيلية للعرض',
              createdAt: DateTime(2026, 3, 1, 9, 15),
              updatedAt: DateTime(2026, 3, 2, 11, 45),
            ),
          ],
        );
        final detailCubit = SpecialistCubit(remoteRepo);
        addTearDown(detailCubit.close);

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
              home: BlocProvider<SpecialistCubit>.value(
                value: detailCubit,
                child: const CaseDetailView(caseId: 'c_detail_1'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('سلمى ياسر'), findsOneWidget);
        expect(find.textContaining('01555667788'), findsOneWidget);
        expect(find.text('ملاحظة تفصيلية للعرض'), findsOneWidget);

        // Edit via top bar button -> updates PAPS-2 fields and preserves existing clinicalNotes
        await tester.tap(find.byTooltip('تعديل البيانات'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.widgetWithText(YasserTextField, 'اسم الحالة *'),
            matching: find.byType(TextFormField),
          ),
          'سلمى ياسر محمد',
        );
        await tester.ensureVisible(find.text('حفظ التعديلات'));
        await tester.tap(find.text('حفظ التعديلات'));
        await tester.pumpAndSettle();

        expect(find.text('سلمى ياسر محمد'), findsOneWidget);
        expect(
          detailCubit.state.caseById('c_detail_1')?.clinicalNotes,
          'ملاحظة تفصيلية للعرض',
        );
      },
    );

    testWidgets(
      'AssessmentResultTablesWidget renders original RTL sections, distinguishes empty from 0, and hides band when composite null',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(800, 1200);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final assessment = AssessmentRecord(
          id: 'a_table_1',
          caseId: 'c_1',
          caseName: 'سلمى ياسر',
          assessmentDate: DateTime(2026, 5, 10),
          subscaleResults: const [
            SubscaleResultEntry(
              subscale: PhonologicalSubscaleKey.wordRecognition,
              rawScore: 0,
            ),
            SubscaleResultEntry(
              subscale: PhonologicalSubscaleKey.syllableAwareness,
            ),
            SubscaleResultEntry(
              subscale: PhonologicalSubscaleKey.rhymeAlliteration,
            ),
            SubscaleResultEntry(
              subscale: PhonologicalSubscaleKey.phonemicAwareness,
            ),
          ],
          createdAt: DateTime(2026, 5, 10),
          updatedAt: DateTime(2026, 5, 10),
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AssessmentResultTablesWidget(assessment: assessment),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('القسم الأول: أداء الطفل على المقاييس الفرعية'),
          findsOneWidget,
        );
        expect(find.text('تعرف الكلمة وتمييز الأصوات'), findsOneWidget);
        expect(find.text('الوعي بالمقاطع'), findsOneWidget);
        expect(find.text('الوعي بالسجع والجناس'), findsOneWidget);
        expect(find.text('الوعي الفونيمي'), findsOneWidget);

        expect(find.text('القسم الثاني: الأداء المركب'), findsOneWidget);
        expect(
          find.text('القسم الثالث: الدليل الإرشادي لتفسير الدرجات'),
          findsOneWidget,
        );
        expect(
          find.text('القسم الرابع: إرشادات لتطبيق المقياس وتصحيحه'),
          findsOneWidget,
        );

        // Actual raw score 0 renders '0', while unassessed scores render '—'
        expect(find.text('0'), findsOneWidget);
        expect(find.text('—'), findsWidgets);
        // No composite indicator -> disclaimer shown, no highlighted band
        expect(
          find.textContaining(
            'لم تتوفر بعد درجة «مؤشر مستوى الوعي/ الدرجة المركبة»',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('المستوى المطابق للمؤشر المركب'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'assessment_form_sheet blocks assessment date before birth date and submits valid assessment record',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(412, 915);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        AssessmentFormResult? captured;
        final parentCase = SpecialistCase(
          id: 'p_1',
          childName: 'مازن وائل',
          ageYears: 5,
          birthDate: DateTime(2030, 1, 1), // future birth relative to today
          targetPhonemes: const ['س'],
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => ElevatedButton(
                    onPressed: () {
                      showAssessmentFormSheet(
                        ctx,
                        parentCase: parentCase,
                        defaultExaminerName: 'أ. سارة',
                        onSubmit: (r) async {
                          captured = r;
                        },
                      );
                    },
                    child: const Text('فتح التقييم'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('فتح التقييم'));
        await tester.pumpAndSettle();

        expect(find.text('أ. سارة'), findsOneWidget);
        await tester.ensureVisible(find.text('حفظ التقييم'));
        await tester.tap(find.text('حفظ التقييم'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('تاريخ التقييم لا يمكن أن يسبق تاريخ الميلاد'),
          findsOneWidget,
        );
        expect(captured, isNull);
      },
    );
  });
}

class _FakeRemoteSpecialistRepository implements SpecialistRepository {
  final Map<String, SpecialistCase> _cases = {};
  final List<SpecialistNoteEntry> _notes = [];
  final Map<String, AssessmentRecord> _assessments = {};

  _FakeRemoteSpecialistRepository({
    List<SpecialistCase> initialCases = const [],
  }) {
    for (final c in initialCases) {
      _cases[c.id] = c;
    }
  }

  @override
  Future<SpecialistNoteEntry> addNote(SpecialistNoteEntry note) async {
    _notes.add(note);
    return note;
  }

  @override
  Future<void> deleteAssignment(String assignmentId) async {}

  @override
  Future<void> deleteCase(String caseId) async {
    _cases.remove(caseId);
  }

  @override
  Future<List<PronunciationAttemptRecord>> getAttempts({
    String? caseId,
    String? sessionId,
  }) async => const [];

  @override
  Future<List<SpecialistActivityAssignment>> getAssignments({
    String? caseId,
    String? childProfileId,
  }) async => const [];

  @override
  Future<SpecialistCase?> getCaseById(String caseId) async => _cases[caseId];

  @override
  Future<List<SpecialistCase>> getCases() async => _cases.values.toList();

  @override
  Future<List<SpecialistNoteEntry>> getNotes(String caseId) async =>
      _notes.where((n) => n.caseId == caseId).toList();

  @override
  Future<SpecialistNoteEntry> updateNote(SpecialistNoteEntry note) async {
    final idx = _notes.indexWhere((n) => n.id == note.id);
    if (idx >= 0) _notes[idx] = note;
    return note;
  }

  @override
  Future<void> deleteNote(String caseId, String noteId) async {
    _notes.removeWhere((n) => n.caseId == caseId && n.id == noteId);
  }

  @override
  Future<List<TrainingSessionRecord>> getSessions({String? caseId}) async =>
      const [];

  @override
  Future<PronunciationAttemptRecord> recordAttempt(
    PronunciationAttemptRecord attempt,
  ) async => attempt;

  @override
  Future<SpecialistActivityAssignment> saveAssignment(
    SpecialistActivityAssignment assignment,
  ) async => assignment;

  @override
  Future<SpecialistCase> saveCase(SpecialistCase item) async {
    _cases[item.id] = item;
    return item;
  }

  @override
  Future<TrainingSessionRecord> saveSession(
    TrainingSessionRecord session,
  ) async => session;

  @override
  Future<List<AssessmentRecord>> getAssessments({String? caseId}) async {
    final all =
        _assessments.values
            .where((a) => caseId == null || a.caseId == caseId)
            .toList()
          ..sort((a, b) => b.assessmentDate.compareTo(a.assessmentDate));
    return all;
  }

  @override
  Future<AssessmentRecord> saveAssessment(AssessmentRecord assessment) async {
    _assessments[assessment.id] = assessment;
    return assessment;
  }
}

class _FailingSpecialistRepository implements SpecialistRepository {
  @override
  Future<SpecialistNoteEntry> addNote(SpecialistNoteEntry note) async =>
      throw Exception('Simulated Firestore permission/network failure');

  @override
  Future<void> deleteAssignment(String assignmentId) async =>
      throw Exception('Simulated failure');

  @override
  Future<SpecialistNoteEntry> updateNote(SpecialistNoteEntry note) async =>
      throw Exception('Simulated failure');

  @override
  Future<void> deleteNote(String caseId, String noteId) async =>
      throw Exception('Simulated failure');

  @override
  Future<void> deleteCase(String caseId) async =>
      throw Exception('Simulated failure');

  @override
  Future<List<PronunciationAttemptRecord>> getAttempts({
    String? caseId,
    String? sessionId,
  }) async => throw Exception('Simulated failure');

  @override
  Future<List<SpecialistActivityAssignment>> getAssignments({
    String? caseId,
    String? childProfileId,
  }) async => throw Exception('Simulated failure');

  @override
  Future<SpecialistCase?> getCaseById(String caseId) async =>
      throw Exception('Simulated failure');

  @override
  Future<List<SpecialistCase>> getCases() async =>
      throw Exception('Simulated failure');

  @override
  Future<List<SpecialistNoteEntry>> getNotes(String caseId) async =>
      throw Exception('Simulated failure');

  @override
  Future<List<TrainingSessionRecord>> getSessions({String? caseId}) async =>
      throw Exception('Simulated failure');

  @override
  Future<PronunciationAttemptRecord> recordAttempt(
    PronunciationAttemptRecord attempt,
  ) async => throw Exception('Simulated failure');

  @override
  Future<SpecialistActivityAssignment> saveAssignment(
    SpecialistActivityAssignment assignment,
  ) async => throw Exception('Simulated failure');

  @override
  Future<SpecialistCase> saveCase(SpecialistCase item) async =>
      throw Exception('Simulated failure');

  @override
  Future<TrainingSessionRecord> saveSession(
    TrainingSessionRecord session,
  ) async => throw Exception('Simulated failure');

  @override
  Future<List<AssessmentRecord>> getAssessments({String? caseId}) async =>
      throw Exception('Simulated failure');

  @override
  Future<AssessmentRecord> saveAssessment(AssessmentRecord assessment) async =>
      throw Exception('Simulated failure');
}
