import 'package:flutter/foundation.dart';

import '../core/errors/app_failure.dart';
import '../core/utils/date_utils.dart';
import '../models/adherence_summary.dart';
import '../models/dose_log.dart';
import '../models/dose_occurrence.dart';
import '../models/medicine.dart';
import '../models/reminder.dart';
import '../repositories/dose_repository.dart';
import '../repositories/medicine_repository.dart';
import '../repositories/reminder_repository.dart';
import '../services/dose_calculator.dart';
import '../services/pending_dose_store.dart';

/// Per-medicine adherence summary for Reports.
class MedicineAdherenceBreakdown {
  const MedicineAdherenceBreakdown({
    required this.medicine,
    required this.summary,
  });

  final Medicine medicine;
  final AdherenceSummary summary;
}

/// Daily adherence bucket for charts.
class DailyAdherencePoint {
  const DailyAdherencePoint({required this.date, required this.summary});

  final DateTime date;
  final AdherenceSummary summary;
}

/// Loads dose history over arbitrary ranges for Calendar and Reports.
class HistoryProvider extends ChangeNotifier {
  HistoryProvider({
    required MedicineRepository medicineRepository,
    required ReminderRepository reminderRepository,
    required DoseRepository doseRepository,
    required this._pendingStore,
    this._calculator = const DoseCalculator(),
  }) : _medicineRepo = medicineRepository,
       _reminderRepo = reminderRepository,
       _doseRepo = doseRepository;

  final MedicineRepository _medicineRepo;
  final ReminderRepository _reminderRepo;
  final DoseRepository _doseRepo;
  final PendingDoseStore _pendingStore;
  final DoseCalculator _calculator;

  List<Medicine> _medicines = const [];
  List<Reminder> _reminders = const [];
  List<DoseLog> _logs = const [];
  Map<String, PendingDoseAction> _pending = const {};
  bool _isLoading = false;
  AppFailure? _error;

  bool get isLoading => _isLoading;
  AppFailure? get error => _error;

  Future<void> loadRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _medicineRepo.fetchAll(),
        _reminderRepo.fetchReminders(activeOnly: false),
        _doseRepo.fetchLogsInRange(startDate: startDate, endDate: endDate),
        _pendingStore.loadPendingActions(),
      ]);

      _medicines = results[0] as List<Medicine>;
      _reminders = results[1] as List<Reminder>;
      _logs = results[2] as List<DoseLog>;
      _pending = results[3] as Map<String, PendingDoseAction>;
    } on AppFailure catch (failure) {
      _error = failure;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  List<DoseOccurrence> occurrencesInRange({
    required DateTime startDate,
    required DateTime endDate,
    DateTime? now,
  }) {
    return _calculator.calculate(
      medicines: _medicines,
      reminders: _reminders,
      logs: _logs,
      rangeStart: startDate,
      rangeEnd: endDate,
      now: now ?? DateTime.now(),
      pendingActions: _pending,
    );
  }

  Map<DateTime, List<DoseOccurrence>> occurrencesByDay({
    required DateTime startDate,
    required DateTime endDate,
    DateTime? now,
  }) {
    final all = occurrencesInRange(
      startDate: startDate,
      endDate: endDate,
      now: now,
    );
    final grouped = <DateTime, List<DoseOccurrence>>{};
    for (final occ in all) {
      final key = AppDateUtils.dateOnly(occ.scheduledDate);
      grouped.putIfAbsent(key, () => []).add(occ);
    }
    return grouped;
  }

  List<DailyAdherencePoint> dailySeries({
    required DateTime startDate,
    required DateTime endDate,
    DateTime? now,
  }) {
    final grouped = occurrencesByDay(
      startDate: startDate,
      endDate: endDate,
      now: now,
    );
    final days = AppDateUtils.daysBetween(startDate, endDate);
    final series = <DailyAdherencePoint>[];
    for (var i = 0; i <= days; i++) {
      final day = AppDateUtils.addDays(startDate, i);
      final list = grouped[day] ?? const <DoseOccurrence>[];
      series.add(
        DailyAdherencePoint(date: day, summary: _calculator.summarize(list)),
      );
    }
    return series;
  }

  List<MedicineAdherenceBreakdown> medicineBreakdown(
    List<DoseOccurrence> occurrences,
  ) {
    final grouped = <String, List<DoseOccurrence>>{};
    for (final occ in occurrences) {
      grouped.putIfAbsent(occ.medicine.id, () => []).add(occ);
    }
    final list = grouped.values.map((items) {
      return MedicineAdherenceBreakdown(
        medicine: items.first.medicine,
        summary: _calculator.summarize(items),
      );
    }).toList();

    list.sort(
      (a, b) => a.medicine.name.toLowerCase().compareTo(
        b.medicine.name.toLowerCase(),
      ),
    );
    return list;
  }

  void clear() {
    _medicines = const [];
    _reminders = const [];
    _logs = const [];
    _pending = const {};
    _error = null;
    _isLoading = false;
    notifyListeners();
  }
}
