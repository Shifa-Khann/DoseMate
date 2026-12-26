import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../core/errors/app_failure.dart';
import '../models/medicine.dart';
import '../models/medicine_stock.dart';
import '../models/reminder.dart';
import '../repositories/medicine_repository.dart';
import '../repositories/reminder_repository.dart';
import '../repositories/stock_repository.dart';
import '../services/storage_service.dart';

/// Holds medicines, active reminders, stock rows, filters, and CRUD actions.
class MedicineProvider extends ChangeNotifier {
  MedicineProvider(
    this._medicineRepo,
    this._reminderRepo,
    this._stockRepo,
    this._storage,
  );

  final MedicineRepository _medicineRepo;
  final ReminderRepository _reminderRepo;
  final StockRepository _stockRepo;
  final StorageService _storage;

  List<Medicine> _medicines = const [];
  Map<String, List<Reminder>> _activeRemindersByMedicine = const {};
  Map<String, MedicineStock> _stockByMedicine = const {};
  final Map<String, String> _signedImageUrls = {};

  String _searchQuery = '';
  MedicineType? _typeFilter;
  bool _isLoading = false;
  bool _isSaving = false;
  AppFailure? _error;

  List<Medicine> get medicines => _medicines;
  String get searchQuery => _searchQuery;
  MedicineType? get typeFilter => _typeFilter;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  AppFailure? get error => _error;

  Medicine? findById(String id) {
    for (final med in _medicines) {
      if (med.id == id) return med;
    }
    return null;
  }

  List<Reminder> remindersFor(String medicineId) =>
      _activeRemindersByMedicine[medicineId] ?? const [];

  MedicineStock? stockFor(String medicineId) => _stockByMedicine[medicineId];

  String? signedImageUrlFor(String? path) =>
      path == null ? null : _signedImageUrls[path];

  void setSearchQuery(String query) {
    final trimmed = query.trim();
    if (_searchQuery == trimmed) return;
    _searchQuery = trimmed;
    notifyListeners();
  }

  void setTypeFilter(MedicineType? type) {
    if (_typeFilter == type) return;
    _typeFilter = type;
    notifyListeners();
  }

  List<Medicine> filteredByStatus(
    MedicineCourseStatus status, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final queryLower = _searchQuery.toLowerCase();

    return _medicines.where((med) {
      if (med.statusOn(ref) != status) return false;
      if (_typeFilter != null && med.type != _typeFilter) return false;
      if (queryLower.isNotEmpty) {
        final nameMatch = med.name.toLowerCase().contains(queryLower);
        final genericMatch = (med.genericName ?? '').toLowerCase().contains(
          queryLower,
        );
        if (!nameMatch && !genericMatch) return false;
      }
      return true;
    }).toList();
  }

