import '../../features/authentication/data/models/user_model.dart';
import 'app_routes.dart';

String? authRedirect(Uri uri, UserModel? user) {
  final path = uri.path;
  if (path == AppRoutes.otpVerification || path == AppRoutes.resetPassword) {
    return AppRoutes.forgotPassword;
  }
  const public = {
    AppRoutes.splash,
    AppRoutes.onboarding,
    AppRoutes.auth,
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
  };
  if (public.contains(path)) return null;
  if (user == null) return AppRoutes.login;
  if ((path.startsWith('/specialist') ||
          uri.queryParameters.containsKey('caseId')) &&
      user.role != UserRole.specialist) {
    return AppRoutes.home;
  }
  return null;
}
