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
  });

  group('Intake Form Sheet, Dashboard, and Case Detail widgets', () {
    testWidgets(
      'case_form_sheet preserves inputs across sections, shows clinicalNotes on edit, and shows inline save errors',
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
                        existingCase: SpecialistCase(
                          id: 'edit_1',
                          childName: 'أدم كريم',
                          ageYears: 6,
                          guardianPhone: '01000000001',
                          targetPhonemes: const ['ر'],
                          clinicalNotes: 'ملاحظة سابقة',
                          createdAt: DateTime(2026, 1, 1),
                          updatedAt: DateTime(2026, 1, 2),
                        ),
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

        // Switch to section 2 (Phonemes & Clinical Notes) — must work even in edit mode
        await tester.tap(find.text('2. الأصوات والملاحظات'));
        await tester.pumpAndSettle();
        expect(find.text('ملاحظة سابقة'), findsOneWidget);

        await tester.enterText(
          find.descendant(
            of: find.widgetWithText(
              YasserTextField,
              'ملاحظات ملف الحالة (اختياري)',
            ),
            matching: find.byType(TextFormField),
          ),
          'ملاحظة محدثة في التعديل',
        );

        // Switch back to section 1 and verify entered data persisted, then back to 2
        await tester.tap(find.text('1. بيانات الطفل'));
        await tester.pumpAndSettle();
        expect(find.text('أدم كريم'), findsOneWidget);

        // Trigger save failure — modal stays open and shows inline error without losing data
        await tester.ensureVisible(find.text('حفظ التعديلات'));
        await tester.tap(find.text('حفظ التعديلات'));
        await tester.pumpAndSettle();
        expect(find.textContaining('تعذّر حفظ بيانات الحالة'), findsOneWidget);

        // Retry with success
        shouldFail = false;
        await tester.ensureVisible(find.text('حفظ التعديلات'));
        await tester.tap(find.text('حفظ التعديلات'));
        await tester.pumpAndSettle();
        expect(saved?.clinicalNotes, 'ملاحظة محدثة في التعديل');
      },
    );

    testWidgets(
      'Dashboard error state & CaseDetailView display all fields and edit clinicalNotes',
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

        // 2. Detail view fetches remote case when not loaded yet & shows all fields + edits notes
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

        // Edit via top bar button & verify clinicalNotes persists
        await tester.tap(find.byTooltip('تعديل البيانات'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2. الأصوات والملاحظات'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.widgetWithText(
              YasserTextField,
              'ملاحظات ملف الحالة (اختياري)',
            ),
            matching: find.byType(TextFormField),
          ),
          'تم تعديل الملاحظات الإكلينيكية بنجاح',
        );
        await tester.tap(find.text('حفظ التعديلات'));
        await tester.pumpAndSettle();

        expect(
          find.text('تم تعديل الملاحظات الإكلينيكية بنجاح'),
          findsOneWidget,
        );
        expect(
          detailCubit.state.caseById('c_detail_1')?.clinicalNotes,
          'تم تعديل الملاحظات الإكلينيكية بنجاح',
        );
      },
    );
  });
}

class _FakeRemoteSpecialistRepository implements SpecialistRepository {
  final Map<String, SpecialistCase> _cases = {};
  final List<SpecialistNoteEntry> _notes = [];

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
}

class _FailingSpecialistRepository implements SpecialistRepository {
  @override
  Future<SpecialistNoteEntry> addNote(SpecialistNoteEntry note) async =>
      throw Exception('Simulated Firestore permission/network failure');

  @override
  Future<void> deleteAssignment(String assignmentId) async =>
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
}
