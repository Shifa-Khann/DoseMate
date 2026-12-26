import 'package:flutter/foundation.dart';

import '../core/errors/app_failure.dart';
import '../models/scan_result.dart';
import '../services/ai_consent_service.dart';
import '../services/ai_service.dart';

/// Manages AI consent, prescription scanning, and weekly summary generation.
class AiProvider extends ChangeNotifier {
  AiProvider(this._aiService, this._consentService);

  final AiService _aiService;
  final AiConsentService _consentService;

  bool _hasConsented = false;
  bool _isBusy = false;
  AppFailure? _error;
  PrescriptionScanResult? _lastScanResult;
  String? _weeklySummary;

  bool get hasConsented => _hasConsented;
  bool get isBusy => _isBusy;
  AppFailure? get error => _error;
  PrescriptionScanResult? get lastScanResult => _lastScanResult;
  String? get weeklySummary => _weeklySummary;

  Future<void> loadConsent() async {
    _hasConsented = await _consentService.hasConsented();
    notifyListeners();
  }

  Future<void> acceptConsent() async {
    await _consentService.setConsented(true);
    _hasConsented = true;
    notifyListeners();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  void clearScan() {
    _lastScanResult = null;
    _error = null;
    notifyListeners();
  }

  Future<PrescriptionScanResult?> scanPrescription(Uint8List imageBytes) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _aiService.scanPrescription(imageBytes: imageBytes);
      _lastScanResult = result;
      return result;
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<String?> generateWeeklySummary({
    required int taken,
    required int skipped,
    required int missed,
    required int? adherencePercent,
    required int? previousAdherencePercent,
    required List<String> medicines,
  }) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final summary = await _aiService.generateWeeklySummary(
        taken: taken,
        skipped: skipped,
        missed: missed,
        adherencePercent: adherencePercent,
        previousAdherencePercent: previousAdherencePercent,
        medicines: medicines,
      );
      _weeklySummary = summary;
      return summary;
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  void clear() {
    _isBusy = false;
    _error = null;
    _lastScanResult = null;
    _weeklySummary = null;
    notifyListeners();
  }
}
