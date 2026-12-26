import '../core/utils/date_utils.dart';
import '../models/adherence_summary.dart';
import '../models/dose_log.dart';
import '../models/dose_occurrence.dart';
import '../models/medicine.dart';
import '../models/reminder.dart';

/// Pure-Dart calculator that turns medicines, reminders, logs, and a date
/// range into chronological [DoseOccurrence] items.
///
/// Interval arithmetic runs on UTC calendar dates so daylight saving changes
/// can never shift a scheduled day.
class DoseCalculator {
  const DoseCalculator();

  /// Doses remain `due` for this long after their scheduled time before
  /// becoming `missed`.
  static const Duration dueWindow = Duration(hours: 2);

  /// Calculates all dose occurrences between [rangeStart] and [rangeEnd]
  /// (inclusive calendar dates) evaluated at [now].
  List<DoseOccurrence> calculate({
    required List<Medicine> medicines,
    required List<Reminder> reminders,
    required List<DoseLog> logs,
    required DateTime rangeStart,
    required DateTime rangeEnd,
    required DateTime now,
    Map<String, PendingDoseAction> pendingActions = const {},
  }) {
    final startDay = AppDateUtils.dateOnly(rangeStart);
    final endDay = AppDateUtils.dateOnly(rangeEnd);
    if (endDay.isBefore(startDay)) return const [];

    final medicinesById = {for (final m in medicines) m.id: m};
    final remindersById = {for (final r in reminders) r.id: r};
    final logsByKey = {for (final l in logs) l.occurrenceKey: l};

    final results = <DoseOccurrence>[];
    final emittedKeys = <String>{};
    final totalDays = AppDateUtils.daysBetween(startDay, endDay);

    for (var offset = 0; offset <= totalDays; offset++) {
      final day = AppDateUtils.addDays(startDay, offset);

      for (final reminder in reminders) {
        final medicine = medicinesById[reminder.medicineId];
        if (medicine == null) continue;

        final scheduledAt = _scheduledDateTime(day, reminder.reminderTime);
        final key = '${reminder.id}|${AppDateUtils.toIsoDate(day)}';
        final log = logsByKey[key];
        final pending = pendingActions[key];

        if (log == null && pending == null) {
          if (medicine.isArchived) continue;
          if (!_matchesMedicineDates(medicine, day)) continue;
          if (!_matchesFrequency(medicine, reminder, day)) continue;
          if (!_withinReminderValidity(reminder, scheduledAt)) continue;
        } else {
          // A confirmed log (or queued offline action) always appears even if
          // its reminder was closed later or the medicine was archived.
          if (!_matchesFrequency(medicine, reminder, day) && log == null) {
            continue;
          }
          if (!_matchesMedicineDates(medicine, day) && log == null) {
            continue;
          }
        }

        emittedKeys.add(key);
        results.add(
          DoseOccurrence(
            medicine: medicine,
            reminder: reminder,
            scheduledDate: day,
            scheduledAt: scheduledAt,
            status: _resolveStatus(
              scheduledAt: scheduledAt,
              now: now,
              log: log,
              pending: pending,
            ),
            log: log,
            isPendingSync: pending != null,
          ),
        );
      }
    }

    // Ensure every log in range appears even if its reminder wasn't matched.
    for (final log in logs) {
      final day = AppDateUtils.dateOnly(log.scheduledDate);
      if (day.isBefore(startDay) || day.isAfter(endDay)) continue;
      if (emittedKeys.contains(log.occurrenceKey)) continue;

      final reminder = remindersById[log.reminderId];
      if (reminder == null) continue;
      final medicine = medicinesById[reminder.medicineId];
      if (medicine == null) continue;

      final pending = pendingActions[log.occurrenceKey];
      results.add(
        DoseOccurrence(
          medicine: medicine,
          reminder: reminder,
          scheduledDate: day,
          scheduledAt: log.scheduledAt,
          status: _resolveStatus(
            scheduledAt: log.scheduledAt,
            now: now,
            log: log,
            pending: pending,
          ),
          log: log,
          isPendingSync: pending != null,
        ),
      );
    }

    results.sort((a, b) {
      final byTime = a.scheduledAt.compareTo(b.scheduledAt);
      if (byTime != 0) return byTime;
      return a.medicine.name.toLowerCase().compareTo(
        b.medicine.name.toLowerCase(),
      );
    });

    return results;
  }

  AdherenceSummary summarize(Iterable<DoseOccurrence> occurrences) =>
      AdherenceSummary.fromOccurrences(occurrences);

  bool _matchesMedicineDates(Medicine medicine, DateTime day) {
    final start = AppDateUtils.dateOnly(medicine.startDate);
    if (day.isBefore(start)) return false;
    final end = medicine.endDate;
    if (end != null && day.isAfter(AppDateUtils.dateOnly(end))) return false;
    return true;
  }

  bool _matchesFrequency(Medicine medicine, Reminder reminder, DateTime day) {
    switch (reminder.frequency) {
      case ReminderFrequency.daily:
        return true;
      case ReminderFrequency.weekly:
        return reminder.daysOfWeek.contains(day.weekday);
      case ReminderFrequency.interval:
        final interval = reminder.intervalDays;
        if (interval == null || interval < 2) return false;
        final delta = AppDateUtils.daysBetween(medicine.startDate, day);
        return delta >= 0 && delta % interval == 0;
    }
  }

  bool _withinReminderValidity(Reminder reminder, DateTime scheduledAt) {
    final validFrom = reminder.validFrom.toLocal();
    if (scheduledAt.isBefore(validFrom)) return false;
    final validTo = reminder.validTo?.toLocal();
    if (validTo != null && !scheduledAt.isBefore(validTo)) return false;
    return true;
  }

  DateTime _scheduledDateTime(DateTime day, String reminderTime) {
    final normalized = AppDateUtils.normalizeTime(reminderTime);
    final parts = normalized.split(':');
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  DoseStatus _resolveStatus({
    required DateTime scheduledAt,
    required DateTime now,
    required DoseLog? log,
    required PendingDoseAction? pending,
  }) {
    if (pending != null) {
      return pending.status == DoseLogStatus.taken
          ? DoseStatus.taken
          : DoseStatus.skipped;
    }
    if (log != null) {
      return log.status == DoseLogStatus.taken
          ? DoseStatus.taken
          : DoseStatus.skipped;
    }
    if (now.isBefore(scheduledAt)) return DoseStatus.upcoming;
    if (now.isBefore(scheduledAt.add(dueWindow))) return DoseStatus.due;
    return DoseStatus.missed;
  }
}
