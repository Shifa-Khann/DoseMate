import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/date_utils.dart';
import '../models/dose_log.dart';
import '../models/dose_occurrence.dart';
import 'notification_payload.dart';
import 'pending_dose_store.dart';

const String _kReminderChannelId = 'dosemate_reminders';
const String _kReminderChannelName = 'Medicine Reminders';
const String _kReminderChannelDesc = 'Scheduled reminders for your medicines';

/// Handles Taken / Skip / Snooze actions when the app is in the background or
/// terminated. Runs in its own isolate so it initializes timezones itself.
@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  tz_data.initializeTimeZones();
  try {
    final info = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(info.identifier));
  } catch (_) {
    // Keep UTC fallback if timezone lookup fails in background isolate.
  }

  final payload = DoseNotificationPayload.tryDecode(response.payload);
  if (payload == null) return;

  final actionId = response.actionId;
  final store = PendingDoseStore();
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );

  final doseId = stableNotificationId(
    payload.reminderId,
    payload.dateIso,
    NotificationKinds.dose,
  );
  final followUpId = stableNotificationId(
    payload.reminderId,
    payload.dateIso,
    NotificationKinds.followUp,
  );
  final snoozeId = stableNotificationId(
    payload.reminderId,
    payload.dateIso,
    NotificationKinds.snooze,
  );

  if (actionId == NotificationActionIds.taken ||
      actionId == NotificationActionIds.skip) {
    final status = actionId == NotificationActionIds.taken
        ? DoseLogStatus.taken
        : DoseLogStatus.skipped;
    final action = PendingDoseAction(
      reminderId: payload.reminderId,
      scheduledDate: AppDateUtils.parseIsoDate(payload.dateIso),
      scheduledAt: payload.scheduledAtUtc.toLocal(),
      status: status,
      actedAt: DateTime.now(),
    );
    await store.savePendingAction(action);
    await store.removeSnooze(
      reminderId: payload.reminderId,
      dateIso: payload.dateIso,
    );
    await plugin.cancel(id: followUpId);
    await plugin.cancel(id: snoozeId);
    await plugin.cancel(id: doseId);
    return;
  }

  if (actionId == NotificationActionIds.snooze) {
    final fireAt = DateTime.now().add(const Duration(minutes: 10));
    await store.saveSnooze(
      reminderId: payload.reminderId,
      dateIso: payload.dateIso,
      fireAt: fireAt,
    );
    await plugin.cancel(id: followUpId);
    await plugin.cancel(id: doseId);

    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final canExact = await android?.canScheduleExactNotifications() ?? false;
    final scheduleMode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    await plugin.zonedSchedule(
      id: snoozeId,
      title: 'Snoozed: ${payload.medicineName}',
      body: 'Take ${payload.dosage}',
      scheduledDate: tz.TZDateTime.from(fireAt.toUtc(), tz.local),
      notificationDetails: buildDoseNotificationDetails(),
      androidScheduleMode: scheduleMode,
      payload: DoseNotificationPayload(
        reminderId: payload.reminderId,
        dateIso: payload.dateIso,
        scheduledAtUtc: payload.scheduledAtUtc,
        medicineName: payload.medicineName,
        dosage: payload.dosage,
        kind: NotificationKinds.snooze,
      ).encode(),
    );
  }
}

/// Shared notification details with Taken, Skip, and Snooze 10 min actions.
NotificationDetails buildDoseNotificationDetails() {
  return const NotificationDetails(
    android: AndroidNotificationDetails(
      _kReminderChannelId,
      _kReminderChannelName,
      channelDescription: _kReminderChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
      actions: [
        AndroidNotificationAction(
          NotificationActionIds.taken,
          'Taken',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          NotificationActionIds.skip,
          'Skip',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          NotificationActionIds.snooze,
          'Snooze 10 min',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    ),
    iOS: DarwinNotificationDetails(
      categoryIdentifier: NotificationActionIds.doseCategory,
      presentAlert: true,
      presentSound: true,
      presentBadge: true,
    ),
  );
}
