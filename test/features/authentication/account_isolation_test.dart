import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:liqaa_app/app/dependency_injection/service_locator.dart';
import 'package:liqaa_app/features/authentication/data/repos/firebase_auth_repo.dart';
import 'package:liqaa_app/features/authentication/data/models/user_model.dart';
import 'package:liqaa_app/features/world/presentation/cubits/child_world_cubit.dart';
import 'package:liqaa_app/features/home/data/child_progress_service.dart';
import 'package:liqaa_app/features/world/data/child_world_repository.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/cubits/specialist_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'account switches discard loaded cubits and logout exposes no previous child',
    () async {
      await setupServiceLocator();
      try {
        final session = sl<AccountSession>();
        UserModel user(String uid) => UserModel(
          id: uid,
          name: uid,
          email: '$uid@example.invalid',
          createdAt: DateTime(2026),
        );
        await session.setUser(user('alice'));
        final old = sl<ChildWorldCubit>();
        await old.updateActiveProfile(displayName: 'Alice private synthetic');
        await session.setUser(user('bob'));
        expect(old.isClosed, true);
        expect(
          sl<ChildWorldCubit>().state.activeProfile.displayName,
          isNot('Alice private synthetic'),
        );
        await session.setUser(null);
        expect(
          sl<ChildWorldCubit>().state.activeProfile.displayName,
          isNot('Alice private synthetic'),
        );
      } finally {
        await sl.reset();
      }
    },
  );
  test(
    'new account ignores legacy children and progress; two accounts remain isolated',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final legacy = ChildWorldRepository(prefs);
      await legacy.saveProfiles([
        legacy.loadProfiles().first.copyWith(displayName: 'Legacy synthetic'),
      ]);
      final alice = ChildWorldRepository(prefs, accountId: 'alice');
      final bob = ChildWorldRepository(prefs, accountId: 'bob');
      expect(alice.loadProfiles().first.displayName, isNot('Legacy synthetic'));
      await alice.saveProfiles([
        alice.loadProfiles().first.copyWith(displayName: 'Alice synthetic'),
      ]);
      expect(bob.loadProfiles().first.displayName, isNot('Alice synthetic'));
      expect(
        ChildWorldRepository(
          prefs,
          accountId: 'alice',
        ).loadProfiles().first.displayName,
        'Alice synthetic',
      );
      final a = ChildProgressService(prefs, accountId: 'alice');
      await a.recordCompletedSession();
      final b = ChildProgressService(prefs, accountId: 'bob');
      expect(b.snapshot.completedSessions, 0);
      expect(
        ChildProgressService(
          prefs,
          accountId: 'alice',
        ).snapshot.completedSessions,
        1,
      );
      expect(ChildProgressService(prefs).snapshot.completedSessions, 0);
      a.dispose();
      b.dispose();
    },
  );
  test(
    'specialist cases are scoped to the signed in account, legacy stays unclaimed',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final legacy = SpecialistCubit(SpecialistLocalRepository(prefs));
      await legacy.createCase(
        childName: 'Legacy synthetic',
        ageYears: 6,
        targetPhonemes: [],
      );
      final aliceRepo = SpecialistLocalRepository(prefs, accountId: 'alice');
      final alice = SpecialistCubit(aliceRepo);
      final bob = SpecialistLocalRepository(prefs, accountId: 'bob');
      expect(await aliceRepo.getCases(), isEmpty);
      await alice.createCase(
        childName: 'Alice synthetic',
        ageYears: 6,
        targetPhonemes: [],
      );
      expect(await bob.getCases(), isEmpty);
      expect(
        (await SpecialistLocalRepository(
          prefs,
          accountId: 'alice',
        ).getCases()).length,
        1,
      );
      expect(
        (await SpecialistLocalRepository(prefs).getCases()).single.childName,
        'Legacy synthetic',
      );
      await legacy.close();
      await alice.close();
    },
  );
}
