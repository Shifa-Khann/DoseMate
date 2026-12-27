import 'package:dose_mate/core/theme/app_theme.dart';
import 'package:dose_mate/features/home/home_screen.dart';
import 'package:dose_mate/models/adherence_summary.dart';
import 'package:dose_mate/models/dose_log.dart';
import 'package:dose_mate/models/dose_occurrence.dart';
import 'package:dose_mate/models/medicine.dart';
import 'package:dose_mate/models/profile.dart';
import 'package:dose_mate/models/reminder.dart';
import 'package:dose_mate/providers/profile_provider.dart';
import 'package:dose_mate/providers/today_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class _MockTodayProvider extends Mock implements TodayProvider {}

class _MockProfileProvider extends Mock implements ProfileProvider {}

void main() {
  setUpAll(() {
    registerFallbackValue(DoseLogStatus.taken);
  });

  testWidgets('HomeScreen shows progress, doses, and handles Taken/Undo', (
    tester,
  ) async {
    final today = _MockTodayProvider();
    final profile = _MockProfileProvider();

    final med = Medicine(
      id: 'm1',
      userId: 'u1',
      name: 'Paracetamol',
      dosage: '500 mg',
      type: MedicineType.tablet,
      startDate: DateTime(2026, 12, 1),
    );
    final rem1 = Reminder(
      id: 'r1',
      userId: 'u1',
      medicineId: 'm1',
      reminderTime: '08:00',
      frequency: ReminderFrequency.daily,
      daysOfWeek: const [],
      doseQuantity: 1,
      validFrom: DateTime(2026, 12, 1),
    );
    final rem2 = Reminder(
      id: 'r2',
      userId: 'u1',
      medicineId: 'm1',
      reminderTime: '20:00',
      frequency: ReminderFrequency.daily,
      daysOfWeek: const [],
      doseQuantity: 1,
      validFrom: DateTime(2026, 12, 1),
    );

    final occ1 = DoseOccurrence(
      medicine: med,
      reminder: rem1,
      scheduledDate: DateTime(2026, 12, 26),
      scheduledAt: DateTime(2026, 12, 26, 8, 0),
      status: DoseStatus.taken,
    );
    final occ2 = DoseOccurrence(
      medicine: med,
      reminder: rem2,
      scheduledDate: DateTime(2026, 12, 26),
      scheduledAt: DateTime(2026, 12, 26, 20, 0),
      status: DoseStatus.upcoming,
    );

    when(() => profile.profile)
        .thenReturn(const Profile(id: 'u1', name: 'Amina'));
    when(() => profile.signedAvatarUrl).thenReturn(null);
    when(() => today.isLoading).thenReturn(false);
    when(() => today.error).thenReturn(null);
    when(() => today.isOffline).thenReturn(false);
    when(() => today.pendingSyncCount).thenReturn(0);
    when(() => today.isNotificationSupported).thenReturn(true);
    when(() => today.notificationsEnabled).thenReturn(true);
    when(() => today.exactAlarmsAllowed).thenReturn(true);
    when(() => today.highlightedOccurrenceKey).thenReturn(null);
    when(() => today.lowOrOutOfStockMedicines).thenReturn(const []);
    when(() => today.expiringOrExpiredMedicines).thenReturn(const []);
    when(() => today.todayOccurrences).thenReturn([occ1, occ2]);
    when(() => today.todaySummary)
        .thenReturn(AdherenceSummary.fromOccurrences([occ1, occ2]));
    when(() => today.confirmDose(occ2, DoseLogStatus.taken))
        .thenAnswer((_) async {});
    when(() => today.undoDose(occ1)).thenAnswer((_) async => true);

    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<TodayProvider>.value(value: today),
          ChangeNotifierProvider<ProfileProvider>.value(value: profile),
        ],
        child: MaterialApp(theme: AppTheme.light, home: const HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Amina'), findsOneWidget);
    expect(find.text('1 of 2 completed'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('Paracetamol'), findsWidgets);

    final takenButton = find.widgetWithText(FilledButton, 'Taken');
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(takenButton);
    await tester.pump();
    verify(() => today.confirmDose(occ2, DoseLogStatus.taken)).called(1);

    final undoButton = find.widgetWithText(OutlinedButton, 'Undo');
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    await tester.tap(undoButton);
    await tester.pump();
    verify(() => today.undoDose(occ1)).called(1);
  });
}
