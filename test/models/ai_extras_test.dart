import 'package:dose_mate/models/ai_extras.dart';
import 'package:dose_mate/models/interaction_result.dart';
import 'package:dose_mate/models/medicine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ScheduleSuggestionResult', () {
    test('rejects suggestions that change the prescribed dose count', () {
      final rejected = ScheduleSuggestionResult.tryParseValidated({
        'needs_medical_judgement': false,
        'message': 'Suggested 1 time instead of 2',
        'suggestions': [
          {'time': '08:00', 'reason': 'Morning'},
        ],
      }, expectedCount: 2);
      expect(rejected, isNull);

      final rejectedInvalidTime = ScheduleSuggestionResult.tryParseValidated({
        'needs_medical_judgement': false,
        'message': 'Bad time',
        'suggestions': [
          {'time': '25:99', 'reason': 'Invalid'},
          {'time': '20:00', 'reason': 'Evening'},
        ],
      }, expectedCount: 2);
      expect(rejectedInvalidTime, isNull);

      final accepted = ScheduleSuggestionResult.tryParseValidated({
        'needs_medical_judgement': false,
        'message': 'Fits your meals',
        'suggestions': [
          {'time': '20:00', 'reason': 'After dinner'},
          {'time': '08:00', 'reason': 'After breakfast'},
        ],
      }, expectedCount: 2);
      expect(accepted, isNotNull);
      expect(accepted!.suggestions.map((s) => s.time).toList(), [
        '08:00',
        '20:00',
      ]);
    });

    test('allows medical judgement refusal with empty suggestions', () {
      final res = ScheduleSuggestionResult.tryParseValidated({
        'needs_medical_judgement': true,
        'message': 'Ask your doctor about sliding-scale insulin timing.',
        'suggestions': [],
      }, expectedCount: 2);
      expect(res, isNotNull);
      expect(res!.needsMedicalJudgement, isTrue);
      expect(res.suggestions, isEmpty);
    });
  });

  group('InteractionResult', () {
    test('uses required safety wording when no label match is found', () {
      final res = InteractionResult.fromJson({'found': false, 'matches': []});
      expect(res.found, isFalse);
      expect(
        res.message,
        'No information found. This does not mean the combination is safe. Ask a pharmacist or doctor.',
      );
      expect(res.databaseNote, contains('not a complete interaction database'));
    });

    test('handles malformed JSON safely', () {
      final res = InteractionResult.fromJson('bad');
      expect(res.found, isFalse);
      expect(res.message, InteractionResult.noInfoFoundMessage);
    });
  });

  group('PackageRecognitionResult', () {
    test('refuses loose pills and clears medicine fields', () {
      final loose = PackageRecognitionResult.fromJson({
        'readable': true,
        'is_loose_pills': true,
        'name': 'Guessed Pill',
        'strength': '500 mg',
        'form': 'tablet',
        'refusal_reason': 'Loose pills cannot be identified.',
      });
      expect(loose.readable, isFalse);
      expect(loose.isLoosePills, isTrue);
      expect(loose.name, isNull);
      expect(loose.strength, isNull);
      expect(loose.form, isNull);

      final box = PackageRecognitionResult.fromJson({
        'readable': true,
        'is_loose_pills': false,
        'name': 'Paracetamol',
        'brand': 'Panadol',
        'strength': '500 mg',
        'form': 'tablet',
      });
      expect(box.readable, isTrue);
      expect(box.name, 'Paracetamol');
      expect(box.form, MedicineType.tablet);
    });
  });

  group('VoiceCommandResult', () {
    test('parses known intents and falls back to unknown', () {
      expect(
        VoiceCommandResult.fromJson({
          'intent': 'mark_taken',
          'medicine_query': 'Metformin',
        }).intent,
        VoiceIntent.markTaken,
      );
      expect(
        VoiceCommandResult.fromJson({'intent': 'delete_everything'}).intent,
        VoiceIntent.unknown,
      );
    });
  });
}
