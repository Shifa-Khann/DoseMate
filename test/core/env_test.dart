import 'package:dose_mate/core/config/env.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppEnv', () {
    test('reports missing values when empty', () {
      const env = AppEnv(supabaseUrl: '', supabasePublishableKey: '');
      expect(env.isValid, isFalse);
      expect(env.validationErrors, hasLength(2));
    });

    test('rejects placeholder values', () {
      const env = AppEnv(
        supabaseUrl: 'https://YOUR_PROJECT_REF.supabase.co',
        supabasePublishableKey: 'sb_publishable_YOUR_KEY_HERE',
      );
      expect(env.isValid, isFalse);
      expect(env.validationErrors, hasLength(2));
    });

    test('rejects non-HTTPS URLs', () {
      const env = AppEnv(
        supabaseUrl: 'http://example.supabase.co',
        supabasePublishableKey: 'sb_publishable_valid_key',
      );
      expect(env.isValid, isFalse);
      expect(env.validationErrors.single, contains('https://'));
    });

    test('accepts valid HTTPS URL and publishable key', () {
      const env = AppEnv(
        supabaseUrl: 'https://abc123.supabase.co',
        supabasePublishableKey: 'sb_publishable_real_value',
      );
      expect(env.isValid, isTrue);
      expect(env.validationErrors, isEmpty);
    });
  });
}
