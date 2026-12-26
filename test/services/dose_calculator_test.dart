import 'package:dose_mate/models/dose_log.dart';
import 'package:dose_mate/models/dose_occurrence.dart';
import 'package:dose_mate/models/medicine.dart';
import 'package:dose_mate/models/reminder.dart';
import 'package:dose_mate/services/dose_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const calculator = DoseCalculator();

  Medicine makeMed({
    String id = 'm1',
    DateTime? start,
    DateTime? end,
    bool archived = false,
  }) => Medicine(
    id: id,
    userId: 'u1',
    name: 'Test Med',
    dosage: '500 mg',
    type: MedicineType.tablet,
    startDate: start ?? DateTime(2026, 12, 1),
    endDate: end,
    isArchived: archived,
  );

  Reminder makeRem({
    String id = 'r1',
    String medId = 'm1',
    String time = '09:00',
    ReminderFrequency frequency = ReminderFrequency.daily,
    List<int> days = const [],
    int? interval,
    DateTime? validFrom,
    DateTime? validTo,
  }) => Reminder(
    id: id,
    userId: 'u1',
    medicineId: medId,
    reminderTime: time,
    frequency: frequency,
    daysOfWeek: days,
    intervalDays: interval,
    doseQuantity: 1,
    validFrom: validFrom ?? DateTime(2026, 11, 30),
    validTo: validTo,
  );

  test('daily, weekly, and interval schedules respect start and end dates', () {
    final dailyMed = makeMed(
      id: 'daily',
      start: DateTime(2026, 12, 1),
      end: DateTime(2026, 12, 3),
    );
    final weeklyMed = makeMed(id: 'weekly', start: DateTime(2026, 12, 1));
    final intervalMed = makeMed(id: 'interval', start: DateTime(2026, 12, 1));

    final occurrences = calculator.calculate(
      medicines: [dailyMed, weeklyMed, intervalMed],
      reminders: [
        makeRem(id: 'r-daily', medId: 'daily'),
        makeRem(
          id: 'r-weekly',
          medId: 'weekly',
          frequency: ReminderFrequency.weekly,
          days: const [DateTime.tuesday, DateTime.friday],
        ),
        makeRem(
          id: 'r-interval',
          medId: 'interval',
          frequency: ReminderFrequency.interval,
          interval: 3,
        ),
      ],
      logs: const [],
      rangeStart: DateTime(2026, 11, 30),
      rangeEnd: DateTime(2026, 12, 6),
      now: DateTime(2026, 12, 1, 7),
    );

    expect(occurrences.where((o) => o.medicine.id == 'daily').length, 3);
    // 2026-12-01 is Tuesday, 2026-12-04 is Friday.
    expect(
      occurrences
          .where((o) => o.medicine.id == 'weekly')
          .map((o) => o.dateIso)
          .toList(),
      ['2026-12-01', '2026-12-04'],
    );
    // Every 3 days from Dec 1: Dec 1, Dec 4.
    expect(
      occurrences
          .where((o) => o.medicine.id == 'interval')
          .map((o) => o.dateIso)
          .toList(),
      ['2026-12-01', '2026-12-04'],
    );
  });

  test('medicine added after today dose time is not marked missed', () {
    final med = makeMed(start: DateTime(2026, 12, 26));
    final rem = makeRem(validFrom: DateTime(2026, 12, 26, 10, 0));

    final occurrences = calculator.calculate(
      medicines: [med],
      reminders: [rem],
      logs: const [],
      rangeStart: DateTime(2026, 12, 26),
      rangeEnd: DateTime(2026, 12, 27),
      now: DateTime(2026, 12, 26, 12, 0),
    );

    expect(occurrences.map((o) => o.dateIso).toList(), ['2026-12-27']);
    expect(occurrences.single.status, DoseStatus.upcoming);
  });

  test('editing a schedule leaves past days unchanged', () {
    final med = makeMed(start: DateTime(2026, 12, 1));
    final oldRem = makeRem(
      id: 'old',
      time: '08:00',
      validFrom: DateTime(2026, 12, 1, 0, 0),
      validTo: DateTime(2026, 12, 3, 10, 0),
    );
    final newRem = makeRem(
      id: 'new',
      time: '10:00',
      validFrom: DateTime(2026, 12, 3, 10, 0),
    );

    final occurrences = calculator.calculate(
      medicines: [med],
      reminders: [oldRem, newRem],
      logs: const [],
      rangeStart: DateTime(2026, 12, 2),
      rangeEnd: DateTime(2026, 12, 4),
      now: DateTime(2026, 12, 4, 15, 0),
    );

    expect(
      occurrences
          .map((o) => '${o.dateIso}@${o.reminder.reminderTime}')
          .toList(),
      [
        '2026-12-02@08:00',
        '2026-12-03@08:00',
        '2026-12-03@10:00',
        '2026-12-04@10:00',
      ],
    );
  });

  test(
    'logged dose always appears even after reminder is closed and archived',
    () {
      final med = makeMed(archived: true);
      final rem = makeRem(
        id: 'closed',
        validFrom: DateTime(2026, 12, 1),
        validTo: DateTime(2026, 12, 2),
      );
      final log = DoseLog(
        id: 'l1',
        userId: 'u1',
        reminderId: 'closed',
        scheduledDate: DateTime(2026, 12, 1),
        scheduledAt: DateTime(2026, 12, 1, 9, 0),
        status: DoseLogStatus.taken,
      );

      final occurrences = calculator.calculate(
        medicines: [med],
        reminders: [rem],
        logs: [log],
        rangeStart: DateTime(2026, 12, 1),
        rangeEnd: DateTime(2026, 12, 5),
        now: DateTime(2026, 12, 5),
      );

      expect(occurrences, hasLength(1));
      expect(occurrences.single.status, DoseStatus.taken);
    },
  );

  test('checks upcoming, due, and missed boundaries accurately', () {
    final med = makeMed(start: DateTime(2026, 12, 10));
    final rem = makeRem(time: '09:00', validFrom: DateTime(2026, 12, 1));

    DoseStatus statusAt(DateTime now) => calculator
        .calculate(
          medicines: [med],
          reminders: [rem],
          logs: const [],
          rangeStart: DateTime(2026, 12, 10),
          rangeEnd: DateTime(2026, 12, 10),
          now: now,
        )
        .single
        .status;

    expect(statusAt(DateTime(2026, 12, 10, 8, 59)), DoseStatus.upcoming);
    expect(statusAt(DateTime(2026, 12, 10, 9, 0)), DoseStatus.due);
    expect(statusAt(DateTime(2026, 12, 10, 10, 59)), DoseStatus.due);
    expect(statusAt(DateTime(2026, 12, 10, 11, 0)), DoseStatus.missed);
  });

  test('handles month and leap-year ends accurately', () {
    final med = makeMed(
      start: DateTime(2024, 2, 28),
      end: DateTime(2024, 3, 2),
    );
    final rem = makeRem(
      frequency: ReminderFrequency.interval,
      interval: 2,
      validFrom: DateTime(2024, 1, 1),
    );

    final occurrences = calculator.calculate(
      medicines: [med],
      reminders: [rem],
      logs: const [],
      rangeStart: DateTime(2024, 2, 27),
      rangeEnd: DateTime(2024, 3, 3),
      now: DateTime(2024, 2, 27),
    );

    expect(occurrences.map((o) => o.dateIso).toList(), [
      '2024-02-28',
      '2024-03-01',
    ]);
  });

  test('reports no data instead of 0% when no countable doses exist', () {
    final med = makeMed(start: DateTime(2026, 12, 26));
    final rem = makeRem(time: '20:00');
    final occurrences = calculator.calculate(
      medicines: [med],
      reminders: [rem],
      logs: const [],
      rangeStart: DateTime(2026, 12, 26),
      rangeEnd: DateTime(2026, 12, 26),
      now: DateTime(2026, 12, 26, 12, 0),
    );

    final summary = calculator.summarize(occurrences);
    expect(summary.upcoming, 1);
    expect(summary.countable, 0);
    expect(summary.adherenceRatio, isNull);
    expect(summary.adherenceLabel, 'No data');
    expect(summary.progressPercent, 0);
  });
}
