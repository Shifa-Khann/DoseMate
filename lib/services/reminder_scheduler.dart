import '../core/utils/date_utils.dart';
import '../models/dose_log.dart';
import '../models/dose_occurrence.dart';
import '../models/medicine.dart';
import '../models/reminder.dart';
import 'dose_calculator.dart';
import 'notification_payload.dart';
import 'notification_service.dart';
import 'pending_dose_store.dart';

class _ScheduledEntry {
  const _ScheduledEntry({
    required this.id,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.payload,
    required this.withActions,
  });

  final int id;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final String payload;
  final bool withActions;
}

/// Turns calculated occurrences into dated OS notifications safely.
///
/// Key guarantees:
/// - Serializes rebuilds so two rebuilds never interleave.
/// - Schedules new notifications **before** cancelling obsolete ones.
/// - Respects platform caps (60 on iOS, 400 on Android) keeping the earliest.
/// - Reserves one slot at the end of the 14-day window to reopen the app.
/// - Preserves active pending snoozes across rebuilds.
class ReminderScheduler {
  ReminderScheduler(
    this._gateway,
    this._pendingStore, {
    this._calculator = const DoseCalculator(),
  });

  static const int windowDays = 14;
  static const int iosMaxNotifications = 60;
  static const int androidMaxNotifications = 400;
  static const Duration followUpDelay = Duration(minutes: 30);

  final NotificationGateway _gateway;
  final PendingDoseStore _pendingStore;
  final DoseCalculator _calculator;
  Future<void>? _activeRebuild;

  int get maxPendingNotifications =>
      _gateway.isIosPlatform ? iosMaxNotifications : androidMaxNotifications;

  /// Rebuilds the 14-day notification window one run at a time.
  Future<void> rebuild({
    required List<Medicine> medicines,
    required List<Reminder> reminders,
    required List<DoseLog> logs,
    required Map<String, PendingDoseAction> pendingActions,
    DateTime? now,
  }) {
    final previous = _activeRebuild ?? Future<void>.value();
    final current = previous
        .catchError((_) {})
        .then(
          (_) => _doRebuild(
            medicines: medicines,
            reminders: reminders,
            logs: logs,
            pendingActions: pendingActions,
            now: now ?? DateTime.now(),
          ),
        );
    _activeRebuild = current;
    return current;
  }

  Future<void> _doRebuild({
    required List<Medicine> medicines,
    required List<Reminder> reminders,
    required List<DoseLog> logs,
    required Map<String, PendingDoseAction> pendingActions,
    required DateTime now,
  }) async {
    final existingIds = (await _gateway.getPendingNotificationIds()).toSet();
    final snoozes = await _pendingStore.loadActiveSnoozes(now: now);
    final preservedIds = <int>{};

    for (final entry in snoozes.entries) {
      final parts = entry.key.split('|');
      if (parts.length != 2) continue;
      if (pendingActions.containsKey(entry.key)) {
        await _pendingStore.removeSnooze(
          reminderId: parts[0],
          dateIso: parts[1],
        );
        continue;
      }
      final snoozeId = stableNotificationId(
        parts[0],
        parts[1],
        NotificationKinds.snooze,
      );
      if (existingIds.contains(snoozeId)) {
        preservedIds.add(snoozeId);
      }
    }

    final rangeStart = AppDateUtils.dateOnly(now);
    final rangeEnd = AppDateUtils.addDays(rangeStart, windowDays - 1);
    final occurrences = _calculator.calculate(
      medicines: medicines,
      reminders: reminders,
      logs: logs,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      now: now,
      pendingActions: pendingActions,
    );

    final candidates = <_ScheduledEntry>[];
    DateTime? latestDoseTime;

    for (final occ in occurrences) {
      if (occ.isConfirmed) continue;
      if (!occ.scheduledAt.isAfter(now)) continue;

      final payload = DoseNotificationPayload(
        reminderId: occ.reminder.id,
        dateIso: occ.dateIso,
        scheduledAtUtc: occ.scheduledAt.toUtc(),
        medicineName: occ.medicine.name,
        dosage: occ.medicine.dosage,
      );

      candidates.add(
        _ScheduledEntry(
          id: stableNotificationId(
            occ.reminder.id,
            occ.dateIso,
            NotificationKinds.dose,
          ),
          scheduledAt: occ.scheduledAt,
          title: occ.medicine.name,
          body: 'Time to take ${occ.medicine.dosage}',
          payload: payload.encode(),
          withActions: true,
        ),
      );

      final followUpAt = occ.scheduledAt.add(followUpDelay);
      if (followUpAt.isAfter(now)) {
        candidates.add(
          _ScheduledEntry(
            id: stableNotificationId(
              occ.reminder.id,
              occ.dateIso,
              NotificationKinds.followUp,
            ),
            scheduledAt: followUpAt,
            title: 'Follow-up: ${occ.medicine.name}',
            body: 'You have not confirmed this dose',
            payload: DoseNotificationPayload(
              reminderId: occ.reminder.id,
              dateIso: occ.dateIso,
              scheduledAtUtc: occ.scheduledAt.toUtc(),
              medicineName: occ.medicine.name,
              dosage: occ.medicine.dosage,
              kind: NotificationKinds.followUp,
            ).encode(),
            withActions: true,
          ),
        );
      }

      if (latestDoseTime == null || occ.scheduledAt.isAfter(latestDoseTime)) {
        latestDoseTime = occ.scheduledAt;
      }
    }

    candidates.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

    // Reserve one slot for the "open the app to keep reminders running" alert.
    final doseBudget = (maxPendingNotifications - 1 - preservedIds.length)
        .clamp(0, maxPendingNotifications);
    final selected = candidates.take(doseBudget).toList();

    final desiredIds = <int>{...preservedIds};
    for (final item in selected) {
      await _gateway.scheduleNotification(
        id: item.id,
        title: item.title,
        body: item.body,
        scheduledAt: item.scheduledAt,
        payload: item.payload,
        withActions: item.withActions,
      );
      desiredIds.add(item.id);
    }

    if (candidates.isNotEmpty) {
      final refillAt = selected.isNotEmpty
          ? selected.last.scheduledAt.add(const Duration(minutes: 5))
          : latestDoseTime!.add(const Duration(minutes: 5));
      if (refillAt.isAfter(now)) {
        final refillId = stableNotificationId(
          '__system__',
          'window',
          NotificationKinds.windowRefill,
        );
        await _gateway.scheduleNotification(
          id: refillId,
          title: 'DoseMate reminders',
          body: 'Open the app to keep your reminders running',
          scheduledAt: refillAt,
          payload: '',
          withActions: false,
        );
        desiredIds.add(refillId);
      }
    }

    // Cancel obsolete notifications ONLY after scheduling the new ones.
    for (final oldId in existingIds) {
      if (!desiredIds.contains(oldId)) {
        await _gateway.cancelNotification(oldId);
      }
    }
  }

  /// Cancels the dose, follow-up, and snooze notifications for one occurrence.
  Future<void> cancelForOccurrence({
    required String reminderId,
    required String dateIso,
  }) async {
    await _pendingStore.removeSnooze(reminderId: reminderId, dateIso: dateIso);
    await _gateway.cancelNotification(
      stableNotificationId(reminderId, dateIso, NotificationKinds.dose),
    );
    await _gateway.cancelNotification(
      stableNotificationId(reminderId, dateIso, NotificationKinds.followUp),
    );
    await _gateway.cancelNotification(
      stableNotificationId(reminderId, dateIso, NotificationKinds.snooze),
    );
  }

  Future<void> cancelAll() => _gateway.cancelAll();
}
