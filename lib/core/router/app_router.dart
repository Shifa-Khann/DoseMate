import 'package:go_router/go_router.dart';

import '../../features/shell/placeholder_home_screen.dart';
import '../config/env.dart';
import '../widgets/missing_config_screen.dart';

/// Named route paths for DoseMate.
abstract final class AppRoutes {
  static const String home = '/';
  static const String setup = '/setup';
}

/// Builds the application router once outside widget `build` methods.
GoRouter createAppRouter({required AppEnv env}) {
  return GoRouter(
    initialLocation: env.isValid ? AppRoutes.home : AppRoutes.setup,
    redirect: (context, state) {
      final atSetup = state.matchedLocation == AppRoutes.setup;
      if (!env.isValid && !atSetup) return AppRoutes.setup;
      if (env.isValid && atSetup) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.setup,
        builder: (context, state) =>
            MissingConfigScreen(errors: env.validationErrors),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const PlaceholderHomeScreen(),
      ),
    ],
  );
}
