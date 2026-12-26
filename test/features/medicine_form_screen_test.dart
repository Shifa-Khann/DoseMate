import 'package:dose_mate/core/theme/app_theme.dart';
import 'package:dose_mate/features/medicines/medicine_form_screen.dart';
import 'package:dose_mate/providers/medicine_provider.dart';
import 'package:dose_mate/repositories/medicine_repository.dart';
import 'package:dose_mate/repositories/reminder_repository.dart';
import 'package:dose_mate/repositories/stock_repository.dart';
import 'package:dose_mate/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class _MockMedicineRepository extends Mock implements MedicineRepository {}

class _MockReminderRepository extends Mock implements ReminderRepository {}

class _MockStockRepository extends Mock implements StockRepository {}

class _MockStorageService extends Mock implements StorageService {}

void main() {
  testWidgets('validates required medicine name and dosage', (tester) async {
    final provider = MedicineProvider(
      _MockMedicineRepository(),
      _MockReminderRepository(),
      _MockStockRepository(),
      _MockStorageService(),
    );
    addTearDown(provider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<MedicineProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const MedicineFormScreen(),
        ),
      ),
    );

    final submitButton = find.widgetWithText(FilledButton, 'Add medicine');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    final nameError = find.text('Please enter the medicine name.');
    await tester.ensureVisible(nameError);
    expect(nameError, findsOneWidget);
    expect(find.text('Please enter the dosage.'), findsOneWidget);
  });
}
