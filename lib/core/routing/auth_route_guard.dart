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
    AppRoutes.about,
    AppRoutes.auth,
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
  };
  if (public.contains(path)) return null;
  if (user == null) return AppRoutes.login;
  if (path == AppRoutes.specialistApplication) {
    if (user.role == UserRole.specialist) {
      return AppRoutes.specialistDashboard;
    }
    if (user.role == UserRole.admin) {
      return AppRoutes.adminSpecialists;
    }
    return null;
  }
  if (path.startsWith('/admin') && user.role != UserRole.admin) {
    return user.role == UserRole.specialist
        ? AppRoutes.specialistDashboard
        : AppRoutes.home;
  }
  if ((path.startsWith('/specialist') ||
          uri.queryParameters.containsKey('caseId')) &&
      user.role != UserRole.specialist) {
    if (path.startsWith('/specialist') &&
        user.requestedRole == UserRole.specialist) {
      return AppRoutes.specialistApplication;
    }
    return AppRoutes.home;
  }
  return null;
}

String postAuthRouteForUser(UserModel user) {
  if (user.role == UserRole.admin) return AppRoutes.adminSpecialists;
  if (user.role == UserRole.specialist) return AppRoutes.specialistDashboard;
  if (user.requestedRole == UserRole.specialist) {
    return AppRoutes.specialistApplication;
  }
  return AppRoutes.home;
}
