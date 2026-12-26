import 'package:go_router/go_router.dart';

import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/reset_password_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/medicines/medicine_detail_screen.dart';
import '../../features/medicines/medicine_form_screen.dart';
import '../../features/medicines/medicines_list_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/notification_help_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/shell/app_shell.dart';
import '../../providers/auth_provider.dart';
import '../config/env.dart';
import '../widgets/missing_config_screen.dart';

/// Named route paths for DoseMate.
abstract final class AppRoutes {
  static const String setup = '/setup';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String home = '/home';
  static const String medicines = '/medicines';
  static const String addMedicine = '/medicines/add';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String notificationHelp = '/profile/notifications';

  static String medicineDetail(String id) => '/medicines/$id';
  static String editMedicine(String id) => '/medicines/$id/edit';
}

/// Builds the application router once outside widget `build` methods.
GoRouter createAppRouter({required AppEnv env, AuthProvider? authProvider}) {
  return GoRouter(
    initialLocation: env.isValid ? AppRoutes.login : AppRoutes.setup,
    refreshListenable: authProvider,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final atSetup = location == AppRoutes.setup;

      if (!env.isValid) {
        return atSetup ? null : AppRoutes.setup;
      }
      if (authProvider == null) {
        return location == AppRoutes.login ? null : AppRoutes.login;
      }

      if (authProvider.isRecoveringPassword) {
        return location == AppRoutes.resetPassword
            ? null
            : AppRoutes.resetPassword;
      }

      final isPublicAuthRoute =
          location == AppRoutes.login ||
          location == AppRoutes.signup ||
          location == AppRoutes.forgotPassword;

      if (!authProvider.isAuthenticated) {
        return isPublicAuthRoute ? null : AppRoutes.login;
      }

      if (isPublicAuthRoute ||
          location == AppRoutes.resetPassword ||
          atSetup ||
          location == '/') {
        return AppRoutes.home;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.setup,
        builder: (context, state) =>
            MissingConfigScreen(errors: env.validationErrors),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.signup,
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.medicines,
                builder: (context, state) => const MedicinesListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.addMedicine,
        builder: (context, state) => const MedicineFormScreen(),
      ),
      GoRoute(
        path: '/medicines/:id',
        builder: (context, state) =>
            MedicineDetailScreen(medicineId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/medicines/:id/edit',
        builder: (context, state) =>
            MedicineFormScreen(medicineId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.notificationHelp,
        builder: (context, state) => const NotificationHelpScreen(),
      ),
    ],
  );
}
