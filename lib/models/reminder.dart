import 'package:flutter/foundation.dart';

import '../core/utils/date_utils.dart';

/// Supported reminder recurrence rules matching `public.reminders.frequency`.
enum ReminderFrequency {
  daily('daily', 'Every day'),
  weekly('weekly', 'Specific days'),
  interval('interval', 'Every N days');

  const ReminderFrequency(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ReminderFrequency fromDb(String value) {
    return ReminderFrequency.values.firstWhere(
      (f) => f.dbValue == value,
      orElse: () => ReminderFrequency.daily,
    );
  }
}

/// Immutable reminder row matching `public.reminders`.
///
/// Rows are never edited directly in Postgres; always call `sync_reminders`.
@immutable
class Reminder {
  const Reminder({
    required this.id,
    required this.userId,
    required this.medicineId,
    required this.reminderTime,
    required this.frequency,
    required this.daysOfWeek,
    this.intervalDays,
    required this.doseQuantity,
    required this.validFrom,
    this.validTo,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String medicineId;

  /// Wall-clock time formatted as `HH:mm`.
  final String reminderTime;
  final ReminderFrequency frequency;

  /// 1 = Monday .. 7 = Sunday (same as [DateTime.weekday]).
  final List<int> daysOfWeek;
  final int? intervalDays;
  final double doseQuantity;
  final DateTime validFrom;
  final DateTime? validTo;
  final DateTime? createdAt;

  bool get isActive => validTo == null;

  factory Reminder.fromJson(Map<String, dynamic> json) {
    final daysRaw = json['days_of_week'];
    final days = daysRaw is List
        ? (daysRaw.map((e) => (e as num).toInt()).toList()..sort())
        : const <int>[];

    return Reminder(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      medicineId: json['medicine_id'] as String,
      reminderTime: AppDateUtils.normalizeTime(json['reminder_time'] as String),
      frequency: ReminderFrequency.fromDb(
        (json['frequency'] as String?) ?? 'daily',
      ),
      daysOfWeek: List.unmodifiable(days),
      intervalDays: (json['interval_days'] as num?)?.toInt(),
      doseQuantity: (json['dose_quantity'] as num?)?.toDouble() ?? 1,
      validFrom: DateTime.parse(json['valid_from'] as String),
      validTo: json['valid_to'] == null
          ? null
          : DateTime.parse(json['valid_to'] as String),
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'medicine_id': medicineId,
      'reminder_time': reminderTime,
      'frequency': frequency.dbValue,
      'days_of_week': daysOfWeek,
      'interval_days': intervalDays,
      'dose_quantity': doseQuantity,
      'valid_from': validFrom.toUtc().toIso8601String(),
      'valid_to': validTo?.toUtc().toIso8601String(),
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
    };
  }

  Map<String, dynamic> toSyncPayload() {
    return {
      'reminder_time': reminderTime,
      'frequency': frequency.dbValue,
      'days_of_week': frequency == ReminderFrequency.weekly
          ? ([...daysOfWeek]..sort())
          : const <int>[],
      'interval_days': frequency == ReminderFrequency.interval
          ? intervalDays
          : null,
      'dose_quantity': doseQuantity,
    };
  }

  Reminder copyWith({
    String? id,
    String? userId,
    String? medicineId,
    String? reminderTime,
    ReminderFrequency? frequency,
    List<int>? daysOfWeek,
    int? intervalDays,
    bool clearIntervalDays = false,
    double? doseQuantity,
    DateTime? validFrom,
    DateTime? validTo,
    bool clearValidTo = false,
    DateTime? createdAt,
  }) {
    return Reminder(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      medicineId: medicineId ?? this.medicineId,
      reminderTime: reminderTime ?? this.reminderTime,
      frequency: frequency ?? this.frequency,
      daysOfWeek: daysOfWeek == null
          ? this.daysOfWeek
          : List.unmodifiable(daysOfWeek),
      intervalDays: clearIntervalDays
          ? null
          : (intervalDays ?? this.intervalDays),
      doseQuantity: doseQuantity ?? this.doseQuantity,
      validFrom: validFrom ?? this.validFrom,
      validTo: clearValidTo ? null : (validTo ?? this.validTo),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  /// Short human-readable summary of the recurrence rule.
  String get frequencySummary {
    switch (frequency) {
      case ReminderFrequency.daily:
        return 'Daily';
      case ReminderFrequency.weekly:
        const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        final names = ([...daysOfWeek]..sort())
            .where((d) => d >= 1 && d <= 7)
            .map((d) => labels[d - 1])
            .join(', ');
        return names.isEmpty ? 'Weekly' : names;
      case ReminderFrequency.interval:
        return 'Every ${intervalDays ?? 2} days';
    }
  }
}

/// Editable schedule item sent to the `sync_reminders` RPC function.
@immutable
class ReminderDraft {
  const ReminderDraft({
    required this.reminderTime,
    required this.frequency,
    this.daysOfWeek = const [],
    this.intervalDays,
    this.doseQuantity = 1,
  });

  final String reminderTime;
  final ReminderFrequency frequency;
  final List<int> daysOfWeek;
  final int? intervalDays;
  final double doseQuantity;

  factory ReminderDraft.fromReminder(Reminder reminder) {
    return ReminderDraft(
      reminderTime: reminder.reminderTime,
      frequency: reminder.frequency,
      daysOfWeek: List.unmodifiable(reminder.daysOfWeek),
      intervalDays: reminder.intervalDays,
      doseQuantity: reminder.doseQuantity,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reminder_time': AppDateUtils.normalizeTime(reminderTime),
      'frequency': frequency.dbValue,
      'days_of_week': frequency == ReminderFrequency.weekly
          ? ([...daysOfWeek]..sort())
          : const <int>[],
      'interval_days': frequency == ReminderFrequency.interval
          ? intervalDays
          : null,
      'dose_quantity': doseQuantity,
    };
  }

  ReminderDraft copyWith({
    String? reminderTime,
    ReminderFrequency? frequency,
    List<int>? daysOfWeek,
    int? intervalDays,
    bool clearIntervalDays = false,
    double? doseQuantity,
  }) {
    return ReminderDraft(
      reminderTime: reminderTime ?? this.reminderTime,
      frequency: frequency ?? this.frequency,
      daysOfWeek: daysOfWeek == null
          ? this.daysOfWeek
          : List.unmodifiable(daysOfWeek),
      intervalDays: clearIntervalDays
          ? null
          : (intervalDays ?? this.intervalDays),
      doseQuantity: doseQuantity ?? this.doseQuantity,
    );
  }
}
