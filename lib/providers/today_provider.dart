import 'package:flutter/foundation.dart';

import '../core/errors/app_failure.dart';
import '../core/utils/date_utils.dart';
import '../models/adherence_summary.dart';
import '../models/dose_log.dart';
import '../models/dose_occurrence.dart';
import '../models/medicine.dart';
import '../models/medicine_stock.dart';
import '../models/reminder.dart';
import '../repositories/dose_repository.dart';
import '../repositories/medicine_repository.dart';
import '../repositories/reminder_repository.dart';
import '../repositories/stock_repository.dart';
import '../services/dose_calculator.dart';
import '../services/dose_sync_service.dart';
import '../services/local_cache_service.dart';
import '../services/notification_service.dart';
import '../services/pending_dose_store.dart';
import '../services/reminder_scheduler.dart';
import '../services/stock_alert_service.dart';

/// Drives the Home dashboard, offline cache, offline dose queue, notification
/// permission banners, and reminder schedule rebuilds.
class TodayProvider extends ChangeNotifier {
  TodayProvider({
    required MedicineRepository medicineRepository,
    required ReminderRepository reminderRepository,
    required StockRepository stockRepository,
    required DoseRepository doseRepository,
    required this._cacheService,
    required this._pendingStore,
    required this._syncService,
    required this._notificationService,
    required this._scheduler,
    this._stockAlertService,
    this._calculator = const DoseCalculator(),
  }) : _medicineRepo = medicineRepository,
       _reminderRepo = reminderRepository,
       _stockRepo = stockRepository,
       _doseRepo = doseRepository;

  final MedicineRepository _medicineRepo;
  final ReminderRepository _reminderRepo;
  final StockRepository _stockRepo;
  final DoseRepository _doseRepo;
  final LocalCacheService _cacheService;
  final PendingDoseStore _pendingStore;
  final DoseSyncService _syncService;
  final NotificationService _notificationService;
  final ReminderScheduler _scheduler;
  final StockAlertService? _stockAlertService;
  final DoseCalculator _calculator;

  String? _userId;
  List<Medicine> _medicines = const [];
  List<Reminder> _allReminders = const [];
  Map<String, MedicineStock> _stock = const {};
  List<DoseLog> _logs = const [];
  Map<String, PendingDoseAction> _pendingActions = const {};

  bool _isLoading = false;
  bool _isOffline = false;
  bool _notificationsEnabled = true;
  bool _exactAlarmsAllowed = true;
  AppFailure? _error;
  String? _highlightedOccurrenceKey;
  VoidCallback? _onStockChanged;

  bool get isLoading => _isLoading;
  bool get isOffline => _isOffline;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get exactAlarmsAllowed => _exactAlarmsAllowed;
  bool get isNotificationSupported => _notificationService.isSupportedPlatform;
  AppFailure? get error => _error;
  int get pendingSyncCount => _pendingActions.length;
  String? get highlightedOccurrenceKey => _highlightedOccurrenceKey;

  List<DoseOccurrence> get todayOccurrences => _calculator.calculate(
    medicines: _medicines,
    reminders: _allReminders,
    logs: _logs,
    rangeStart: AppDateUtils.dateOnly(DateTime.now()),
    rangeEnd: AppDateUtils.dateOnly(DateTime.now()),
    now: DateTime.now(),
    pendingActions: _pendingActions,
  );

  AdherenceSummary get todaySummary => _calculator.summarize(todayOccurrences);

  List<Medicine> get lowOrOutOfStockMedicines => _medicines.where((m) {
    if (m.isArchived) return false;
    final s = _stock[m.id];
    return s != null && (s.isOutOfStock || s.isLowStock);
  }).toList();

  List<Medicine> get expiringOrExpiredMedicines => _medicines.where((m) {
    if (m.isArchived) return false;
    final s = _stock[m.id];
    return s != null && (s.isExpired() || s.isExpiringWithin(30));
  }).toList();

  void attachStockChangeCallback(VoidCallback? callback) {
    _onStockChanged = callback;
  }

  void highlightOccurrence(String? key) {
    if (_highlightedOccurrenceKey == key) return;
    _highlightedOccurrenceKey = key;
    notifyListeners();
  }

  void clearHighlight() => highlightOccurrence(null);

