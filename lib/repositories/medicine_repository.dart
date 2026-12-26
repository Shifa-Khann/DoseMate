import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/supabase_error_mapper.dart';
import '../core/utils/date_utils.dart';
import '../models/medicine.dart';
import '../models/medicine_stock.dart';
import '../models/reminder.dart';
import '../services/storage_service.dart';
import 'reminder_repository.dart';
import 'stock_repository.dart';

/// Input payload for creating or updating a medicine course and its schedule.
class MedicineSaveInput {
  const MedicineSaveInput({
    required this.name,
    this.genericName,
    required this.dosage,
    required this.type,
    required this.startDate,
    this.endDate,
    this.instructions,
    this.doctorName,
    this.prescriptionId,
    this.imagePath,
    required this.reminders,
    this.trackStock = false,
    this.stockQuantity = 0,
    this.minStockQuantity = 5,
    this.expiryDate,
  });

  final String name;
  final String? genericName;
  final String dosage;
  final MedicineType type;
  final DateTime startDate;
  final DateTime? endDate;
  final String? instructions;
  final String? doctorName;
  final String? prescriptionId;
  final String? imagePath;
  final List<ReminderDraft> reminders;
  final bool trackStock;
  final double stockQuantity;
  final double minStockQuantity;
  final DateTime? expiryDate;

  Map<String, dynamic> toMedicineColumns() {
    String? clean(String? v) {
      final trimmed = v?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    }

    return {
      'name': name.trim(),
      'generic_name': clean(genericName),
      'dosage': dosage.trim(),
      'type': type.dbValue,
      'start_date': AppDateUtils.toIsoDate(startDate),
      'end_date': endDate == null ? null : AppDateUtils.toIsoDate(endDate!),
      'instructions': clean(instructions),
      'doctor_name': clean(doctorName),
      'prescription_id': prescriptionId,
      'image_path': imagePath,
    };
  }
}

/// Result returned after creating or updating a medicine course.
class SavedMedicineBundle {
  const SavedMedicineBundle({
    required this.medicine,
    required this.reminders,
    this.stock,
  });

  final Medicine medicine;
  final List<Reminder> reminders;
  final MedicineStock? stock;
}

/// Manages medicines, their synced reminders, optional stock, and photos.
class MedicineRepository {
  MedicineRepository(
    this._client,
    this._reminderRepo,
    this._stockRepo,
    this._storage,
  );

  final SupabaseClient _client;
  final ReminderRepository _reminderRepo;
  final StockRepository _stockRepo;
  final StorageService _storage;

  Future<List<Medicine>> fetchAll() async {
    try {
      final rows = await _client
          .from('medicines')
          .select()
          .order('name', ascending: true);
      return rows.map<Medicine>((row) => Medicine.fromJson(row)).toList();
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<SavedMedicineBundle> createMedicine(MedicineSaveInput input) async {
    try {
      final row = await _client
          .from('medicines')
          .insert(input.toMedicineColumns())
          .select()
          .single();
      final medicine = Medicine.fromJson(row);

      final reminders = await _reminderRepo.syncReminders(
        medicineId: medicine.id,
        reminders: input.reminders,
      );

      MedicineStock? stock;
      if (input.trackStock) {
        stock = await _stockRepo.upsertStock(
          medicineId: medicine.id,
          quantity: input.stockQuantity,
          minQuantity: input.minStockQuantity,
          expiryDate: input.expiryDate,
        );
      }

      return SavedMedicineBundle(
        medicine: medicine,
        reminders: reminders,
        stock: stock,
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<SavedMedicineBundle> updateMedicine({
    required String id,
    required MedicineSaveInput input,
  }) async {
    try {
      final row = await _client
          .from('medicines')
          .update(input.toMedicineColumns())
          .eq('id', id)
          .select()
          .single();
      final medicine = Medicine.fromJson(row);

      final reminders = await _reminderRepo.syncReminders(
        medicineId: id,
        reminders: input.reminders,
      );

      MedicineStock? stock;
      if (input.trackStock) {
        stock = await _stockRepo.upsertStock(
          medicineId: id,
          quantity: input.stockQuantity,
          minQuantity: input.minStockQuantity,
          expiryDate: input.expiryDate,
        );
      } else {
        await _stockRepo.deleteStock(id);
      }

      return SavedMedicineBundle(
        medicine: medicine,
        reminders: reminders,
        stock: stock,
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Archives a medicine and closes its active reminders so history survives.
  Future<Medicine> archiveMedicine(String id) async {
    try {
      await _reminderRepo.syncReminders(medicineId: id, reminders: const []);
      final row = await _client
          .from('medicines')
          .update({'is_archived': true})
          .eq('id', id)
          .select()
          .single();
      return Medicine.fromJson(row);
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Restores an archived medicine without recreating old closed reminders.
  Future<Medicine> restoreMedicine(String id) async {
    try {
      final row = await _client
          .from('medicines')
          .update({'is_archived': false})
          .eq('id', id)
          .select()
          .single();
      return Medicine.fromJson(row);
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  /// Permanently deletes a medicine and cascades its reminders, logs, and stock.
  Future<void> deleteMedicinePermanently({
    required String id,
    String? imagePath,
  }) async {
    try {
      await _client.from('medicines').delete().eq('id', id);
      if (imagePath != null && imagePath.isNotEmpty) {
        await _storage.remove(
          bucket: StorageBucket.medicineImages,
          path: imagePath,
        );
      }
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<String> uploadMedicineImage(Uint8List jpegBytes) {
    return _storage.uploadJpeg(
      bucket: StorageBucket.medicineImages,
      bytes: jpegBytes,
    );
  }

  Future<void> removeMedicineImage(String path) {
    return _storage.remove(bucket: StorageBucket.medicineImages, path: path);
  }

  Future<String> getSignedImageUrl(String path) {
    return _storage.createSignedUrl(
      bucket: StorageBucket.medicineImages,
      path: path,
    );
  }
}
