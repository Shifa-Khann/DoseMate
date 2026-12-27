import 'package:dose_mate/core/theme/app_theme.dart';
import 'package:dose_mate/features/reports/reports_screen.dart';
import 'package:dose_mate/models/dose_occurrence.dart';
import 'package:dose_mate/models/medicine.dart';
import 'package:dose_mate/models/reminder.dart';
import 'package:dose_mate/providers/history_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class _MockHistoryProvider extends Mock implements HistoryProvider {}

void main() {
  testWidgets('ReportsScreen renders adherence summary and per-medicine list', (
    tester,
  ) async {
    final history = _MockHistoryProvider();
    final today = DateTime(2026, 12, 26);

    final med = Medicine(
      id: 'm1',
      userId: 'u1',
      name: 'Vitamin D',
      dosage: '1000 IU',
      type: MedicineType.capsule,
      startDate: DateTime(2026, 12, 1),
    );
    final rem = Reminder(
      id: 'r1',
      userId: 'u1',
      medicineId: 'm1',
      reminderTime: '09:00',
      frequency: ReminderFrequency.daily,
      daysOfWeek: const [],
      doseQuantity: 1,
      validFrom: DateTime(2026, 12, 1),
    );
    final occTaken = DoseOccurrence(
      medicine: med,
      reminder: rem,
      scheduledDate: today,
      scheduledAt: DateTime(2026, 12, 26, 9, 0),
      status: DoseStatus.taken,
    );

    when(() => history.isLoading).thenReturn(false);
    when(() => history.error).thenReturn(null);
    when(
      () => history.loadRange(
        startDate: any(named: 'startDate'),
        endDate: any(named: 'endDate'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => history.occurrencesInRange(
        startDate: any(named: 'startDate'),
        endDate: any(named: 'endDate'),
        now: any(named: 'now'),
      ),
    ).thenReturn([occTaken]);
    when(
      () => history.dailySeries(
        startDate: any(named: 'startDate'),
        endDate: any(named: 'endDate'),
        now: any(named: 'now'),
      ),
    ).thenReturn(const []);
    when(() => history.medicineBreakdown([occTaken])).thenReturn(const []);

    await tester.pumpWidget(
      ChangeNotifierProvider<HistoryProvider>.value(
        value: history,
        child: MaterialApp(theme: AppTheme.light, home: const ReportsScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('Overall adherence'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
  });
}
