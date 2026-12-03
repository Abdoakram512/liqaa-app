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
}
