import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'providers/auth_provider.dart';
import 'providers/medicine_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/settings_provider.dart';
import 'repositories/auth_repository.dart';
import 'repositories/medicine_repository.dart';
import 'repositories/profile_repository.dart';
import 'repositories/reminder_repository.dart';
import 'repositories/stock_repository.dart';
import 'services/settings_storage_service.dart';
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

  final authRepository = AuthRepository(client);
  final profileRepository = ProfileRepository(client, storageService);
  final reminderRepository = ReminderRepository(client);
  final stockRepository = StockRepository(client);
  final medicineRepository = MedicineRepository(
    client,
    reminderRepository,
    stockRepository,
    storageService,
  );

  final authProvider = AuthProvider(authRepository);
  final profileProvider = ProfileProvider(profileRepository, storageService);
  final medicineProvider = MedicineProvider(
    medicineRepository,
    reminderRepository,
    stockRepository,
    storageService,
  );
  final settingsProvider = SettingsProvider(settingsStorage);
  await settingsProvider.load();

  runApp(
    DoseMateApp(
      env: env,
      authProvider: authProvider,
      profileProvider: profileProvider,
      medicineProvider: medicineProvider,
      settingsProvider: settingsProvider,
    ),
  );
}
