import 'package:flutter/foundation.dart';

import '../core/errors/app_failure.dart';
import '../models/medicine.dart';
import '../models/medicine_stock.dart';
import '../repositories/stock_repository.dart';
import '../services/stock_alert_service.dart';

/// Pairs a medicine with its tracked stock record for the stock alerts view.
class StockItem {
  const StockItem({required this.medicine, required this.stock});

  final Medicine medicine;
  final MedicineStock stock;
}

/// Manages medicine stock updates, refills, and one-time stock/expiry alerts.
class StockProvider extends ChangeNotifier {
  StockProvider(this._repository, this._alertService);

  final StockRepository _repository;
  final StockAlertService _alertService;

  bool _isSaving = false;
  AppFailure? _error;

  bool get isSaving => _isSaving;
  AppFailure? get error => _error;

  Future<void> evaluateAlerts({
    required List<Medicine> medicines,
    required Map<String, MedicineStock> stockByMedicine,
  }) {
    return _alertService.checkAndNotify(
      medicines: medicines,
      stockByMedicine: stockByMedicine,
    );
  }

  Future<MedicineStock?> saveStock({
    required String medicineId,
    required double quantity,
    required double minQuantity,
    required DateTime? expiryDate,
  }) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      return await _repository.upsertStock(
        medicineId: medicineId,
        quantity: quantity,
        minQuantity: minQuantity,
        expiryDate: expiryDate,
      );
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<MedicineStock?> markOutOfStock({
    required String medicineId,
    required double minQuantity,
    required DateTime? expiryDate,
  }) {
    return saveStock(
      medicineId: medicineId,
      quantity: 0,
      minQuantity: minQuantity,
      expiryDate: expiryDate,
    );
  }

  Future<bool> disableTracking(String medicineId) async {
    _isSaving = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.deleteStock(medicineId);
      return true;
    } on AppFailure catch (failure) {
      _error = failure;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<void> clearAlertsOnLogout() => _alertService.clearAll();
}
