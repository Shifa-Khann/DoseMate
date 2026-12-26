import '../core/utils/date_utils.dart';
import 'dose_log.dart';
import 'medicine.dart';
import 'reminder.dart';

/// Calculated status of a scheduled dose occurrence.
enum DoseStatus { taken, skipped, due, upcoming, missed }

/// Immutable queued offline confirmation awaiting sync to `log_dose`.
class PendingDoseAction {
  const PendingDoseAction({
    required this.reminderId,
    required this.scheduledDate,
    required this.scheduledAt,
    required this.status,
    required this.actedAt,
  });

  final String reminderId;
  final DateTime scheduledDate;
  final DateTime scheduledAt;
  final DoseLogStatus status;
  final DateTime actedAt;

  String get dateIso => AppDateUtils.toIsoDate(scheduledDate);
  String get occurrenceKey => '$reminderId|$dateIso';
  String get storageKey => 'pending_dose_${reminderId}_$dateIso';

  factory PendingDoseAction.fromJson(Map<String, dynamic> json) {
    return PendingDoseAction(
      reminderId: json['reminder_id'] as String,
      scheduledDate: AppDateUtils.parseIsoDate(
        json['scheduled_date'] as String,
      ),
      scheduledAt: DateTime.parse(json['scheduled_at'] as String).toLocal(),
      status: DoseLogStatus.fromDb(json['status'] as String),
      actedAt: DateTime.parse(json['acted_at'] as String).toLocal(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'reminder_id': reminderId,
      'scheduled_date': dateIso,
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'status': status.dbValue,
      'acted_at': actedAt.toUtc().toIso8601String(),
    };
  }

  PendingDoseAction copyWith({
    String? reminderId,
    DateTime? scheduledDate,
    DateTime? scheduledAt,
    DoseLogStatus? status,
    DateTime? actedAt,
  }) {
    return PendingDoseAction(
      reminderId: reminderId ?? this.reminderId,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      actedAt: actedAt ?? this.actedAt,
    );
  }
}

/// A single scheduled dose combined with its medicine, reminder, and status.
class DoseOccurrence {
  const DoseOccurrence({
    required this.medicine,
    required this.reminder,
    required this.scheduledDate,
    required this.scheduledAt,
    required this.status,
    this.log,
    this.isPendingSync = false,
  });

  final Medicine medicine;
  final Reminder reminder;
  final DateTime scheduledDate;
  final DateTime scheduledAt;
  final DoseStatus status;
  final DoseLog? log;
  final bool isPendingSync;

  String get dateIso => AppDateUtils.toIsoDate(scheduledDate);
  String get key => '${reminder.id}|$dateIso';
  bool get isConfirmed =>
      status == DoseStatus.taken || status == DoseStatus.skipped;

  DoseOccurrence copyWith({
    Medicine? medicine,
    Reminder? reminder,
    DateTime? scheduledDate,
    DateTime? scheduledAt,
    DoseStatus? status,
    DoseLog? log,
    bool clearLog = false,
    bool? isPendingSync,
  }) {
    return DoseOccurrence(
      medicine: medicine ?? this.medicine,
      reminder: reminder ?? this.reminder,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      log: clearLog ? null : (log ?? this.log),
      isPendingSync: isPendingSync ?? this.isPendingSync,
    );
  }
}
