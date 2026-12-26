import 'package:flutter/foundation.dart';

import 'medicine.dart';

/// One suggested reminder time returned by `suggest-schedule`.
@immutable
class SuggestedTimeItem {
  const SuggestedTimeItem({required this.time, required this.reason});

  final String time;
  final String reason;

  factory SuggestedTimeItem.fromJson(Map<String, dynamic> json) {
    return SuggestedTimeItem(
      time: (json['time'] as String?)?.trim() ?? '',
      reason: (json['reason'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'time': time, 'reason': reason};
}

/// Validated response from `suggest-schedule`.
///
/// Enforces on the client as well that non-medical-judgement responses match
/// [expectedCount] so a dose count can never be altered.
@immutable
class ScheduleSuggestionResult {
  const ScheduleSuggestionResult({
    required this.needsMedicalJudgement,
    required this.message,
    required this.suggestions,
  });

  static final RegExp _timePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

  final bool needsMedicalJudgement;
  final String message;
  final List<SuggestedTimeItem> suggestions;

  /// Parses [json] and returns `null` if the AI changed the dose count or
  /// returned invalid times.
  static ScheduleSuggestionResult? tryParseValidated(
    Object? json, {
    required int expectedCount,
  }) {
    if (json is! Map) return null;
    final map = Map<String, dynamic>.from(json);
    final needsJudgement = map['needs_medical_judgement'] == true;
    final message =
        (map['message'] as String?)?.trim() ??
        'Suggested times based on your routine.';

    if (needsJudgement) {
      return ScheduleSuggestionResult(
        needsMedicalJudgement: true,
        message: message,
        suggestions: const [],
      );
    }

    final rawList = map['suggestions'];
    if (rawList is! List) return null;

    final parsed = <SuggestedTimeItem>[];
    final seen = <String>{};
    for (final entry in rawList) {
      if (entry is! Map) continue;
      final item = SuggestedTimeItem.fromJson(Map<String, dynamic>.from(entry));
      if (!_timePattern.hasMatch(item.time) || !seen.add(item.time)) continue;
      parsed.add(item);
    }

    if (parsed.length != expectedCount) {
      return null;
    }

    parsed.sort((a, b) => a.time.compareTo(b.time));
    return ScheduleSuggestionResult(
      needsMedicalJudgement: false,
      message: message,
      suggestions: List.unmodifiable(parsed),
    );
  }
}

/// Fixed voice intents supported by `voice-command`.
enum VoiceIntent {
  listToday('list_today'),
  doseStatus('dose_status'),
  listUpcoming('list_upcoming'),
  markTaken('mark_taken'),
  openPrescriptionUpload('open_prescription_upload'),
  unknown('unknown');

  const VoiceIntent(this.wireValue);
  final String wireValue;

  static VoiceIntent fromWire(String? value) {
    for (final intent in VoiceIntent.values) {
      if (intent.wireValue == value) return intent;
    }
    return VoiceIntent.unknown;
  }
}

/// Response from `voice-command`.
@immutable
class VoiceCommandResult {
  const VoiceCommandResult({required this.intent, this.medicineQuery});

  final VoiceIntent intent;
  final String? medicineQuery;

  factory VoiceCommandResult.fromJson(Object? json) {
    if (json is! Map) {
      return const VoiceCommandResult(intent: VoiceIntent.unknown);
    }
    final map = Map<String, dynamic>.from(json);
    final query = (map['medicine_query'] as String?)?.trim();
    return VoiceCommandResult(
      intent: VoiceIntent.fromWire(map['intent'] as String?),
      medicineQuery: (query == null || query.isEmpty) ? null : query,
    );
  }
}

/// Response from `recognize-medicine` for medicine box/strip photos.
@immutable
class PackageRecognitionResult {
  const PackageRecognitionResult({
    required this.readable,
    required this.isLoosePills,
    this.refusalReason,
    this.name,
    this.brand,
    this.strength,
    this.form,
  });

  final bool readable;
  final bool isLoosePills;
  final String? refusalReason;
  final String? name;
  final String? brand;
  final String? strength;
  final MedicineType? form;

  factory PackageRecognitionResult.fromJson(Object? json) {
    if (json is! Map) {
      return const PackageRecognitionResult(
        readable: false,
        isLoosePills: false,
        refusalReason: 'Could not read package text.',
      );
    }
    final map = Map<String, dynamic>.from(json);
    final isLoose = map['is_loose_pills'] == true;
    final readable = map['readable'] == true && !isLoose;
    final rawForm = (map['form'] as String?)?.trim().toLowerCase();
    MedicineType? form;
    for (final t in MedicineType.values) {
      if (t.dbValue == rawForm) {
        form = t;
        break;
      }
    }

    String? clean(Object? v) {
      if (v is! String) return null;
      final t = v.trim();
      return t.isEmpty ? null : t;
    }

    return PackageRecognitionResult(
      readable: readable,
      isLoosePills: isLoose,
      refusalReason: clean(map['refusal_reason']),
      name: readable ? clean(map['name']) : null,
      brand: readable ? clean(map['brand']) : null,
      strength: readable ? clean(map['strength']) : null,
      form: readable ? form : null,
    );
  }
}
