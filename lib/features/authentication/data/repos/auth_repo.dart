import '../models/user_model.dart';

/// Result type representing either a success value or a friendly error message.
class AuthResult<T> {
  final T? data;
  final String? error;
  final bool isSuccess;

  const AuthResult.success(this.data) : error = null, isSuccess = true;

  const AuthResult.failure(this.error) : data = null, isSuccess = false;
}

abstract class AuthRepo {
  Future<AuthResult<UserModel>> login({
    required String identity,
    required String password,
    UserRole? preferredRole,
  });

  Future<AuthResult<UserModel>> register({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.child,
    String? organization,
  });

  Future<AuthResult<bool>> sendPasswordReset({required String email});

  Future<AuthResult<bool>> verifyOtp({
    required String email,
    required String otp,
  });

  Future<AuthResult<bool>> resetPassword({
    required String email,
    required String newPassword,
  });

  Future<void> logout();

  Future<UserModel?> getCurrentUser();

  Future<AuthResult<UserModel>> refreshSession();
}
