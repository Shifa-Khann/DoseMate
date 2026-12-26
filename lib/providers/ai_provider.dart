import 'package:flutter/foundation.dart';

import '../core/errors/app_failure.dart';
import '../models/ai_extras.dart';
import '../models/interaction_result.dart';
import '../models/medicine.dart';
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
  InteractionResult? _interactionResult;
  PackageRecognitionResult? _packageResult;

  bool get hasConsented => _hasConsented;
  bool get isBusy => _isBusy;
  AppFailure? get error => _error;
  PrescriptionScanResult? get lastScanResult => _lastScanResult;
  String? get weeklySummary => _weeklySummary;
  InteractionResult? get interactionResult => _interactionResult;
  PackageRecognitionResult? get packageResult => _packageResult;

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

  Future<InteractionResult?> checkInteractions(List<Medicine> medicines) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _aiService.checkInteractions(medicines);
      _interactionResult = result;
      return result;
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<ScheduleSuggestionResult?> suggestSchedule({
    required String dailyRoutine,
    required String frequency,
    required int doseCount,
    String? instructions,
  }) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      return await _aiService.suggestSchedule(
        dailyRoutine: dailyRoutine,
        frequency: frequency,
        doseCount: doseCount,
        instructions: instructions,
      );
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<PackageRecognitionResult?> recognizePackage(
    Uint8List imageBytes,
  ) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _aiService.recognizePackage(imageBytes: imageBytes);
      _packageResult = result;
      return result;
    } on AppFailure catch (failure) {
      _error = failure;
      return null;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<VoiceCommandResult?> parseVoiceCommand(String transcript) async {
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      return await _aiService.parseVoiceCommand(transcript);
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
    _interactionResult = null;
    _packageResult = null;
    notifyListeners();
  }
}
