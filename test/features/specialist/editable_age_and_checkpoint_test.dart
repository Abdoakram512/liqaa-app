import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:liqaa_app/features/specialist/presentation/widgets/assessment_form_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FlakyCloudRepo extends SpecialistLocalRepository {
  bool failNextSave = false;
  int saveCalls = 0;

  _FlakyCloudRepo(super.prefs) : super(accountId: 'spec_test');

  @override
  Future<AssessmentRecord> saveAssessment(AssessmentRecord assessment) async {
    saveCalls += 1;
    if (failNextSave) {
      throw StateError('Simulated network outage');
    }
    return super.saveAssessment(assessment);
  }
}

void main() {
  testWidgets(
    'AssessmentFormSheet preserves manual 3-field age edits and supports recalculation',
    (tester) async {
      final parent = SpecialistCase(
        id: 'c1',
        childName: 'ياسين أحمد',
        ageYears: 6,
        birthDate: DateTime(2020, 3, 10),
        targetPhonemes: const ['س'],
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      final existing = AssessmentRecord(
        id: 'a1',
        caseId: 'c1',
        caseName: 'ياسين أحمد',
        assessmentDate: DateTime(2026, 6, 15),
        birthDate: DateTime(2020, 3, 10),
        chronologicalAge: const ChronologicalAge(years: 6, months: 3, days: 5),
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      AssessmentFormResult? submitted;

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      submitted = await showAssessmentFormSheet(
                        ctx,
                        parentCase: parent,
                        existingAssessment: existing,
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

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // Pre-populated 3 editable age fields (days=5, months=3, years=6)
      final fields = find.byType(TextFormField);
      // Edit years field manually (index 3: caseName=0, days=1, months=2, years=3)
      await tester.enterText(fields.at(3), '7');
      await tester.pumpAndSettle();

      expect(find.text('معدّل يدويًا'), findsOneWidget);

      await tester.ensureVisible(find.text('حفظ تعديل التقييم'));
      await tester.tap(find.text('حفظ تعديل التقييم'));
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!.ageManuallyEdited, true);
      expect(
        submitted!.chronologicalAge,
        const ChronologicalAge(years: 7, months: 3, days: 5),
      );
    },
  );

  test(
    'SpecialistCubit preserves local assessment checkpoints when cloud sync fails and recovers on load',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = _FlakyCloudRepo(prefs);
      final draftStore = SpecialistLocalRepository(
        prefs,
        accountId: 'spec_test',
      );
      final cubit = SpecialistCubit(repo, localDraftStore: draftStore);
      addTearDown(cubit.close);

      await repo.saveCase(
        SpecialistCase(
          id: 'case_cp',
          childName: 'مريم',
          ageYears: 5,
          targetPhonemes: const ['س'],
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );

      final draft = AssessmentRecord(
        id: 'assess_cp',
        caseId: 'case_cp',
        caseName: 'مريم',
        assessmentDate: DateTime(2026, 12, 3),
        completionStatus: AssessmentCompletionStatus.inProgress,
        currentItemIndex: 3,
        itemResponses: [
          SubscaleItemResponse(
            itemId: 's1_d1_01',
            dimensionId: 'd1',
            examinerScore: 1,
            updatedAt: DateTime(2026, 12, 3, 12),
          ),
        ],
        createdAt: DateTime(2026, 12, 3),
        updatedAt: DateTime(2026, 12, 3, 12),
      );

      // Simulate outage -> local draft is retained and syncState == syncFailed
      repo.failNextSave = true;
      final failedState = await cubit.saveAssessmentProgress(draft);
      expect(failedState, AssessmentSyncState.syncFailed);
      expect(
        (await draftStore.getAssessmentDraft('assess_cp'))?.currentItemIndex,
        3,
      );

      // Re-open case in a fresh cubit -> local draft recovers seamlessly
      final cubit2 = SpecialistCubit(repo, localDraftStore: draftStore);
      addTearDown(cubit2.close);
      await cubit2.loadCaseById('case_cp');
      final recovered = cubit2.state.assessmentsForCase('case_cp').single;
      expect(recovered.currentItemIndex, 3);
      expect(
        cubit2.state.syncStateForAssessment('assess_cp'),
        AssessmentSyncState.localRetained,
      );

      // Subsequent save when online clears pending draft and updates remote
      repo.failNextSave = false;
      await cubit2.saveAssessmentProgress(
        recovered.copyWith(currentItemIndex: 6),
      );
      expect(await draftStore.getAssessmentDraft('assess_cp'), isNull);
    },
  );
}
