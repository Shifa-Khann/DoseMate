import 'package:dose_mate/models/dose_log.dart';
import 'package:dose_mate/models/dose_occurrence.dart';
import 'package:dose_mate/models/medicine.dart';
import 'package:dose_mate/models/medicine_stock.dart';
import 'package:dose_mate/models/prescription.dart';
import 'package:dose_mate/models/profile.dart';
import 'package:dose_mate/models/reminder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Profile', () {
    test('round-trips JSON and computes age accurately', () {
      final json = {
        'id': 'u1',
        'name': 'Amina Khan',
        'date_of_birth': '1990-06-15',
        'avatar_path': 'u1/avatar.jpg',
        'created_at': '2026-01-01T10:00:00.000Z',
        'updated_at': '2026-01-02T10:00:00.000Z',
      };
      final profile = Profile.fromJson(json);
      expect(profile.toJson()['date_of_birth'], '1990-06-15');
      expect(profile.age(now: DateTime(2026, 6, 14)), 35);
      expect(profile.age(now: DateTime(2026, 6, 15)), 36);
      expect(profile.copyWith(clearDateOfBirth: true).dateOfBirth, isNull);
    });
  });

  group('Medicine', () {
    test(
      'round-trips JSON and classifies active, upcoming, completed, archived',
      () {
        final med = Medicine.fromJson({
          'id': 'm1',
          'user_id': 'u1',
          'prescription_id': null,
          'name': 'Amoxicillin',
          'generic_name': 'Amoxicillin',
          'dosage': '500 mg',
          'type': 'capsule',
          'start_date': '2026-12-10',
          'end_date': '2026-12-20',
          'instructions': 'After food',
          'doctor_name': 'Dr. Patel',
          'image_path': null,
          'is_archived': false,
        });

        expect(med.toJson()['type'], 'capsule');
        expect(
          med.statusOn(DateTime(2026, 12, 9)),
          MedicineCourseStatus.upcoming,
        );
        expect(
          med.statusOn(DateTime(2026, 12, 10)),
          MedicineCourseStatus.active,
        );
        expect(
          med.statusOn(DateTime(2026, 12, 20)),
          MedicineCourseStatus.active,
        );
        expect(
          med.statusOn(DateTime(2026, 12, 21)),
          MedicineCourseStatus.completed,
        );
        expect(
          med.copyWith(isArchived: true).statusOn(DateTime(2026, 12, 15)),
          MedicineCourseStatus.archived,
        );
      },
    );
  });

  group('Reminder', () {
    test('normalizes time and produces valid sync_reminders payload', () {
      final reminder = Reminder.fromJson({
        'id': 'r1',
        'user_id': 'u1',
        'medicine_id': 'm1',
        'reminder_time': '08:30:00',
        'frequency': 'weekly',
        'days_of_week': [5, 1, 3],
        'interval_days': null,
        'dose_quantity': 2,
        'valid_from': '2026-12-01T00:00:00.000Z',
        'valid_to': null,
      });

      expect(reminder.reminderTime, '08:30');
      expect(reminder.daysOfWeek, [1, 3, 5]);
      expect(reminder.isActive, isTrue);
      expect(reminder.frequencySummary, 'Mon, Wed, Fri');
      expect(reminder.toSyncPayload(), {
        'reminder_time': '08:30',
        'frequency': 'weekly',
        'days_of_week': [1, 3, 5],
        'interval_days': null,
        'dose_quantity': 2.0,
      });
    });
  });

  group('MedicineStock', () {
    test('round-trips JSON and evaluates stock and expiry flags', () {
      final stock = MedicineStock.fromJson({
        'medicine_id': 'm1',
        'user_id': 'u1',
        'quantity': 4,
        'min_quantity': 5,
        'expiry_date': '2026-12-30',
      });

      expect(stock.toJson()['expiry_date'], '2026-12-30');
      expect(stock.isOutOfStock, isFalse);
      expect(stock.isLowStock, isTrue);
      expect(stock.isExpiringWithin(7, now: DateTime(2026, 12, 25)), isTrue);
      expect(stock.isExpired(now: DateTime(2026, 12, 31)), isTrue);
      expect(stock.copyWith(quantity: 0).isOutOfStock, isTrue);
    });
  });

  group('DoseLog & PendingDoseAction', () {
    test('round-trips DoseLog and PendingDoseAction JSON', () {
      final log = DoseLog.fromJson({
        'id': 'l1',
        'user_id': 'u1',
        'reminder_id': 'r1',
        'scheduled_date': '2026-12-26',
        'scheduled_at': '2026-12-26T08:00:00.000Z',
        'status': 'taken',
        'taken_at': '2026-12-26T08:05:00.000Z',
        'stock_deducted': 1,
      });

      expect(log.occurrenceKey, 'r1|2026-12-26');
      expect(log.toJson()['status'], 'taken');

      final pending = PendingDoseAction.fromJson({
        'reminder_id': 'r1',
        'scheduled_date': '2026-12-26',
        'scheduled_at': '2026-12-26T08:00:00.000Z',
        'status': 'skipped',
        'acted_at': '2026-12-26T08:05:00.000Z',
      });

      expect(pending.storageKey, 'pending_dose_r1_2026-12-26');
      expect(pending.toJson()['status'], 'skipped');
    });
  });

  group('Prescription', () {
    test('round-trips JSON and supports copyWith', () {
      final p = Prescription.fromJson({
        'id': 'p1',
        'user_id': 'u1',
        'image_path': 'u1/rx.jpg',
        'prescription_date': '2026-12-20',
        'doctor_name': 'Dr. Sara',
        'doctor_details': 'City Clinic',
        'notes': 'Take after meals',
      });
      expect(p.toJson()['prescription_date'], '2026-12-20');
      expect(p.copyWith(clearNotes: true).notes, isNull);
    });
  });
}
