import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/config/env.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

/// Root widget configuring Material 3 themes and declarative routing.
class DoseMateApp extends StatefulWidget {
  const DoseMateApp({super.key, required this.env});

  final AppEnv env;

  @override
  State<DoseMateApp> createState() => _DoseMateAppState();
}

class _DoseMateAppState extends State<DoseMateApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(env: widget.env);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'DoseMate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: _router,
    );
  }
}
