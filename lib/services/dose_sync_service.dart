import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../core/errors/app_failure.dart';
import '../models/dose_occurrence.dart';
import '../repositories/dose_repository.dart';
import 'pending_dose_store.dart';

/// Result returned from a single offline queue flush attempt.
class DoseSyncResult {
  const DoseSyncResult({required this.syncedCount, required this.remaining});

  final int syncedCount;
  final int remaining;
}

/// Flushes queued offline dose confirmations to `log_dose` one at a time,
/// deleting each local key only after the server confirms success.
class DoseSyncService {
  DoseSyncService(
    this._doseRepository,
    this._pendingStore, {
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  final DoseRepository _doseRepository;
  final PendingDoseStore _pendingStore;
  final Connectivity _connectivity;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Future<DoseSyncResult>? _activeFlush;

  /// Starts listening for connectivity changes and runs [onSynced] after a
  /// successful flush.
  void startListening({void Function(DoseSyncResult)? onSynced}) {
    _connectivitySub?.cancel();
    _connectivitySub = _connectivity.onConnectivityChanged.listen((results) {
      final online = results.any((r) => r != ConnectivityResult.none);
      if (online) {
        flush().then((result) {
          if (result.syncedCount > 0) onSynced?.call(result);
        });
      }
    });
  }

  /// Flushes every queued action serially. Safe to call repeatedly.
  Future<DoseSyncResult> flush() {
    final existing = _activeFlush;
    if (existing != null) return existing;

    final future = _doFlush().whenComplete(() {
      _activeFlush = null;
    });
    _activeFlush = future;
    return future;
  }

  Future<DoseSyncResult> _doFlush() async {
    final pending = await _pendingStore.loadPendingActions();
    if (pending.isEmpty) {
      return const DoseSyncResult(syncedCount: 0, remaining: 0);
    }

    var synced = 0;
    var remaining = 0;

    for (final action in pending.values) {
      try {
        await _doseRepository.logDose(
          reminderId: action.reminderId,
          scheduledDate: action.scheduledDate,
          scheduledAt: action.scheduledAt,
          status: action.status,
          takenAt: action.actedAt,
        );
        await _pendingStore.deletePendingAction(action.storageKey);
        synced += 1;
      } on AppFailure {
        // Keep the key saved so it retries on next resume/reconnect.
        remaining += 1;
      }
    }

    return DoseSyncResult(syncedCount: synced, remaining: remaining);
  }

  Future<int> pendingCount() async {
    final pending = await _pendingStore.loadPendingActions();
    return pending.length;
  }

  Future<Map<String, PendingDoseAction>> loadPending() =>
      _pendingStore.loadPendingActions();

  void dispose() {
    _connectivitySub?.cancel();
  }
}
