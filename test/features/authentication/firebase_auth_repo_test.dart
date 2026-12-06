// Mocktail test doubles for sealed FlutterFire SDK interfaces.
// ignore_for_file: subtype_of_sealed_class
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:liqaa_app/features/authentication/data/models/user_model.dart';
import 'package:liqaa_app/features/authentication/data/repos/firebase_auth_repo.dart';

class Auth extends Mock implements FirebaseAuth {}

class Store extends Mock implements FirebaseFirestore {}

class Account extends Mock implements User {}

class Credential extends Mock implements UserCredential {}

class Token extends Mock implements IdTokenResult {}

class Profiles extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class Profile extends Mock implements DocumentReference<Map<String, dynamic>> {}

class Snapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

void main() {
  late Auth auth;
  late Account user;
  late Store store;
  late Profile profile;
  late Token token;
  late AccountSession session;
  late FirebaseAuthRepo repo;
  setUp(() {
    auth = Auth();
    user = Account();
    store = Store();
    profile = Profile();
    token = Token();
    session = AccountSession();
    final profiles = Profiles();
    final snapshot = Snapshot();
    final credential = Credential();
    when(() => auth.authStateChanges()).thenAnswer((_) => const Stream.empty());
    when(() => auth.currentUser).thenReturn(user);
    when(() => auth.signOut()).thenAnswer((_) async {});
    when(() => user.uid).thenReturn('alice');
    when(() => user.email).thenReturn('alice@example.invalid');
    when(() => user.getIdTokenResult(true)).thenAnswer((_) async => token);
    when(() => token.claims).thenReturn({});
    when(() => store.collection('profiles')).thenReturn(profiles);
    when(() => profiles.doc('alice')).thenReturn(profile);
    when(
      () => profile.get(const GetOptions(source: Source.server)),
    ).thenAnswer((_) async => snapshot);
    when(() => snapshot.data()).thenReturn({
      'name': 'Alice',
      'requestedRole': 'specialist',
      'role': 'specialist',
      'createdAt': Timestamp.fromMillisecondsSinceEpoch(0),
    });
    when(() => credential.user).thenReturn(user);
    when(
      () => auth.signInWithEmailAndPassword(
        email: 'alice@example.invalid',
        password: 'correct',
      ),
    ).thenAnswer((_) async => credential);
    repo = FirebaseAuthRepo(auth, store, session);
  });
  tearDown(() async {
    await repo.dispose();
    session.dispose();
  });
  test(
    'client preference and profile role cannot escalate authorization',
    () async {
      final result = await repo.login(
        identity: 'alice@example.invalid',
        password: 'correct',
        preferredRole: UserRole.specialist,
      );
      expect(result.isSuccess, true);
      expect(result.data!.role, UserRole.child);
      expect(session.user!.token, isNull);
    },
  );
  test('only a server claim grants specialist or admin role', () async {
    when(() => token.claims).thenReturn({'role': 'specialist'});
    expect((await repo.getCurrentUser())!.role, UserRole.specialist);
    when(() => token.claims).thenReturn({'role': 'admin'});
    expect((await repo.refreshSession()).data!.role, UserRole.admin);
  });
  test(
    'server-approved specialist_applications doc grants specialist role on Spark',
    () async {
      final apps = Profiles();
      final appDoc = Profile();
      final appSnap = Snapshot();
      when(() => store.collection('specialist_applications')).thenReturn(apps);
      when(() => apps.doc('alice')).thenReturn(appDoc);
      when(
        () => appDoc.get(const GetOptions(source: Source.server)),
      ).thenAnswer((_) async => appSnap);

      // Pending application stays child (unapproved).
      when(() => appSnap.data()).thenReturn({'status': 'pending'});
      final pending = await repo.getCurrentUser();
      expect(pending!.role, UserRole.child);
      expect(pending.applicationStatus, SpecialistApplicationStatus.pending);

      // Admin-approved application promotes to specialist via server read.
      when(() => appSnap.data()).thenReturn({'status': 'approved'});
      final approved = (await repo.refreshSession()).data!;
      expect(approved.role, UserRole.specialist);
      expect(approved.applicationStatus, SpecialistApplicationStatus.approved);

      // Admin rejection immediately revokes specialist access even with stale claim.
      when(() => token.claims).thenReturn({'role': 'specialist'});
      when(() => appSnap.data()).thenReturn({'status': 'rejected'});
      final rejected = (await repo.refreshSession()).data!;
      expect(rejected.role, UserRole.child);
      expect(rejected.applicationStatus, SpecialistApplicationStatus.rejected);
    },
  );
  test(
    'registration stores requested role without writing authorization or tokens',
    () async {
      final credential = Credential();
      when(() => credential.user).thenReturn(user);
      when(
        () => auth.createUserWithEmailAndPassword(
          email: 'new@example.invalid',
          password: 'correct',
        ),
      ).thenAnswer((_) async => credential);
      when(() => profile.set(any())).thenAnswer((_) async {});
      final result = await repo.register(
        name: 'Synthetic',
        email: 'new@example.invalid',
        password: 'correct',
        role: UserRole.specialist,
      );
      expect(result.isSuccess, true);
      expect(result.data!.role, UserRole.child);
      final written =
          verify(() => profile.set(captureAny())).captured.single
              as Map<String, dynamic>;
      expect(written['requestedRole'], 'specialist');
      expect(written.containsKey('role'), false);
      expect(written.containsKey('token'), false);
    },
  );
  test('wrong password fails and clears session', () async {
    when(
      () => auth.signInWithEmailAndPassword(
        email: 'alice@example.invalid',
        password: 'bad',
      ),
    ).thenThrow(FirebaseAuthException(code: 'invalid-credential'));
    expect(
      (await repo.login(
        identity: 'alice@example.invalid',
        password: 'bad',
      )).isSuccess,
      false,
    );
    expect(session.user, isNull);
    verify(() => auth.signOut()).called(1);
  });
  test('missing server profile fails closed and signs out', () async {
    when(
      () => profile.get(const GetOptions(source: Source.server)),
    ).thenThrow(StateError('offline'));
    expect(await repo.getCurrentUser(), isNull);
    expect(session.user, isNull);
  });
  test(
    'reset uses real email API and rejects OTP and password-only bypass',
    () async {
      when(
        () => auth.sendPasswordResetEmail(email: 'alice@example.invalid'),
      ).thenAnswer((_) async {});
      expect(
        (await repo.sendPasswordReset(
          email: 'alice@example.invalid',
        )).isSuccess,
        true,
      );
      verify(
        () => auth.sendPasswordResetEmail(email: 'alice@example.invalid'),
      ).called(1);
      expect(
        (await repo.verifyOtp(
          email: 'alice@example.invalid',
          otp: '1234',
        )).isSuccess,
        false,
      );
      expect(
        (await repo.resetPassword(
          email: 'alice@example.invalid',
          newPassword: 'new',
        )).isSuccess,
        false,
      );
    },
  );
  test('logout clears current account and calls Firebase signOut', () async {
    await repo.getCurrentUser();
    await repo.logout();
    expect(session.user, isNull);
    verify(() => auth.signOut()).called(1);
  });
  test('unconfigured Firebase never succeeds', () async {
    final unavailable = FirebaseAuthRepo(null, null, AccountSession());
    expect(
      (await unavailable.login(
        identity: 'x@y.z',
        password: 'anything',
      )).isSuccess,
      false,
    );
    expect(
      (await unavailable.register(
        name: 'A',
        email: 'x@y.z',
        password: 'anything',
      )).isSuccess,
      false,
    );
    expect(
      (await unavailable.sendPasswordReset(email: 'x@y.z')).isSuccess,
      false,
    );
  });
}
