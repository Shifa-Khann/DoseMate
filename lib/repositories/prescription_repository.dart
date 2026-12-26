import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/errors/app_failure.dart';
import '../core/errors/supabase_error_mapper.dart';
import '../core/utils/date_utils.dart';
import '../models/prescription.dart';
import '../services/storage_service.dart';

/// Reads, uploads, and deletes prescription records and their private images.
class PrescriptionRepository {
  PrescriptionRepository(this._client, this._storage);

  final SupabaseClient _client;
  final StorageService _storage;

  Future<List<Prescription>> fetchAll() async {
    try {
      final rows = await _client
          .from('prescriptions')
          .select()
          .order('prescription_date', ascending: false)
          .order('created_at', ascending: false);
      return rows.map<Prescription>((r) => Prescription.fromJson(r)).toList();
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<Prescription> createPrescription({
    required Uint8List imageBytes,
    DateTime? prescriptionDate,
    String? doctorName,
    String? doctorDetails,
    String? notes,
  }) async {
    final imagePath = await _storage.uploadJpeg(
      bucket: StorageBucket.prescriptions,
      bytes: imageBytes,
    );

    String? clean(String? v) {
      final trimmed = v?.trim();
      return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    }

    try {
      final row = await _client
          .from('prescriptions')
          .insert({
            'image_path': imagePath,
            'prescription_date': prescriptionDate == null
                ? null
                : AppDateUtils.toIsoDate(prescriptionDate),
            'doctor_name': clean(doctorName),
            'doctor_details': clean(doctorDetails),
            'notes': clean(notes),
          })
          .select()
          .single();
      return Prescription.fromJson(row);
    } catch (error) {
      try {
        await _storage.remove(
          bucket: StorageBucket.prescriptions,
          path: imagePath,
        );
      } on AppFailure {
        // Best-effort cleanup of orphaned image.
      }
      throw mapToAppFailure(error);
    }
  }

  /// Deletes the prescription database record and its stored image together.
  Future<void> deletePrescription(Prescription prescription) async {
    try {
      await _client.from('prescriptions').delete().eq('id', prescription.id);
      await _storage.remove(
        bucket: StorageBucket.prescriptions,
        path: prescription.imagePath,
      );
    } catch (error) {
      throw mapToAppFailure(error);
    }
  }

  Future<String> getSignedImageUrl(String path) {
    return _storage.createSignedUrl(
      bucket: StorageBucket.prescriptions,
      path: path,
    );
  }
}
