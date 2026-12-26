import 'package:dose_mate/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Validators', () {
    test('validates email addresses', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('not-an-email'), isNotNull);
      expect(Validators.email('patient@example.com'), isNull);
    });

    test('validates password length and confirmation', () {
      expect(Validators.password('1234567'), isNotNull);
      expect(Validators.password('12345678'), isNull);
      expect(Validators.confirmPassword('different', '12345678'), isNotNull);
      expect(Validators.confirmPassword('12345678', '12345678'), isNull);
    });

    test('validates medicine names matching database constraint', () {
      expect(Validators.medicineName('   '), isNotNull);
      expect(Validators.medicineName('a' * 121), isNotNull);
      expect(Validators.medicineName('Paracetamol'), isNull);
    });

    test('validates numeric amounts', () {
      expect(Validators.positiveNumber('0', fieldName: 'dose'), isNotNull);
      expect(Validators.positiveNumber('-1', fieldName: 'dose'), isNotNull);
      expect(Validators.positiveNumber('2.5', fieldName: 'dose'), isNull);
      expect(Validators.nonNegativeNumber('0', fieldName: 'stock'), isNull);
      expect(Validators.nonNegativeNumber('-1', fieldName: 'stock'), isNotNull);
    });

    test('validates optional date of birth', () {
      final today = DateTime(2026, 12, 25);
      expect(Validators.dateOfBirth(null, now: today), isNull);
      expect(
        Validators.dateOfBirth(DateTime(1900, 1, 1), now: today),
        isNotNull,
      );
      expect(
        Validators.dateOfBirth(DateTime(2026, 12, 26), now: today),
        isNotNull,
      );
      expect(Validators.dateOfBirth(DateTime(1985, 6, 15), now: today), isNull);
    });
  });
}
