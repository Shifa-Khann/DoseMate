import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores lightweight user preferences such as theme mode.
class SettingsStorageService {
  static const String _themeModeKey = 'settings.theme_mode';

  final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  Future<ThemeMode> loadThemeMode() async {
    final raw = await _prefs.getString(_themeModeKey);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeModeKey, mode.name);
  }
}
