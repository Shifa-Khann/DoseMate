import 'package:dose_mate/models/medicine.dart';
import 'package:dose_mate/models/medicine_stock.dart';
import 'package:dose_mate/services/notification_service.dart';
import 'package:dose_mate/services/stock_alert_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockNotificationService extends Mock implements NotificationService {}

class _MockSharedPreferencesAsync extends Mock
    implements SharedPreferencesAsync {}

void main() {
  late Map<String, Object> storage;
  late _MockSharedPreferencesAsync prefs;
  late _MockNotificationService notifications;
  late StockAlertService service;

  setUp(() {
    storage = {};
    prefs = _MockSharedPreferencesAsync();
    notifications = _MockNotificationService();

    when(() => notifications.isSupportedPlatform).thenReturn(true);
    when(
      () => notifications.scheduleNotification(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        scheduledAt: any(named: 'scheduledAt'),
        payload: any(named: 'payload'),
        withActions: any(named: 'withActions'),
      ),
    ).thenAnswer((_) async {});

    when(() => prefs.getBool(any())).thenAnswer(
      (inv) async => storage[inv.positionalArguments[0] as String] as bool?,
    );
    when(() => prefs.setBool(any(), any())).thenAnswer((inv) async {
      storage[inv.positionalArguments[0] as String] =
          inv.positionalArguments[1] as bool;
    });
    when(() => prefs.getString(any())).thenAnswer(
      (inv) async => storage[inv.positionalArguments[0] as String] as String?,
    );
    when(() => prefs.setString(any(), any())).thenAnswer((inv) async {
      storage[inv.positionalArguments[0] as String] =
          inv.positionalArguments[1] as String;
    });
    when(() => prefs.remove(any())).thenAnswer((inv) async {
      storage.remove(inv.positionalArguments[0] as String);
    });

    service = StockAlertService(notifications, prefs: prefs);
  });

  test(
    'fires low-stock and expiry alerts once and resets after refill',
    () async {
      final med = Medicine(
        id: 'm1',
        userId: 'u1',
        name: 'Ibuprofen',
        dosage: '200 mg',
        type: MedicineType.tablet,
        startDate: DateTime(2026, 12, 1),
      );

      final lowAndExpiring = {
        'm1': MedicineStock(
          medicineId: 'm1',
          userId: 'u1',
          quantity: 3,
          minQuantity: 5,
          expiryDate: DateTime(2026, 12, 31),
        ),
      };

      final now = DateTime(2026, 12, 26, 9, 0);
      await service.checkAndNotify(
        medicines: [med],
        stockByMedicine: lowAndExpiring,
        now: now,
      );

      // First run fires both low-stock and 7-day expiry notifications.
      verify(
        () => notifications.scheduleNotification(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledAt: any(named: 'scheduledAt'),
          payload: any(named: 'payload'),
          withActions: false,
        ),
      ).called(2);

      // Second run on app restart does NOT repeat either alert.
      await service.checkAndNotify(
        medicines: [med],
        stockByMedicine: lowAndExpiring,
        now: now.add(const Duration(hours: 2)),
      );
      verifyNever(
        () => notifications.scheduleNotification(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledAt: any(named: 'scheduledAt'),
          payload: any(named: 'payload'),
          withActions: false,
        ),
      );

      // After refilling above minQuantity and dropping low again, low alert can fire once more.
      await service.checkAndNotify(
        medicines: [med],
        stockByMedicine: {'m1': lowAndExpiring['m1']!.copyWith(quantity: 20)},
        now: now.add(const Duration(hours: 3)),
      );
      await service.checkAndNotify(
        medicines: [med],
        stockByMedicine: lowAndExpiring,
        now: now.add(const Duration(hours: 4)),
      );
      verify(
        () => notifications.scheduleNotification(
          id: any(named: 'id'),
          title: 'Low stock: Ibuprofen',
          body: any(named: 'body'),
          scheduledAt: any(named: 'scheduledAt'),
          payload: any(named: 'payload'),
          withActions: false,
        ),
      ).called(1);
    },
  );
}
