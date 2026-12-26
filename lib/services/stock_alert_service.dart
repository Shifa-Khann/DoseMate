import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/date_utils.dart';
import '../models/medicine.dart';
import '../models/medicine_stock.dart';
import 'notification_payload.dart';
import 'notification_service.dart';

/// Tracks and fires one-time low-stock and expiry (30-day and 7-day) alerts
/// without repeating on every app start.
class StockAlertService {
  StockAlertService(this._notifications, {SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const String _prefix = 'stock_alert_v1_';

  final NotificationService _notifications;
  final SharedPreferencesAsync _prefs;

  /// Evaluates all tracked stock rows and sends notifications once per
  /// milestone (`low`, `exp_30`, `exp_7`).
  Future<void> checkAndNotify({
    required List<Medicine> medicines,
    required Map<String, MedicineStock> stockByMedicine,
    DateTime? now,
  }) async {
    if (!_notifications.isSupportedPlatform) return;
    final ref = now ?? DateTime.now();
    final today = AppDateUtils.dateOnly(ref);
    final medicinesById = {for (final m in medicines) m.id: m};

    for (final stock in stockByMedicine.values) {
      final med = medicinesById[stock.medicineId];
      if (med == null || med.isArchived) continue;

      final lowKey = '${_prefix}low_${med.id}';
      if (stock.isOutOfStock || stock.isLowStock) {
        final alreadySent = await _prefs.getBool(lowKey) ?? false;
        if (!alreadySent) {
          await _notifications.scheduleNotification(
            id: stableNotificationId(med.id, 'low_stock', 'stock'),
            title: stock.isOutOfStock
                ? 'Out of stock: ${med.name}'
                : 'Low stock: ${med.name}',
            body: stock.isOutOfStock
                ? '${med.name} is out of stock. Time to refill.'
                : 'Only ${stock.quantity} ${med.type.stockUnit} left.',
            scheduledAt: ref.add(const Duration(seconds: 3)),
            payload: '',
            withActions: false,
          );
          await _prefs.setBool(lowKey, true);
        }
      } else {
        await _prefs.remove(lowKey);
      }

      final expiry = stock.expiryDate;
      if (expiry == null) {
        await _prefs.remove('${_prefix}exp30_${med.id}');
        await _prefs.remove('${_prefix}exp7_${med.id}');
        continue;
      }

      final daysLeft = AppDateUtils.daysBetween(today, expiry);
      final expiryIso = AppDateUtils.toIsoDate(expiry);
      final exp30Key = '${_prefix}exp30_${med.id}';
      final exp7Key = '${_prefix}exp7_${med.id}';

      if (daysLeft >= 0 && daysLeft <= 7) {
        final sent7 = await _prefs.getString(exp7Key);
        if (sent7 != expiryIso) {
          await _notifications.scheduleNotification(
            id: stableNotificationId(med.id, 'exp7_$expiryIso', 'stock'),
            title: 'Expiring soon: ${med.name}',
            body: daysLeft == 0
                ? '${med.name} expires today.'
                : '${med.name} expires in $daysLeft day(s).',
            scheduledAt: ref.add(const Duration(seconds: 5)),
            payload: '',
            withActions: false,
          );
          await _prefs.setString(exp7Key, expiryIso);
        }
      } else if (daysLeft > 7 && daysLeft <= 30) {
        final sent30 = await _prefs.getString(exp30Key);
        if (sent30 != expiryIso) {
          await _notifications.scheduleNotification(
            id: stableNotificationId(med.id, 'exp30_$expiryIso', 'stock'),
            title: 'Expiry reminder: ${med.name}',
            body: '${med.name} expires in $daysLeft days.',
            scheduledAt: ref.add(const Duration(seconds: 5)),
            payload: '',
            withActions: false,
          );
          await _prefs.setString(exp30Key, expiryIso);
        }
      } else if (daysLeft > 30) {
        await _prefs.remove(exp30Key);
        await _prefs.remove(exp7Key);
      }
    }
  }

  Future<void> clearAll() async {
    final keys = await _prefs.getKeys();
    for (final key in keys) {
      if (key.startsWith(_prefix)) {
        await _prefs.remove(key);
      }
    }
  }
}
