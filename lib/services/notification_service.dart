import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'notification_background.dart';
import 'notification_payload.dart';

/// Current OS permission state for reminders.
class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
  });

  final bool notificationsEnabled;
  final bool exactAlarmsAllowed;
}

/// Minimal gateway implemented by [NotificationService] so [ReminderScheduler]
/// can be unit-tested without platform channels.
abstract class NotificationGateway {
  Future<List<int>> getPendingNotificationIds();
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String payload,
    required bool withActions,
  });
  Future<void> cancelNotification(int id);
  Future<void> cancelAll();
  bool get isIosPlatform;
}

/// Manages local notification initialization, permissions, taps, and tests.
class NotificationService implements NotificationGateway {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _exactAlarmsAllowed = true;
  String? _currentTimezone;
  void Function(NotificationResponse response)? _onResponse;

  String? get currentTimezone => _currentTimezone;
  bool get exactAlarmsAllowed => _exactAlarmsAllowed;

  @override
  bool get isIosPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Initializes timezone database, notification categories, and callbacks.
  Future<String?> initialize({
    void Function(NotificationResponse response)? onResponse,
  }) async {
    _onResponse = onResponse;
    if (!isSupportedPlatform || _initialized) return null;

    await refreshTimezone();

    final darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          NotificationActionIds.doseCategory,
          actions: [
            DarwinNotificationAction.plain(
              NotificationActionIds.taken,
              'Taken',
            ),
            DarwinNotificationAction.plain(NotificationActionIds.skip, 'Skip'),
            DarwinNotificationAction.plain(
              NotificationActionIds.snooze,
              'Snooze 10 min',
            ),
          ],
        ),
      ],
    );

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    final initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    await _plugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (response) =>
          _onResponse?.call(response),
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    _initialized = true;
    await checkPermissionStatus();

    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch != null && launch.didNotificationLaunchApp) {
      return launch.notificationResponse?.payload;
    }
    return null;
  }

  /// Refreshes the device's IANA timezone. Returns `true` if it changed.
  Future<bool> refreshTimezone() async {
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      final next = info.identifier;
      tz.setLocalLocation(tz.getLocation(next));
      final changed = _currentTimezone != null && _currentTimezone != next;
      _currentTimezone = next;
      return changed;
    } catch (_) {
      return false;
    }
  }

  Future<NotificationPermissionStatus> checkPermissionStatus() async {
    if (!isSupportedPlatform) {
      return const NotificationPermissionStatus(
        notificationsEnabled: false,
        exactAlarmsAllowed: false,
      );
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final enabled = await android?.areNotificationsEnabled() ?? false;
      final exact = await android?.canScheduleExactNotifications() ?? false;
      _exactAlarmsAllowed = exact;
      return NotificationPermissionStatus(
        notificationsEnabled: enabled,
        exactAlarmsAllowed: exact,
      );
    }

    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final perms = await ios?.checkPermissions();
    final enabled = perms?.isEnabled ?? false;
    _exactAlarmsAllowed = true;
    return NotificationPermissionStatus(
      notificationsEnabled: enabled,
      exactAlarmsAllowed: true,
    );
  }

  Future<bool> requestNotificationsPermission() async {
    if (!isSupportedPlatform) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final granted = await android?.requestNotificationsPermission() ?? false;
      return granted;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        ) ??
        false;
  }

  Future<bool> requestExactAlarmsPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final granted = await android?.requestExactAlarmsPermission() ?? false;
    _exactAlarmsAllowed = granted;
    return granted;
  }

  Future<void> openNotificationSettings() async {
    if (!isSupportedPlatform) return;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.openAppNotificationSettings();
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.openAppNotificationSettings();
    }
  }

  /// Schedules a test reminder 1 minute from now for the help screen.
  Future<void> scheduleTestReminder() async {
    if (!isSupportedPlatform) return;
    final fireAt = DateTime.now().add(const Duration(minutes: 1));
    await scheduleNotification(
      id: stableNotificationId('__test__', 'now', 'test'),
      title: 'DoseMate test reminder',
      body: 'Reminders are working on this phone.',
      scheduledAt: fireAt,
      payload: '',
      withActions: false,
    );
  }

  @override
  Future<List<int>> getPendingNotificationIds() async {
    if (!isSupportedPlatform) return const [];
    final pending = await _plugin.pendingNotificationRequests();
    return pending.map((r) => r.id).toList();
  }

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String payload,
    required bool withActions,
  }) async {
    if (!isSupportedPlatform) return;
    final mode = _exactAlarmsAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final details = withActions
        ? buildDoseNotificationDetails()
        : const NotificationDetails(
            android: AndroidNotificationDetails(
              'dosemate_system',
              'Reminder Status',
              channelDescription: 'Alerts to keep DoseMate reminders running',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
            ),
          );

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(scheduledAt.toUtc(), tz.local),
      notificationDetails: details,
      androidScheduleMode: mode,
      payload: payload,
    );
  }

  @override
  Future<void> cancelNotification(int id) async {
    if (!isSupportedPlatform) return;
    await _plugin.cancel(id: id);
  }

  @override
  Future<void> cancelAll() async {
    if (!isSupportedPlatform) return;
    await _plugin.cancelAll();
  }
}
