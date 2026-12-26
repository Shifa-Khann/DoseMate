import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dose_occurrence.dart';

/// Persists offline dose confirmations and active snoozes using one
/// `SharedPreferencesAsync` key per dose so the main and background isolates
/// cannot overwrite each other.
class PendingDoseStore {
  PendingDoseStore({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const String pendingPrefix = 'pending_dose_';
  static const String snoozePrefix = 'snooze_dose_';

  final SharedPreferencesAsync _prefs;

  /// Saves a confirmed dose action under `pending_dose_{reminderId}_{date}`.
  Future<void> savePendingAction(PendingDoseAction action) async {
    await _prefs.setString(action.storageKey, jsonEncode(action.toJson()));
  }

  /// Reads all queued offline dose confirmations across isolates.
  Future<Map<String, PendingDoseAction>> loadPendingActions() async {
    final keys = await _prefs.getKeys();
    final pendingKeys = keys.where((k) => k.startsWith(pendingPrefix));
    final result = <String, PendingDoseAction>{};

    for (final key in pendingKeys) {
      final raw = await _prefs.getString(key);
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final action = PendingDoseAction.fromJson(decoded);
        result[action.occurrenceKey] = action;
      } on FormatException {
        // Ignore corrupted entry without affecting other queued doses.
      }
    }
    return result;
  }

  /// Deletes a single queued key (called only after remote sync succeeds).
  Future<void> deletePendingAction(String storageKey) async {
    await _prefs.remove(storageKey);
  }

  /// Saves a snooze timestamp (UTC ISO-8601) for a specific dose occurrence.
  Future<void> saveSnooze({
    required String reminderId,
    required String dateIso,
    required DateTime fireAt,
  }) async {
    await _prefs.setString(
      '$snoozePrefix${reminderId}_$dateIso',
      fireAt.toUtc().toIso8601String(),
    );
  }

  /// Reads all active future snoozes (`reminderId|dateIso -> fireAt`).
  Future<Map<String, DateTime>> loadActiveSnoozes({DateTime? now}) async {
    final reference = now ?? DateTime.now();
    final keys = await _prefs.getKeys();
    final snoozeKeys = keys.where((k) => k.startsWith(snoozePrefix)).toList();
    final result = <String, DateTime>{};

    for (final key in snoozeKeys) {
      final raw = await _prefs.getString(key);
      final parsed = raw == null ? null : DateTime.tryParse(raw)?.toLocal();
      if (parsed == null || !parsed.isAfter(reference)) {
        await _prefs.remove(key);
        continue;
      }
      final suffix = key.substring(snoozePrefix.length);
      final lastUnderscore = suffix.lastIndexOf('_');
      if (lastUnderscore <= 0) continue;
      final reminderId = suffix.substring(0, lastUnderscore);
      final dateIso = suffix.substring(lastUnderscore + 1);
      result['$reminderId|$dateIso'] = parsed;
    }
    return result;
  }

  Future<void> removeSnooze({
    required String reminderId,
    required String dateIso,
  }) async {
    await _prefs.remove('$snoozePrefix${reminderId}_$dateIso');
  }

  /// Clears all pending actions and snoozes (called on sign-out).
  Future<void> clearAll() async {
    final keys = await _prefs.getKeys();
    for (final key in keys) {
      if (key.startsWith(pendingPrefix) || key.startsWith(snoozePrefix)) {
        await _prefs.remove(key);
      }
    }
  }
}
