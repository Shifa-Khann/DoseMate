import 'package:dose_mate/models/medicine.dart';
import 'package:dose_mate/models/scan_result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PrescriptionScanResult', () {
    test('handles malformed or non-map JSON safely', () {
      expect(PrescriptionScanResult.fromJson(null).items, isEmpty);
      expect(PrescriptionScanResult.fromJson('not json').items, isEmpty);
      expect(
        PrescriptionScanResult.fromJson({'items': 'invalid'}).items,
        isEmpty,
      );
      expect(
        PrescriptionScanResult.fromJson({
          'items': [123, null, 'bad'],
        }).items,
        isEmpty,
      );
    });

    test('keeps unreadable fields null and flags them in unclearFields', () {
      final result = PrescriptionScanResult.fromJson({
        'items': [
          {
            'name': '  ',
            'dosage': null,
            'type': 'unknown_type',
            'frequency_text': null,
            'times_per_day': -2,
            'duration_days': 'abc',
            'instructions': 'After food',
            'unclear_fields': ['name'],
          },
          {
            'name': 'Amoxicillin',
            'dosage': '500 mg',
            'type': 'capsule',
            'frequency_text': 'Twice daily',
            'times_per_day': 2,
            'duration_days': 7,
            'instructions': null,
            'unclear_fields': [],
          },
        ],
      });

      expect(result.items, hasLength(2));

      final unclear = result.items[0];
      expect(unclear.name, isNull);
      expect(unclear.dosage, isNull);
      expect(unclear.type, isNull);
      expect(unclear.frequencyText, isNull);
      expect(unclear.timesPerDay, isNull);
      expect(unclear.durationDays, isNull);
      expect(unclear.instructions, 'After food');
      expect(
        unclear.unclearFields,
        containsAll(['name', 'dosage', 'frequency_text']),
      );

      final clear = result.items[1];
      expect(clear.name, 'Amoxicillin');
      expect(clear.dosage, '500 mg');
      expect(clear.type, MedicineType.capsule);
      expect(clear.timesPerDay, 2);
      expect(clear.durationDays, 7);
      expect(clear.hasUnclearFields, isFalse);
    });
  });
}
