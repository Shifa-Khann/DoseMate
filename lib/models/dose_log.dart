import 'package:flutter/foundation.dart';

import '../core/utils/date_utils.dart';

/// Persisted confirmation statuses stored in `public.dose_logs.status`.
enum DoseLogStatus {
  taken('taken'),
  skipped('skipped');

  const DoseLogStatus(this.dbValue);

  final String dbValue;

  static DoseLogStatus fromDb(String value) {
    return value == 'skipped' ? DoseLogStatus.skipped : DoseLogStatus.taken;
  }
}

/// Immutable confirmed dose record matching `public.dose_logs`.
///
/// Always write through `log_dose` and `undo_dose` RPC functions.
@immutable
class DoseLog {
  const DoseLog({
    required this.id,
    required this.userId,
    required this.reminderId,
    required this.scheduledDate,
    required this.scheduledAt,
    required this.status,
    this.takenAt,
    this.stockDeducted = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String reminderId;
  final DateTime scheduledDate;
  final DateTime scheduledAt;
  final DoseLogStatus status;
  final DateTime? takenAt;
  final double stockDeducted;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get occurrenceKey =>
      '$reminderId|${AppDateUtils.toIsoDate(scheduledDate)}';

  factory DoseLog.fromJson(Map<String, dynamic> json) {
    return DoseLog(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      reminderId: json['reminder_id'] as String,
      scheduledDate: AppDateUtils.parseIsoDate(
        json['scheduled_date'] as String,
      ),
      scheduledAt: DateTime.parse(json['scheduled_at'] as String).toLocal(),
      status: DoseLogStatus.fromDb(json['status'] as String),
      takenAt: json['taken_at'] == null
          ? null
          : DateTime.parse(json['taken_at'] as String).toLocal(),
      stockDeducted: (json['stock_deducted'] as num?)?.toDouble() ?? 0,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.tryParse(json['created_at'] as String),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'reminder_id': reminderId,
      'scheduled_date': AppDateUtils.toIsoDate(scheduledDate),
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'status': status.dbValue,
      'taken_at': takenAt?.toUtc().toIso8601String(),
      'stock_deducted': stockDeducted,
      if (createdAt != null) 'created_at': createdAt!.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }

  DoseLog copyWith({
    String? id,
    String? userId,
    String? reminderId,
    DateTime? scheduledDate,
    DateTime? scheduledAt,
    DoseLogStatus? status,
    DateTime? takenAt,
    bool clearTakenAt = false,
    double? stockDeducted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DoseLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      reminderId: reminderId ?? this.reminderId,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      takenAt: clearTakenAt ? null : (takenAt ?? this.takenAt),
      stockDeducted: stockDeducted ?? this.stockDeducted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
