import 'package:dose_mate/core/errors/app_failure.dart';
import 'package:dose_mate/models/dose_log.dart';
import 'package:dose_mate/models/dose_occurrence.dart';
import 'package:dose_mate/repositories/dose_repository.dart';
import 'package:dose_mate/services/dose_sync_service.dart';
import 'package:dose_mate/services/pending_dose_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSharedPreferencesAsync extends Mock
    implements SharedPreferencesAsync {}

class _MockDoseRepository extends Mock implements DoseRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(DoseLogStatus.taken);
  });

  late Map<String, String> backingStorage;
  late _MockSharedPreferencesAsync prefs;
  late _MockDoseRepository doseRepo;

  setUp(() {
    backingStorage = {};
    prefs = _MockSharedPreferencesAsync();
    doseRepo = _MockDoseRepository();

    when(() => prefs.setString(any(), any())).thenAnswer((inv) async {
      backingStorage[inv.positionalArguments[0] as String] =
          inv.positionalArguments[1] as String;
    });
    when(() => prefs.getString(any())).thenAnswer((inv) async {
      return backingStorage[inv.positionalArguments[0] as String];
    });
    when(() => prefs.getKeys())
        .thenAnswer((_) async => backingStorage.keys.toSet());
    when(() => prefs.remove(any())).thenAnswer((inv) async {
      backingStorage.remove(inv.positionalArguments[0] as String);
    });
  });

  test('queued action survives restart, syncs once, and deletes key', () async {
    final action = PendingDoseAction(
      reminderId: 'rem-1',
      scheduledDate: DateTime(2026, 12, 26),
      scheduledAt: DateTime(2026, 12, 26, 9, 0),
      status: DoseLogStatus.taken,
      actedAt: DateTime(2026, 12, 26, 9, 5),
    );

    final storeBeforeRestart = PendingDoseStore(prefs: prefs);
    await storeBeforeRestart.savePendingAction(action);

    // Simulate app restart with new store and sync service instances.
    final storeAfterRestart = PendingDoseStore(prefs: prefs);
    final loaded = await storeAfterRestart.loadPendingActions();
    expect(loaded.containsKey(action.occurrenceKey), isTrue);

    when(
      () => doseRepo.logDose(
        reminderId: action.reminderId,
        scheduledDate: action.scheduledDate,
        scheduledAt: action.scheduledAt,
        status: DoseLogStatus.taken,
        takenAt: any(named: 'takenAt'),
      ),
    ).thenAnswer(
      (_) async => DoseLog(
        id: 'log-1',
        userId: 'u1',
        reminderId: action.reminderId,
        scheduledDate: action.scheduledDate,
        scheduledAt: action.scheduledAt,
        status: DoseLogStatus.taken,
      ),
    );

    final syncService = DoseSyncService(doseRepo, storeAfterRestart);
    final firstFlush = await syncService.flush();
    expect(firstFlush.syncedCount, 1);
    expect(firstFlush.remaining, 0);
    expect(backingStorage, isEmpty);

    // Second flush does nothing because the key was removed after success.
    final secondFlush = await syncService.flush();
    expect(secondFlush.syncedCount, 0);
    verify(
      () => doseRepo.logDose(
        reminderId: action.reminderId,
        scheduledDate: action.scheduledDate,
        scheduledAt: action.scheduledAt,
        status: DoseLogStatus.taken,
        takenAt: any(named: 'takenAt'),
      ),
    ).called(1);
  });

  test('stays saved when sending fails', () async {
    final action = PendingDoseAction(
      reminderId: 'rem-2',
      scheduledDate: DateTime(2026, 12, 26),
      scheduledAt: DateTime(2026, 12, 26, 13, 0),
      status: DoseLogStatus.skipped,
      actedAt: DateTime(2026, 12, 26, 13, 1),
    );

    final store = PendingDoseStore(prefs: prefs);
    await store.savePendingAction(action);

    when(
      () => doseRepo.logDose(
        reminderId: action.reminderId,
        scheduledDate: action.scheduledDate,
        scheduledAt: action.scheduledAt,
        status: DoseLogStatus.skipped,
        takenAt: any(named: 'takenAt'),
      ),
    ).thenThrow(AppFailure.offline);

    final syncService = DoseSyncService(doseRepo, store);
    final result = await syncService.flush();

    expect(result.syncedCount, 0);
    expect(result.remaining, 1);
    expect(backingStorage.containsKey(action.storageKey), isTrue);
  });
}
