import 'package:dose_mate/core/utils/date_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppDateUtils', () {
    test('round-trips ISO calendar dates', () {
      final date = DateTime(2024, 2, 29, 23, 55);
      expect(AppDateUtils.toIsoDate(date), '2024-02-29');
      expect(AppDateUtils.parseIsoDate('2024-02-29'), DateTime(2024, 2, 29));
    });

    test(
      'counts calendar days accurately across leap years and month ends',
      () {
        expect(
          AppDateUtils.daysBetween(DateTime(2024, 2, 28), DateTime(2024, 3, 1)),
          2,
        );
        expect(
          AppDateUtils.daysBetween(DateTime(2025, 2, 28), DateTime(2025, 3, 1)),
          1,
        );
        expect(
          AppDateUtils.addDays(DateTime(2024, 2, 28), 1),
          DateTime(2024, 2, 29),
        );
      },
    );

    test('normalizes Postgres time strings', () {
      expect(AppDateUtils.normalizeTime('9:5:00'), '09:05');
      expect(AppDateUtils.normalizeTime('18:30:00'), '18:30');
    });
  });
}
