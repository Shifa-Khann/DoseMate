import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/config/env.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/ai_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/history_provider.dart';
import 'providers/medicine_provider.dart';
import 'providers/prescription_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/stock_provider.dart';
import 'providers/today_provider.dart';
import 'services/dose_sync_service.dart';
import 'services/notification_background.dart';
import 'services/notification_payload.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';

/// Root widget configuring Material 3 themes, providers, lifecycle, and router.
class DoseMateApp extends StatefulWidget {
  const DoseMateApp({
    super.key,
    required this.env,
    this.authProvider,
    this.profileProvider,
    this.medicineProvider,
    this.settingsProvider,
    this.todayProvider,
    this.prescriptionProvider,
    this.stockProvider,
    this.historyProvider,
    this.aiProvider,
    this.chatProvider,
    this.storageService,
    this.syncService,
    this.notificationService,
    this.initialNotificationPayload,
  });

  final AppEnv env;
  final AuthProvider? authProvider;
  final ProfileProvider? profileProvider;
  final MedicineProvider? medicineProvider;
  final SettingsProvider? settingsProvider;
  final TodayProvider? todayProvider;
  final PrescriptionProvider? prescriptionProvider;
  final StockProvider? stockProvider;
  final HistoryProvider? historyProvider;
  final AiProvider? aiProvider;
  final ChatProvider? chatProvider;
  final StorageService? storageService;
  final DoseSyncService? syncService;
  final NotificationService? notificationService;
  final String? initialNotificationPayload;

  @override
  State<DoseMateApp> createState() => DoseMateAppState();
}

class DoseMateAppState extends State<DoseMateApp> with WidgetsBindingObserver {
  late final GoRouter _router;
  String? _loadedUserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _router = createAppRouter(
      env: widget.env,
      authProvider: widget.authProvider,
    );
    widget.todayProvider?.attachStockChangeCallback(() {
      widget.medicineProvider?.loadAll();
    });
    widget.syncService?.startListening(
      onSynced: (_) {
        widget.todayProvider?.refresh(rebuild: false);
        widget.medicineProvider?.loadAll();
      },
    );
    widget.authProvider?.addListener(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onAuthChanged();
      if (widget.initialNotificationPayload != null) {
        handleNotificationPayload(widget.initialNotificationPayload);
      }
    });
  }

  /// Handles tapping a notification body or action from the foreground/launch.
  Future<void> handleNotificationResponse(NotificationResponse response) async {
    final actionId = response.actionId;
    if (actionId == NotificationActionIds.taken ||
        actionId == NotificationActionIds.skip ||
        actionId == NotificationActionIds.snooze) {
      await notificationTapBackground(response);
      await widget.todayProvider?.syncPendingAndRefresh();
      return;
    }
    handleNotificationPayload(response.payload);
  }

  void handleNotificationPayload(String? rawPayload) {
    final payload = DoseNotificationPayload.tryDecode(rawPayload);
    if (payload == null) return;
    widget.todayProvider?.highlightOccurrence(payload.occurrenceKey);
    if (widget.authProvider?.isAuthenticated ?? false) {
      _router.go(AppRoutes.home);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _onAppResumed();
  }

  Future<void> _onAppResumed() async {
    final today = widget.todayProvider;
    if (today == null || !(widget.authProvider?.isAuthenticated ?? false)) {
      return;
    }
    await today.refreshPermissionStatus();
    final tzChanged =
        await widget.notificationService?.refreshTimezone() ?? false;
    await today.syncPendingAndRefresh();
    if (tzChanged) {
      await today.rebuildSchedule();
    }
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
      widget.prescriptionProvider?.clear();
      widget.historyProvider?.clear();
      widget.aiProvider?.clear();
      widget.chatProvider?.clear();
      widget.todayProvider?.clearOnLogout();
    } else {
      widget.profileProvider?.loadProfile();
      widget.medicineProvider?.loadAll();
      widget.prescriptionProvider?.loadAll();
      widget.aiProvider?.loadConsent();
      widget.todayProvider?.loadForUser(currentUserId);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.authProvider?.removeListener(_onAuthChanged);
    widget.syncService?.dispose();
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
        if (widget.todayProvider != null)
          ChangeNotifierProvider<TodayProvider>.value(
            value: widget.todayProvider!,
          ),
        if (widget.prescriptionProvider != null)
          ChangeNotifierProvider<PrescriptionProvider>.value(
            value: widget.prescriptionProvider!,
          ),
        if (widget.stockProvider != null)
          ChangeNotifierProvider<StockProvider>.value(
            value: widget.stockProvider!,
          ),
        if (widget.historyProvider != null)
          ChangeNotifierProvider<HistoryProvider>.value(
            value: widget.historyProvider!,
          ),
        if (widget.aiProvider != null)
          ChangeNotifierProvider<AiProvider>.value(value: widget.aiProvider!),
        if (widget.chatProvider != null)
          ChangeNotifierProvider<ChatProvider>.value(
            value: widget.chatProvider!,
          ),
        if (widget.storageService != null)
          Provider<StorageService>.value(value: widget.storageService!),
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