  /// Returns recent dose history (last [days] days) for a single medicine.
  List<DoseOccurrence> recentHistoryForMedicine(
    String medicineId, {
    int days = 14,
  }) {
    final today = AppDateUtils.dateOnly(DateTime.now());
    final start = AppDateUtils.addDays(today, -(days - 1));
    final meds = _medicines.where((m) => m.id == medicineId).toList();
    if (meds.isEmpty) return const [];
    final rems = _allReminders
        .where((r) => r.medicineId == medicineId)
        .toList();
    final occurrences = _calculator.calculate(
      medicines: meds,
      reminders: rems,
      logs: _logs,
      rangeStart: start,
      rangeEnd: today,
      now: DateTime.now(),
      pendingActions: _pendingActions,
    );
    return occurrences.reversed.toList();
  }

  /// Loads cached data immediately, flushes pending actions, refreshes from
  /// Supabase, saves cache, and rebuilds scheduled notifications.
  Future<void> loadForUser(String userId) async {
    _userId = userId;
    _isLoading = true;
    _error = null;
    notifyListeners();

    await refreshPermissionStatus();
    _pendingActions = await _pendingStore.loadPendingActions();

    final cached = await _cacheService.loadUserData(userId);
    if (cached != null) {
      _medicines = cached.medicines;
      _allReminders = cached.reminders;
      _stock = cached.stock;
      _logs = cached.doseLogs;
      notifyListeners();
    }

    await _syncService.flush();
    _pendingActions = await _pendingStore.loadPendingActions();

    try {
      final today = AppDateUtils.dateOnly(DateTime.now());
      final rangeStart = AppDateUtils.addDays(today, -30);

      final results = await Future.wait([
        _medicineRepo.fetchAll(),
        _reminderRepo.fetchReminders(activeOnly: false),
        _stockRepo.fetchAllByMedicine(),
        _doseRepo.fetchLogsInRange(startDate: rangeStart, endDate: today),
      ]);

      _medicines = results[0] as List<Medicine>;
      _allReminders = results[1] as List<Reminder>;
      _stock = results[2] as Map<String, MedicineStock>;
      _logs = results[3] as List<DoseLog>;
      _isOffline = false;

      await _cacheService.saveUserData(
        userId: userId,
        medicines: _medicines,
        reminders: _allReminders,
        stock: _stock,
        doseLogs: _logs,
      );
    } on AppFailure catch (failure) {
      if (_medicines.isNotEmpty) {
        _isOffline = failure.code == 'offline' || failure.code == 'timeout';
      } else {
        _error = failure;
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }

    await rebuildSchedule();
    await _evaluateStockAlerts();
  }

  Future<void> refresh({bool rebuild = true}) async {
    final userId = _userId;
    if (userId == null) return;
    await loadForUser(userId);
    if (rebuild) await rebuildSchedule();
  }

  Future<void> syncPendingAndRefresh() async {
    final result = await _syncService.flush();
    _pendingActions = await _pendingStore.loadPendingActions();
    if (result.syncedCount > 0 && _userId != null) {
      await loadForUser(_userId!);
      _onStockChanged?.call();
    } else {
      notifyListeners();
    }
  }

  Future<void> refreshPermissionStatus() async {
    final status = await _notificationService.checkPermissionStatus();
    _notificationsEnabled = status.notificationsEnabled;
    _exactAlarmsAllowed = status.exactAlarmsAllowed;
    notifyListeners();
  }

  Future<bool> requestNotificationsPermission() async {
    final granted = await _notificationService.requestNotificationsPermission();
    await refreshPermissionStatus();
    if (granted) await rebuildSchedule();
    return granted;
  }

  Future<bool> requestExactAlarmsPermission() async {
    final granted = await _notificationService.requestExactAlarmsPermission();
    await refreshPermissionStatus();
    await rebuildSchedule();
    return granted;
  }

  Future<void> openNotificationSettings() =>
      _notificationService.openNotificationSettings();

  Future<void> sendTestReminder() =>
      _notificationService.scheduleTestReminder();

  /// Confirms a dose as taken or skipped. Works offline by queuing locally.
  Future<void> confirmDose(
    DoseOccurrence occurrence,
    DoseLogStatus status,
  ) async {
    final now = DateTime.now();
    await _scheduler.cancelForOccurrence(
      reminderId: occurrence.reminder.id,
      dateIso: occurrence.dateIso,
    );

    try {
      final log = await _doseRepo.logDose(
        reminderId: occurrence.reminder.id,
        scheduledDate: occurrence.scheduledDate,
        scheduledAt: occurrence.scheduledAt,
        status: status,
        takenAt: now,
      );
      _upsertLogLocally(log);
      final pending = _pendingActions[occurrence.key];
      if (pending != null) {
        await _pendingStore.deletePendingAction(pending.storageKey);
        _pendingActions = {..._pendingActions}..remove(occurrence.key);
      }
      _isOffline = false;
      await _refreshStockBestEffort();
      await _persistCacheIfPossible();
      _onStockChanged?.call();
    } on AppFailure {
      final action = PendingDoseAction(
        reminderId: occurrence.reminder.id,
        scheduledDate: occurrence.scheduledDate,
        scheduledAt: occurrence.scheduledAt,
        status: status,
        actedAt: now,
      );
      await _pendingStore.savePendingAction(action);
      _pendingActions = {..._pendingActions, occurrence.key: action};
      _isOffline = true;
    }

    notifyListeners();
    await rebuildSchedule();
    await _evaluateStockAlerts();
  }

  /// Undoes a taken/skipped confirmation and restores stock.
  Future<bool> undoDose(DoseOccurrence occurrence) async {
    final pending = _pendingActions[occurrence.key];
    if (pending != null) {
      await _pendingStore.deletePendingAction(pending.storageKey);
      _pendingActions = {..._pendingActions}..remove(occurrence.key);
      notifyListeners();
      await rebuildSchedule();
      return true;
    }

    try {
      await _doseRepo.undoDose(
        reminderId: occurrence.reminder.id,
        scheduledDate: occurrence.scheduledDate,
      );
      _logs = _logs
          .where((l) => l.occurrenceKey != occurrence.key)
          .toList(growable: false);
      await _refreshStockBestEffort();
      await _persistCacheIfPossible();
      _onStockChanged?.call();
      notifyListeners();
      await rebuildSchedule();
      return true;
    } on AppFailure catch (failure) {
      _error = failure;
      notifyListeners();
      return false;
    }
  }

  Future<void> rebuildSchedule() async {
    if (_userId == null) return;
    await _scheduler.rebuild(
      medicines: _medicines,
      reminders: _allReminders,
      logs: _logs,
      pendingActions: _pendingActions,
    );
  }

  /// Attempts to sync queued doses before logout. Returns remaining unsynced
  /// count so the UI can warn the user before wiping local data.
  Future<int> tryFlushBeforeLogout() async {
    final result = await _syncService.flush();
    _pendingActions = await _pendingStore.loadPendingActions();
    notifyListeners();
    return result.remaining;
  }

  /// Cancels all scheduled reminders and clears all cached/queued local data.
  Future<void> clearOnLogout() async {
    await _scheduler.cancelAll();
    await _cacheService.clearAll();
    await _pendingStore.clearAll();
    _userId = null;
    _medicines = const [];
    _allReminders = const [];
    _stock = const {};
    _logs = const [];
    _pendingActions = const {};
    _highlightedOccurrenceKey = null;
    _isOffline = false;
    _error = null;
    notifyListeners();
  }

  void _upsertLogLocally(DoseLog log) {
    final next =
        _logs.where((l) => l.occurrenceKey != log.occurrenceKey).toList()
          ..add(log);
    _logs = next;
  }

  Future<void> _evaluateStockAlerts() async {
    final service = _stockAlertService;
    if (service == null || _userId == null) return;
    await service.checkAndNotify(
      medicines: _medicines,
      stockByMedicine: _stock,
    );
  }

  Future<void> _refreshStockBestEffort() async {
    try {
      _stock = await _stockRepo.fetchAllByMedicine();
    } on AppFailure {
      // Keep existing local stock snapshot if offline.
    }
  }

  Future<void> _persistCacheIfPossible() async {
    final userId = _userId;
    if (userId == null) return;
    await _cacheService.saveUserData(
      userId: userId,
      medicines: _medicines,
      reminders: _allReminders,
      stock: _stock,
      doseLogs: _logs,
    );
  }
}