  Future<void> loadAll() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _medicineRepo.fetchAll(),
        _reminderRepo.fetchReminders(activeOnly: true),
        _stockRepo.fetchAllByMedicine(),
      ]);

      final meds = results[0] as List<Medicine>;
      final reminders = results[1] as List<Reminder>;
      final stockMap = results[2] as Map<String, MedicineStock>;

      final groupedReminders = <String, List<Reminder>>{};
      for (final reminder in reminders) {
        groupedReminders
            .putIfAbsent(reminder.medicineId, () => [])
            .add(reminder);
      }

      _medicines = List.unmodifiable(meds);
      _activeRemindersByMedicine = groupedReminders;
      _stockByMedicine = stockMap;
      await _warmSignedUrls(meds);
    } on AppFailure catch (failure) {
      _error = failure;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Uint8List?> pickMedicineImage(ImageSource source) async {
    try {
      return await _storage.pickAndCompressImage(
        source: source,
        bucket: StorageBucket.medicineImages,
      );
    } on AppFailure catch (failure) {
      _error = failure;
      notifyListeners();
      return null;
    }
  }

  Future<String?> resolveImageUrl(String? path) async {
    if (path == null || path.isEmpty) return null;
    if (_signedImageUrls.containsKey(path)) return _signedImageUrls[path];
    try {
      final url = await _medicineRepo.getSignedImageUrl(path);
      _signedImageUrls[path] = url;
      notifyListeners();
      return url;
    } on AppFailure {
      return null;
    }
  }

  Future<Medicine?> saveMedicine({
    String? existingId,
    String? previousImagePath,
    Uint8List? newImageBytes,
    bool removeImage = false,
    required MedicineSaveInput input,
  }) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    String? uploadedPath;

    try {
      String? targetImagePath = previousImagePath;
      if (removeImage) {
        targetImagePath = null;
      } else if (newImageBytes != null) {
        uploadedPath = await _medicineRepo.uploadMedicineImage(newImageBytes);
        targetImagePath = uploadedPath;
      }

      final resolvedInput = MedicineSaveInput(
        name: input.name,
        genericName: input.genericName,
        dosage: input.dosage,
        type: input.type,
        startDate: input.startDate,
        endDate: input.endDate,
        instructions: input.instructions,
        doctorName: input.doctorName,
        prescriptionId: input.prescriptionId,
        imagePath: targetImagePath,
        reminders: input.reminders,
        trackStock: input.trackStock,
        stockQuantity: input.stockQuantity,
        minStockQuantity: input.minStockQuantity,
        expiryDate: input.expiryDate,
      );

      final bundle = existingId == null
          ? await _medicineRepo.createMedicine(resolvedInput)
          : await _medicineRepo.updateMedicine(
              id: existingId,
              input: resolvedInput,
            );

      if (previousImagePath != null && previousImagePath != targetImagePath) {
        try {
          await _medicineRepo.removeMedicineImage(previousImagePath);
        } on AppFailure {
          // Best-effort cleanup of replaced photo.
        }
        _signedImageUrls.remove(previousImagePath);
      }

      _upsertBundleLocally(bundle);
      if (bundle.medicine.imagePath != null) {
        await resolveImageUrl(bundle.medicine.imagePath);
      }
      return bundle.medicine;
    } on AppFailure catch (failure) {
      if (uploadedPath != null) {
        try {
          await _medicineRepo.removeMedicineImage(uploadedPath);
        } on AppFailure {
          // Best-effort rollback of unreferenced upload.
        }
      }
      _error = failure;
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> archiveMedicine(String id) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      final updated = await _medicineRepo.archiveMedicine(id);
      final list = _medicines
          .map((m) => m.id == id ? updated : m)
          .toList(growable: false);
      _medicines = List.unmodifiable(list);
      _activeRemindersByMedicine = {..._activeRemindersByMedicine}..remove(id);
      return true;
    } on AppFailure catch (failure) {
      _error = failure;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> restoreMedicine(String id) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      final updated = await _medicineRepo.restoreMedicine(id);
      final list = _medicines
          .map((m) => m.id == id ? updated : m)
          .toList(growable: false);
      _medicines = List.unmodifiable(list);
      return true;
    } on AppFailure catch (failure) {
      _error = failure;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteMedicinePermanently(Medicine medicine) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      await _medicineRepo.deleteMedicinePermanently(
        id: medicine.id,
        imagePath: medicine.imagePath,
      );
      _medicines = List.unmodifiable(
        _medicines.where((m) => m.id != medicine.id),
      );
      _activeRemindersByMedicine = {..._activeRemindersByMedicine}
        ..remove(medicine.id);
      _stockByMedicine = {..._stockByMedicine}..remove(medicine.id);
      if (medicine.imagePath != null) {
        _signedImageUrls.remove(medicine.imagePath);
      }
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
    _medicines = const [];
    _activeRemindersByMedicine = const {};
    _stockByMedicine = const {};
    _signedImageUrls.clear();
    _searchQuery = '';
    _typeFilter = null;
    _error = null;
    _isLoading = false;
    _isSaving = false;
    notifyListeners();
  }

  void _upsertBundleLocally(SavedMedicineBundle bundle) {
    final meds = [..._medicines];
    final idx = meds.indexWhere((m) => m.id == bundle.medicine.id);
    if (idx >= 0) {
      meds[idx] = bundle.medicine;
    } else {
      meds.add(bundle.medicine);
    }
    meds.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _medicines = List.unmodifiable(meds);

    _activeRemindersByMedicine = {
      ..._activeRemindersByMedicine,
      bundle.medicine.id: bundle.reminders,
    };

    final nextStock = {..._stockByMedicine};
    if (bundle.stock != null) {
      nextStock[bundle.medicine.id] = bundle.stock!;
    } else {
      nextStock.remove(bundle.medicine.id);
    }
    _stockByMedicine = nextStock;
  }

  Future<void> _warmSignedUrls(List<Medicine> meds) async {
    final paths = meds
        .map((m) => m.imagePath)
        .whereType<String>()
        .where((p) => p.isNotEmpty)
        .toSet();
    for (final path in paths) {
      try {
        _signedImageUrls[path] = await _medicineRepo.getSignedImageUrl(path);
      } on AppFailure {
        // Ignore individual image failures so the list still renders.
      }
    }
  }
}
