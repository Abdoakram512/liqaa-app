import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local repository that simulates a network round trip on every notes read.
class _SlowNotesRepository extends SpecialistLocalRepository {
  _SlowNotesRepository(super.prefs);

  static const latency = Duration(milliseconds: 40);
  int inFlight = 0;
  int maxInFlight = 0;

  @override
  Future<List<SpecialistNoteEntry>> getNotes(String caseId) async {
    inFlight++;
    if (inFlight > maxInFlight) maxInFlight = inFlight;
    await Future<void>.delayed(latency);
    inFlight--;
    return super.getNotes(caseId);
  }
}

void main() {
  test('loadWorkspace reads every case\'s notes concurrently', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = _SlowNotesRepository(prefs);
    final cubit = SpecialistCubit(repo);
    addTearDown(cubit.close);

    const caseCount = 20;
    for (int i = 0; i < caseCount; i++) {
      final created = await cubit.createCase(
        childName: 'طفل $i',
        targetPhonemes: const ['ر'],
      );
      await cubit.addCaseNote(caseId: created.id, content: 'ملاحظة $i');
    }

    repo.maxInFlight = 0;
    final sw = Stopwatch()..start();
    await cubit.loadWorkspace();
    sw.stop();
    // ignore: avoid_print
    print(
      '[WORKSPACE] $caseCount cases, ${_SlowNotesRepository.latency.inMilliseconds}ms/notes read: '
      'loadWorkspace=${sw.elapsedMilliseconds}ms, maxConcurrentNotesReads=${repo.maxInFlight}',
    );

    expect(cubit.state.allCases, hasLength(caseCount));
    for (final c in cubit.state.allCases) {
      expect(cubit.state.notesByCase[c.id], hasLength(1), reason: c.id);
    }
    expect(repo.maxInFlight, caseCount);
  });
}
