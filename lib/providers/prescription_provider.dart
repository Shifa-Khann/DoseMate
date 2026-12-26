import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../core/errors/app_failure.dart';
import '../models/prescription.dart';
import '../repositories/prescription_repository.dart';
import '../services/storage_service.dart';

/// Manages uploaded prescriptions and their short-lived signed image URLs.
class PrescriptionProvider extends ChangeNotifier {
  PrescriptionProvider(this._repository, this._storage);

  final PrescriptionRepository _repository;
  final StorageService _storage;

  List<Prescription> _prescriptions = const [];
  final Map<String, String> _signedUrls = {};
  bool _isLoading = false;
  bool _isSaving = false;
  AppFailure? _error;

  List<Prescription> get prescriptions => _prescriptions;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  AppFailure? get error => _error;

  Prescription? findById(String id) {
    for (final item in _prescriptions) {
      if (item.id == id) return item;
    }
    return null;
  }

  String? signedUrlFor(String? path) => path == null ? null : _signedUrls[path];

  Future<void> loadAll() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final list = await _repository.fetchAll();
      _prescriptions = List.unmodifiable(list);
      for (final item in list) {
        try {
          _signedUrls[item.imagePath] = await _repository.getSignedImageUrl(
            item.imagePath,
          );
        } on AppFailure {
          // Allow the rest of the list to load if one URL fails.
        }
      }
    } on AppFailure catch (failure) {
      _error = failure;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Uint8List?> pickImage(ImageSource source) async {
    try {
      return await _storage.pickAndCompressImage(
        source: source,
        bucket: StorageBucket.prescriptions,
      );
    } on AppFailure catch (failure) {
      _error = failure;
      notifyListeners();
      return null;
    }
  }

  Future<Prescription?> createPrescription({
    required Uint8List imageBytes,
    DateTime? prescriptionDate,
    String? doctorName,
    String? doctorDetails,
    String? notes,
  }) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      final created = await _repository.createPrescription(
        imageBytes: imageBytes,
        prescriptionDate: prescriptionDate,
        doctorName: doctorName,
        doctorDetails: doctorDetails,
        notes: notes,
      );
      _prescriptions = List.unmodifiable([created, ..._prescriptions]);
      try {
        _signedUrls[created.imagePath] = await _repository.getSignedImageUrl(
          created.imagePath,
        );
      } on AppFailure {
        // Ignore signed URL failure immediately after upload.
      }
      return created;
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deletePrescription(Prescription prescription) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.deletePrescription(prescription);
      _prescriptions = List.unmodifiable(
        _prescriptions.where((p) => p.id != prescription.id),
      );
      _signedUrls.remove(prescription.imagePath);
      return true;
    } on AppFailure catch (failure) {
      _error = failure;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void clear() {
    _prescriptions = const [];
    _signedUrls.clear();
    _error = null;
    _isLoading = false;
    _isSaving = false;
    notifyListeners();
  }
}
