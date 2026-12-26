import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/config/env.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/medicine_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/settings_provider.dart';

/// Root widget configuring Material 3 themes, providers, and router.
class DoseMateApp extends StatefulWidget {
  const DoseMateApp({
    super.key,
    required this.env,
    this.authProvider,
    this.profileProvider,
    this.medicineProvider,
    this.settingsProvider,
  });

  final AppEnv env;
  final AuthProvider? authProvider;
  final ProfileProvider? profileProvider;
  final MedicineProvider? medicineProvider;
  final SettingsProvider? settingsProvider;

  @override
  State<DoseMateApp> createState() => _DoseMateAppState();
}

class _DoseMateAppState extends State<DoseMateApp> {
  late final GoRouter _router;
  String? _loadedUserId;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(
      env: widget.env,
      authProvider: widget.authProvider,
    );
    widget.authProvider?.addListener(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onAuthChanged());
  }

  void _onAuthChanged() {
    final auth = widget.authProvider;
    if (auth == null || !mounted) return;
    final currentUserId = auth.user?.id;
    if (currentUserId == _loadedUserId) return;
    _loadedUserId = currentUserId;

    if (currentUserId == null) {
      widget.profileProvider?.clear();
      widget.medicineProvider?.clear();
    } else {
      widget.profileProvider?.loadProfile();
      widget.medicineProvider?.loadAll();
    }
  }

  @override
  void dispose() {
    widget.authProvider?.removeListener(_onAuthChanged);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = _buildRouterApp(
      themeMode: widget.settingsProvider?.themeMode ?? ThemeMode.system,
    );

    if (!widget.env.isValid || widget.authProvider == null) {
      return app;
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: widget.authProvider!),
        if (widget.profileProvider != null)
          ChangeNotifierProvider<ProfileProvider>.value(
            value: widget.profileProvider!,
          ),
        if (widget.medicineProvider != null)
          ChangeNotifierProvider<MedicineProvider>.value(
            value: widget.medicineProvider!,
          ),
        if (widget.settingsProvider != null)
          ChangeNotifierProvider<SettingsProvider>.value(
            value: widget.settingsProvider!,
          ),
      ],
      child: widget.settingsProvider == null
          ? app
          : Consumer<SettingsProvider>(
              builder: (context, settings, _) =>
                  _buildRouterApp(themeMode: settings.themeMode),
            ),
    );
  }

  Widget _buildRouterApp({required ThemeMode themeMode}) {
    return MaterialApp.router(
      title: 'DoseMate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: _router,
    );
  }
}
