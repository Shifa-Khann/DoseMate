import 'dart:convert';

/// Action identifiers shared between notifications, UI, and background isolate.
abstract final class NotificationActionIds {
  static const String taken = 'action_taken';
  static const String skip = 'action_skip';
  static const String snooze = 'action_snooze';
  static const String doseCategory = 'dose_reminder';
}

/// Notification kinds used in stable FNV-1a ID generation.
abstract final class NotificationKinds {
  static const String dose = 'dose';
  static const String followUp = 'followup';
  static const String snooze = 'snooze';
  static const String windowRefill = 'window_refill';
}

/// Stable 31-bit positive FNV-1a hash of `reminderId|date|kind`.
///
/// Never uses Dart's `hashCode`, which is not guaranteed stable across runs.
int stableNotificationId(String reminderId, String dateIso, String kind) {
  const int fnvOffsetBasis = 0x811c9dc5;
  const int fnvPrime = 0x01000193;
  final bytes = utf8.encode('$reminderId|$dateIso|$kind');
  var hash = fnvOffsetBasis;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * fnvPrime) & 0xFFFFFFFF;
  }
  return hash & 0x7FFFFFFF;
}

/// Serialized payload attached to scheduled dose notifications.
class DoseNotificationPayload {
  const DoseNotificationPayload({
    required this.reminderId,
    required this.dateIso,
    required this.scheduledAtUtc,
    required this.medicineName,
    required this.dosage,
    this.kind = NotificationKinds.dose,
  });

  final String reminderId;
  final String dateIso;
  final DateTime scheduledAtUtc;
  final String medicineName;
  final String dosage;
  final String kind;

  String get occurrenceKey => '$reminderId|$dateIso';

  String encode() => jsonEncode({
    'reminder_id': reminderId,
    'date_iso': dateIso,
    'scheduled_at_utc': scheduledAtUtc.toUtc().toIso8601String(),
    'medicine_name': medicineName,
    'dosage': dosage,
    'kind': kind,
  });

  static DoseNotificationPayload? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      final reminderId = map['reminder_id'] as String?;
      final dateIso = map['date_iso'] as String?;
      final scheduledRaw = map['scheduled_at_utc'] as String?;
      final medicineName = map['medicine_name'] as String?;
      final dosage = map['dosage'] as String?;
      if (reminderId == null ||
          dateIso == null ||
          scheduledRaw == null ||
          medicineName == null ||
          dosage == null) {
        return null;
      }
      final scheduledAtUtc = DateTime.tryParse(scheduledRaw)?.toUtc();
      if (scheduledAtUtc == null) return null;
      return DoseNotificationPayload(
        reminderId: reminderId,
        dateIso: dateIso,
        scheduledAtUtc: scheduledAtUtc,
        medicineName: medicineName,
        dosage: dosage,
        kind: (map['kind'] as String?) ?? NotificationKinds.dose,
      );
    } on FormatException {
      return null;
    }
  }
}
