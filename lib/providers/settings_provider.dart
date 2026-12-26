import 'package:flutter/material.dart';

import '../services/settings_storage_service.dart';

/// Holds app-wide preferences such as theme mode.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._storage);

  final SettingsStorageService _storage;
  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;

  Future<void> load() async {
    _themeMode = await _storage.loadThemeMode();
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _storage.saveThemeMode(mode);
  }
}
