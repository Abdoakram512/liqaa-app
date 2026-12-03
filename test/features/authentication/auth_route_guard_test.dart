import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/core/routing/auth_route_guard.dart';
import 'package:liqaa_app/features/authentication/data/models/user_model.dart';

void main() {
  UserModel user(UserRole role) => UserModel(
    id: 'a',
    name: 'Synthetic',
    email: 'a@example.invalid',
    role: role,
    createdAt: DateTime(2026),
  );
  test('signed out deep links and routes after logout return to login', () {
    for (final path in [
      '/home',
      '/profile-setup',
      '/activity/game',
      '/game',
      '/specialist',
      '/specialist/cases/private',
      '/ai-lab',
    ]) {
      expect(authRedirect(Uri.parse(path), null), '/login');
    }
  });
  test('child and parent cannot open specialist or case-linked training', () {
    for (final role in [UserRole.child, UserRole.parent]) {
      for (final path in [
        '/specialist',
        '/specialist/cases/private',
        '/game?caseId=private',
      ]) {
        expect(authRedirect(Uri.parse(path), user(role)), '/home');
      }
    }
    expect(
      authRedirect(Uri.parse('/specialist'), user(UserRole.specialist)),
      null,
    );
    expect(authRedirect(Uri.parse('/home'), user(UserRole.child)), null);
  });
  test('legacy fake reset paths cannot be opened directly', () {
    expect(
      authRedirect(Uri.parse('/otp-verification'), null),
      '/forgot-password',
    );
    expect(
      authRedirect(Uri.parse('/reset-password'), null),
      '/forgot-password',
    );
  });

  test('specialist applicant and admin routes enforce claim boundaries', () {
    final pendingSpecialist = UserModel(
      id: 'p1',
      name: 'Pending Spec',
      email: 'p@example.invalid',
      role: UserRole.child,
      requestedRole: UserRole.specialist,
      applicationStatus: SpecialistApplicationStatus.pending,
      createdAt: DateTime(2026),
    );
    expect(
      authRedirect(Uri.parse('/specialist'), pendingSpecialist),
      '/specialist/application',
    );
    expect(
      authRedirect(Uri.parse('/specialist/application'), pendingSpecialist),
      null,
    );
    expect(
      authRedirect(Uri.parse('/admin/specialists'), pendingSpecialist),
      '/home',
    );
    expect(
      authRedirect(
        Uri.parse('/specialist/application'),
        user(UserRole.specialist),
      ),
      '/specialist',
    );
    expect(
      authRedirect(Uri.parse('/admin/specialists'), user(UserRole.specialist)),
      '/specialist',
    );
    expect(
      authRedirect(Uri.parse('/admin/specialists'), user(UserRole.admin)),
      null,
    );
    expect(postAuthRouteForUser(pendingSpecialist), '/specialist/application');
    expect(postAuthRouteForUser(user(UserRole.specialist)), '/specialist');
    expect(postAuthRouteForUser(user(UserRole.admin)), '/admin/specialists');
  });
}
