import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dose_log.dart';
import '../models/medicine.dart';
import '../models/medicine_stock.dart';
import '../models/reminder.dart';

/// Immutable offline snapshot for the signed-in user.
class CachedUserData {
  const CachedUserData({
    required this.medicines,
    required this.reminders,
    required this.stock,
    required this.doseLogs,
  });

  final List<Medicine> medicines;
  final List<Reminder> reminders;
  final Map<String, MedicineStock> stock;
  final List<DoseLog> doseLogs;
}

/// Stores medicines, reminders, stock, and the last 31 days of logs as JSON
/// so Home opens and doses can be confirmed without internet.
class LocalCacheService {
  LocalCacheService({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const String _keyPrefix = 'cache_v1_';
  final SharedPreferencesAsync _prefs;

  String _key(String userId, String name) => '$_keyPrefix${userId}_$name';

  Future<void> saveUserData({
    required String userId,
    required List<Medicine> medicines,
    required List<Reminder> reminders,
    required Map<String, MedicineStock> stock,
    required List<DoseLog> doseLogs,
  }) async {
    await _prefs.setString(
      _key(userId, 'medicines'),
      jsonEncode(medicines.map((m) => m.toJson()).toList()),
    );
    await _prefs.setString(
      _key(userId, 'reminders'),
      jsonEncode(reminders.map((r) => r.toJson()).toList()),
    );
    await _prefs.setString(
      _key(userId, 'stock'),
      jsonEncode(stock.values.map((s) => s.toJson()).toList()),
    );
    await _prefs.setString(
      _key(userId, 'dose_logs'),
      jsonEncode(doseLogs.map((l) => l.toJson()).toList()),
    );
  }

  Future<CachedUserData?> loadUserData(String userId) async {
    final medsRaw = await _prefs.getString(_key(userId, 'medicines'));
    if (medsRaw == null) return null;

    try {
      final remRaw = await _prefs.getString(_key(userId, 'reminders')) ?? '[]';
      final stockRaw = await _prefs.getString(_key(userId, 'stock')) ?? '[]';
      final logsRaw = await _prefs.getString(_key(userId, 'dose_logs')) ?? '[]';

      final medicines = (jsonDecode(medsRaw) as List)
          .map((e) => Medicine.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final reminders = (jsonDecode(remRaw) as List)
          .map((e) => Reminder.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final stockList = (jsonDecode(stockRaw) as List)
          .map(
            (e) => MedicineStock.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      final doseLogs = (jsonDecode(logsRaw) as List)
          .map((e) => DoseLog.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();

      return CachedUserData(
        medicines: medicines,
        reminders: reminders,
        stock: {for (final s in stockList) s.medicineId: s},
        doseLogs: doseLogs,
      );
    } on FormatException {
      return null;
    }
  }

  /// Removes all cached snapshots (called on logout).
  Future<void> clearAll() async {
    final keys = await _prefs.getKeys();
    for (final key in keys) {
      if (key.startsWith(_keyPrefix)) {
        await _prefs.remove(key);
      }
    }
  }
}
