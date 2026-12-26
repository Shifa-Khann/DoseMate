import 'package:dose_mate/models/medicine.dart';
import 'package:dose_mate/models/reminder.dart';
import 'package:dose_mate/services/notification_payload.dart';
import 'package:dose_mate/services/notification_service.dart';
import 'package:dose_mate/services/pending_dose_store.dart';
import 'package:dose_mate/services/reminder_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _FakeNotificationGateway implements NotificationGateway {
  _FakeNotificationGateway({required this.isIosPlatform});

  @override
  final bool isIosPlatform;

  final Map<int, ({DateTime scheduledAt, String title, String body})>
  scheduled = {};
  final List<int> cancelledIds = [];

  @override
  Future<void> cancelAll() async => scheduled.clear();

  @override
  Future<void> cancelNotification(int id) async {
    cancelledIds.add(id);
    scheduled.remove(id);
  }

  @override
  Future<List<int>> getPendingNotificationIds() async =>
      scheduled.keys.toList();

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required String payload,
    required bool withActions,
  }) async {
    scheduled[id] = (scheduledAt: scheduledAt, title: title, body: body);
  }
}

class _MockPendingDoseStore extends Mock implements PendingDoseStore {}

void main() {
  Medicine makeMed({DateTime? start, DateTime? end}) => Medicine(
    id: 'm1',
    userId: 'u1',
    name: 'Metformin',
    dosage: '500 mg',
    type: MedicineType.tablet,
    startDate: start ?? DateTime(2026, 12, 1),
    endDate: end,
  );

  Reminder makeRem(String id, String time) => Reminder(
    id: id,
    userId: 'u1',
    medicineId: 'm1',
    reminderTime: time,
    frequency: ReminderFrequency.daily,
    daysOfWeek: const [],
    doseQuantity: 1,
    validFrom: DateTime(2026, 11, 1),
  );

  test('stableNotificationId is deterministic and 31-bit positive', () {
    final id1 = stableNotificationId('rem-1', '2026-12-26', 'dose');
    final id2 = stableNotificationId('rem-1', '2026-12-26', 'dose');
    final id3 = stableNotificationId('rem-1', '2026-12-26', 'followup');

    expect(id1, equals(id2));
    expect(id1, isPositive);
    expect(id1 <= 0x7FFFFFFF, isTrue);
    expect(id1, isNot(equals(id3)));
  });

  test('enforces iOS 60-notification limit and keeps earliest first', () async {
    final gateway = _FakeNotificationGateway(isIosPlatform: true);
    final pendingStore = _MockPendingDoseStore();
    when(() => pendingStore.loadActiveSnoozes(now: any(named: 'now')))
        .thenAnswer((_) async => {});

    final scheduler = ReminderScheduler(gateway, pendingStore);
    final reminders = List.generate(
      4,
      (i) => makeRem('r$i', '${8 + i * 2}:00'),
    );

    await scheduler.rebuild(
      medicines: [makeMed()],
      reminders: reminders,
      logs: const [],
      pendingActions: const {},
      now: DateTime(2026, 12, 26, 6, 0),
    );

    // 4 doses/day * 2 (dose + follow-up) * 14 days = 112 candidates > 60.
    expect(gateway.scheduled.length, 60);

    final refillId = stableNotificationId(
      '__system__',
      'window',
      NotificationKinds.windowRefill,
    );
    expect(gateway.scheduled.containsKey(refillId), isTrue);

    final earliestDoseId = stableNotificationId(
      'r0',
      '2026-12-26',
      NotificationKinds.dose,
    );
    expect(gateway.scheduled.containsKey(earliestDoseId), isTrue);
  });

  test('schedules nothing after medicine end date', () async {
    final gateway = _FakeNotificationGateway(isIosPlatform: false);
    final pendingStore = _MockPendingDoseStore();
    when(() => pendingStore.loadActiveSnoozes(now: any(named: 'now')))
        .thenAnswer((_) async => {});

    final scheduler = ReminderScheduler(gateway, pendingStore);

    await scheduler.rebuild(
      medicines: [
        makeMed(start: DateTime(2026, 12, 26), end: DateTime(2026, 12, 27)),
      ],
      reminders: [makeRem('r1', '09:00')],
      logs: const [],
      pendingActions: const {},
      now: DateTime(2026, 12, 26, 7, 0),
    );

    // 2 days * (dose + follow-up) + 1 refill = 5 notifications.
    expect(gateway.scheduled.length, 5);
    final afterEndId = stableNotificationId(
      'r1',
      '2026-12-28',
      NotificationKinds.dose,
    );
    expect(gateway.scheduled.containsKey(afterEndId), isFalse);
  });

  test(
    'cancels follow-up on confirmation and keeps snooze across rebuild',
    () async {
      final gateway = _FakeNotificationGateway(isIosPlatform: false);
      final pendingStore = _MockPendingDoseStore();
      when(
        () => pendingStore.removeSnooze(
          reminderId: any(named: 'reminderId'),
          dateIso: any(named: 'dateIso'),
        ),
      ).thenAnswer((_) async {});

      final snoozeId = stableNotificationId(
        'r1',
        '2026-12-26',
        NotificationKinds.snooze,
      );
      gateway.scheduled[snoozeId] = (
        scheduledAt: DateTime(2026, 12, 26, 9, 10),
        title: 'Snoozed',
        body: 'Take 500 mg',
      );

      when(() => pendingStore.loadActiveSnoozes(now: any(named: 'now')))
          .thenAnswer(
            (_) async => {'r1|2026-12-26': DateTime(2026, 12, 26, 9, 10)},
          );

      final scheduler = ReminderScheduler(gateway, pendingStore);
      await scheduler.rebuild(
        medicines: [makeMed(end: DateTime(2026, 12, 26))],
        reminders: [makeRem('r1', '09:00')],
        logs: const [],
        pendingActions: const {},
        now: DateTime(2026, 12, 26, 9, 2),
      );

      // Active snooze is preserved across rebuild.
      expect(gateway.scheduled.containsKey(snoozeId), isTrue);

      // Confirming cancels dose, follow-up, and snooze.
      await scheduler.cancelForOccurrence(
        reminderId: 'r1',
        dateIso: '2026-12-26',
      );
      expect(
        gateway.cancelledIds,
        containsAll([
          stableNotificationId('r1', '2026-12-26', NotificationKinds.dose),
          stableNotificationId('r1', '2026-12-26', NotificationKinds.followUp),
          snoozeId,
        ]),
      );
    },
  );
}
