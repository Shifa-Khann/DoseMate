import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'providers/ai_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/history_provider.dart';
import 'providers/medicine_provider.dart';
import 'providers/prescription_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/stock_provider.dart';
import 'providers/today_provider.dart';
import 'repositories/auth_repository.dart';
import 'repositories/chat_repository.dart';
import 'repositories/dose_repository.dart';
import 'repositories/medicine_repository.dart';
import 'repositories/prescription_repository.dart';
import 'repositories/profile_repository.dart';
import 'repositories/reminder_repository.dart';
import 'repositories/stock_repository.dart';
import 'services/ai_consent_service.dart';
import 'services/ai_service.dart';
import 'services/dose_sync_service.dart';
import 'services/local_cache_service.dart';
import 'services/notification_service.dart';
import 'services/pending_dose_store.dart';
import 'services/reminder_scheduler.dart';
import 'services/settings_storage_service.dart';
import 'services/stock_alert_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final env = AppEnv.fromEnvironment();
  if (!env.isValid) {
    runApp(DoseMateApp(env: env));
    return;
  }

  await Supabase.initialize(
    url: env.supabaseUrl,
    publishableKey: env.supabasePublishableKey,
  );

  final client = Supabase.instance.client;
  final storageService = StorageService(client);
  final settingsStorage = SettingsStorageService();
  final cacheService = LocalCacheService();
  final pendingStore = PendingDoseStore();
  final notificationService = NotificationService();
  final aiConsentService = AiConsentService();
  final aiService = AiService(client);

  final appKey = GlobalKey<DoseMateAppState>();
  final launchPayload = await notificationService.initialize(
    onResponse: (response) =>
        appKey.currentState?.handleNotificationResponse(response),
  );

  final authRepository = AuthRepository(client);
  final profileRepository = ProfileRepository(client, storageService);
  final reminderRepository = ReminderRepository(client);
  final stockRepository = StockRepository(client);
  final doseRepository = DoseRepository(client);
  final prescriptionRepository = PrescriptionRepository(client, storageService);
  final chatRepository = ChatRepository(client);
  final medicineRepository = MedicineRepository(
    client,
    reminderRepository,
    stockRepository,
    storageService,
  );

  final syncService = DoseSyncService(doseRepository, pendingStore);
  final scheduler = ReminderScheduler(notificationService, pendingStore);
  final stockAlertService = StockAlertService(notificationService);

  final authProvider = AuthProvider(authRepository);
  final profileProvider = ProfileProvider(profileRepository, storageService);
  final medicineProvider = MedicineProvider(
    medicineRepository,
    reminderRepository,
    stockRepository,
    storageService,
  );
  final prescriptionProvider = PrescriptionProvider(
    prescriptionRepository,
    storageService,
  );
  final stockProvider = StockProvider(stockRepository, stockAlertService);
  final historyProvider = HistoryProvider(
    medicineRepository: medicineRepository,
    reminderRepository: reminderRepository,
    doseRepository: doseRepository,
    pendingStore: pendingStore,
  );
  final aiProvider = AiProvider(aiService, aiConsentService);
  final chatProvider = ChatProvider(chatRepository, aiService);
  final todayProvider = TodayProvider(
    medicineRepository: medicineRepository,
    reminderRepository: reminderRepository,
    stockRepository: stockRepository,
    doseRepository: doseRepository,
    cacheService: cacheService,
    pendingStore: pendingStore,
    syncService: syncService,
    notificationService: notificationService,
    scheduler: scheduler,
    stockAlertService: stockAlertService,
  );
  final settingsProvider = SettingsProvider(settingsStorage);
  await settingsProvider.load();

  runApp(
    DoseMateApp(
      key: appKey,
      env: env,
      authProvider: authProvider,
      profileProvider: profileProvider,
      medicineProvider: medicineProvider,
      todayProvider: todayProvider,
      prescriptionProvider: prescriptionProvider,
      stockProvider: stockProvider,
      historyProvider: historyProvider,
      aiProvider: aiProvider,
      chatProvider: chatProvider,
      storageService: storageService,
      syncService: syncService,
      notificationService: notificationService,
      settingsProvider: settingsProvider,
      initialNotificationPayload: launchPayload,
    ),
  );
}
