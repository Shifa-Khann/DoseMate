import 'package:flutter/foundation.dart';

import 'medicine.dart';

/// One medicine extracted from a prescription scan for user review.
///
/// Unreadable fields stay `null` and are listed in [unclearFields].
@immutable
class ScannedMedicineItem {
  const ScannedMedicineItem({
    this.name,
    this.dosage,
    this.type,
    this.frequencyText,
    this.timesPerDay,
    this.durationDays,
    this.instructions,
    this.unclearFields = const [],
  });

  final String? name;
  final String? dosage;
  final MedicineType? type;
  final String? frequencyText;
  final int? timesPerDay;
  final int? durationDays;
  final String? instructions;
  final List<String> unclearFields;

  bool get hasUnclearFields => unclearFields.isNotEmpty;

  factory ScannedMedicineItem.fromJson(Map<String, dynamic> json) {
    final name = _cleanString(json['name']);
    final dosage = _cleanString(json['dosage']);
    final rawType = _cleanString(json['type'])?.toLowerCase();
    final type = _parseMedicineType(rawType);
    final frequencyText = _cleanString(json['frequency_text']);
    final timesPerDay = _parsePositiveInt(json['times_per_day']);
    final durationDays = _parsePositiveInt(json['duration_days']);
    final instructions = _cleanString(json['instructions']);

    final unclear = <String>{};
    final rawUnclear = json['unclear_fields'];
    if (rawUnclear is List) {
      for (final f in rawUnclear) {
        if (f is String && f.trim().isNotEmpty) unclear.add(f.trim());
      }
    }
    if (name == null) unclear.add('name');
    if (dosage == null) unclear.add('dosage');
    if (frequencyText == null && timesPerDay == null) {
      unclear.add('frequency_text');
    }

    return ScannedMedicineItem(
      name: name,
      dosage: dosage,
      type: type,
      frequencyText: frequencyText,
      timesPerDay: timesPerDay,
      durationDays: durationDays,
      instructions: instructions,
      unclearFields: List.unmodifiable(unclear),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'dosage': dosage,
      'type': type?.dbValue,
      'frequency_text': frequencyText,
      'times_per_day': timesPerDay,
      'duration_days': durationDays,
      'instructions': instructions,
      'unclear_fields': unclearFields,
    };
  }

  ScannedMedicineItem copyWith({
    String? name,
    bool clearName = false,
    String? dosage,
    bool clearDosage = false,
    MedicineType? type,
    bool clearType = false,
    String? frequencyText,
    bool clearFrequencyText = false,
    int? timesPerDay,
    bool clearTimesPerDay = false,
    int? durationDays,
    bool clearDurationDays = false,
    String? instructions,
    bool clearInstructions = false,
    List<String>? unclearFields,
  }) {
    return ScannedMedicineItem(
      name: clearName ? null : (name ?? this.name),
      dosage: clearDosage ? null : (dosage ?? this.dosage),
      type: clearType ? null : (type ?? this.type),
      frequencyText: clearFrequencyText
          ? null
          : (frequencyText ?? this.frequencyText),
      timesPerDay: clearTimesPerDay ? null : (timesPerDay ?? this.timesPerDay),
      durationDays: clearDurationDays
          ? null
          : (durationDays ?? this.durationDays),
      instructions: clearInstructions
          ? null
          : (instructions ?? this.instructions),
      unclearFields: unclearFields ?? this.unclearFields,
    );
  }

  static String? _cleanString(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _parsePositiveInt(Object? value) {
    if (value is num && value.isFinite && value >= 1) {
      return value.round();
    }
    return null;
  }

  static MedicineType? _parseMedicineType(String? raw) {
    if (raw == null) return null;
    for (final t in MedicineType.values) {
      if (t.dbValue == raw) return t;
    }
    return null;
  }
}

/// Defensive wrapper for `scan-prescription` Edge Function responses.
@immutable
class PrescriptionScanResult {
  const PrescriptionScanResult({required this.items});

  final List<ScannedMedicineItem> items;

  factory PrescriptionScanResult.fromJson(Object? json) {
    if (json is! Map) {
      return const PrescriptionScanResult(items: []);
    }
    final rawItems = json['items'];
    if (rawItems is! List) {
      return const PrescriptionScanResult(items: []);
    }
    final parsed = <ScannedMedicineItem>[];
    for (final entry in rawItems) {
      if (entry is Map) {
        parsed.add(
          ScannedMedicineItem.fromJson(Map<String, dynamic>.from(entry)),
        );
      }
    }
    return PrescriptionScanResult(items: List.unmodifiable(parsed));
  }
}
