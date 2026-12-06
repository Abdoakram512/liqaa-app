import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import 'auth_repo.dart';

/// Only Firebase credentials and server claims establish a session.
class AccountSession extends ChangeNotifier {
  UserModel? user;
  Future<void> Function()? onAccountChanged;

  Future<void> setUser(UserModel? value) async {
    final changed = user?.id != value?.id || user?.role != value?.role;
    user = value;
    if (changed) await onAccountChanged?.call();
    notifyListeners();
  }
}

class FirebaseAuthRepo implements AuthRepo {
  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;
  final AccountSession session;
  StreamSubscription<User?>? _subscription;
  int _generation = 0;

  FirebaseAuthRepo(this.auth, this.firestore, this.session) {
    _subscription = auth?.authStateChanges().listen((user) {
      if (user == null && session.user != null) {
        _generation++;
        unawaited(session.setUser(null));
      }
    });
  }

  static const unavailable =
      'تعذر الاتصال بخدمة الحسابات. تحقق من إعداد Firebase والاتصال.';

  Future<AuthResult<T>> _run<T>(Future<T> Function() action) async {
    if (auth == null || firestore == null) {
      return const AuthResult.failure(unavailable);
    }
    try {
      return AuthResult.success(await action());
    } on FirebaseAuthException catch (e) {
      return AuthResult.failure(switch (e.code) {
        'weak-password' => 'كلمة المرور ضعيفة.',
        'invalid-email' => 'أدخل بريدًا إلكترونيًا صحيحًا.',
        'email-already-in-use' => 'البريد الإلكتروني مستخدم بالفعل.',
        'too-many-requests' => 'محاولات كثيرة. حاول لاحقًا.',
        _ => 'تعذرت المصادقة. تحقق من البيانات والاتصال.',
      });
    } catch (_) {
      return const AuthResult.failure(unavailable);
    }
  }

  UserRole _parseClaimRole(dynamic claim) => switch (claim) {
    'admin' => UserRole.admin,
    'specialist' => UserRole.specialist,
    'parent' => UserRole.parent,
    _ => UserRole.child,
  };

  UserRole? _parseRequestedRole(dynamic raw) => switch (raw) {
    'specialist' => UserRole.specialist,
    'parent' => UserRole.parent,
    'admin' => UserRole.admin,
    'child' => UserRole.child,
    _ => null,
  };

  Future<UserModel> _profile(User user, int generation) async {
    // Server-only profile reads fail closed rather than authorize from disk cache.
    final token = await user.getIdTokenResult(true);
    final document = await firestore!
        .collection('profiles')
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));
    final data = document.data();
    if (data == null) throw StateError('Missing profile');
    final claimRole = _parseClaimRole(token.claims?['role']);
    final requestedRole = _parseRequestedRole(data['requestedRole']);
    var effectiveRole = claimRole;

    SpecialistApplicationStatus? applicationStatus;
    if (claimRole != UserRole.admin &&
        (requestedRole == UserRole.specialist ||
            claimRole == UserRole.specialist)) {
      if (claimRole == UserRole.specialist) {
        applicationStatus = SpecialistApplicationStatus.approved;
      }
      try {
        final appDoc = await firestore!
            .collection('specialist_applications')
            .doc(user.uid)
            .get(const GetOptions(source: Source.server));
        final rawStatus = appDoc.data()?['status'] as String?;
        if (rawStatus != null) {
          applicationStatus = SpecialistApplicationStatus.values.firstWhere(
            (s) => s.name == rawStatus,
            orElse: () => SpecialistApplicationStatus.incomplete,
          );
          if (applicationStatus == SpecialistApplicationStatus.approved) {
            // Server-enforced Firestore rules guarantee only a verified admin
            // can write status == 'approved' on specialist_applications/{uid}.
            effectiveRole = UserRole.specialist;
          } else if (applicationStatus ==
              SpecialistApplicationStatus.rejected) {
            effectiveRole = UserRole.child;
          }
        } else if (claimRole != UserRole.specialist) {
          applicationStatus = SpecialistApplicationStatus.incomplete;
        }
      } catch (_) {
        // Best-effort status lookup; claim-based authorization stays isolated.
      }
    }

    final profile = UserModel(
      id: user.uid,
      email: user.email ?? '',
      name: data['name'] as String,
      organization: data['organization'] as String?,
      role: effectiveRole,
      requestedRole: requestedRole,
      applicationStatus: applicationStatus,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
    if (generation != _generation || auth!.currentUser?.uid != user.uid) {
      throw StateError('Session changed');
    }
    await session.setUser(profile);
    return profile;
  }

  @override
  Future<AuthResult<UserModel>> login({
    required String identity,
    required String password,
    UserRole? preferredRole,
  }) async {
    final generation = ++_generation;
    final result = await _run(() async {
      final credential = await auth!.signInWithEmailAndPassword(
        email: identity.trim(),
        password: password,
      );
      return _profile(credential.user!, generation);
    });
    if (!result.isSuccess) await logout();
    return result;
  }

  @override
  Future<AuthResult<UserModel>> register({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.child,
    String? organization,
  }) async {
    if (name.trim().isEmpty) return const AuthResult.failure('أدخل الاسم.');
    final generation = ++_generation;
    final result = await _run(() async {
      final credential = await auth!.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      if (generation != _generation) throw StateError('Session changed');
      // A requested role is profile metadata, never an authorization grant.
      await firestore!.collection('profiles').doc(credential.user!.uid).set({
        'name': name.trim(),
        'requestedRole': role.name,
        'organization': organization?.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return _profile(credential.user!, generation);
    });
    // Account creation may have succeeded while profile creation failed. Do not
    // invent success or silently delete an account; surface failure and sign out.
    if (!result.isSuccess) await logout();
    return result;
  }

  @override
  Future<AuthResult<bool>> sendPasswordReset({required String email}) =>
      _run(() async {
        await auth!.sendPasswordResetEmail(email: email.trim());
        return true;
      });

  @override
  Future<AuthResult<bool>> verifyOtp({
    required String email,
    required String otp,
  }) async => const AuthResult.failure(
    'استعادة كلمة المرور تتم عبر الرابط الرسمي في بريدك، وليس رمز OTP.',
  );

  @override
  Future<AuthResult<bool>> resetPassword({
    required String email,
    required String newPassword,
  }) async => const AuthResult.failure(
    'افتح رابط Firebase في بريدك لتعيين كلمة المرور.',
  );

  @override
  Future<UserModel?> getCurrentUser() async {
    final user = auth?.currentUser;
    if (user == null) return null;
    final generation = _generation;
    final result = await _run(() => _profile(user, generation));
    if (!result.isSuccess) await logout();
    return result.data;
  }

  @override
  Future<AuthResult<UserModel>> refreshSession() async {
    final user = auth?.currentUser;
    if (auth == null || firestore == null || user == null) {
      return const AuthResult.failure(unavailable);
    }
    final generation = _generation;
    return _run(() => _profile(user, generation));
  }

  @override
  Future<void> logout() async {
    _generation++;
    await session.setUser(null);
    await auth?.signOut();
  }

  Future<void> dispose() async => _subscription?.cancel();
}
