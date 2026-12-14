import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemeStorage {
  AppThemeStorage._();

  static const String storageKey = 'upp_one_dark_mode';
  static const String systemModeKey = 'upp_one_follow_system';
  static const bool defaultIsDarkMode = false;
  static const ThemeMode defaultThemeMode = ThemeMode.light;

  /// Preserve the legacy Boolean API and its original default.
  /// In system mode this returns the last explicit Boolean preference.
  static Future<bool> loadTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getBool(storageKey) ?? defaultIsDarkMode;
    } catch (_) {
      return defaultIsDarkMode;
    }
  }

  /// Read the new system preference, falling back to the legacy Boolean.
  static Future<ThemeMode> loadThemeMode() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferences.get(systemModeKey) == true) {
        return ThemeMode.system;
      }
      final isDark = preferences.get(storageKey) == true;
      return isDark ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      return defaultThemeMode;
    }
  }

  /// Legacy callers still save a Boolean and select an explicit mode.
  static Future<bool> saveTheme(bool isDarkMode) {
    return saveThemeMode(isDarkMode ? ThemeMode.dark : ThemeMode.light);
  }

  static Future<bool> saveThemeMode(ThemeMode mode) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (mode == ThemeMode.system) {
        return await preferences.setBool(systemModeKey, true);
      }
      final saved = await preferences.setBool(
        storageKey,
        mode == ThemeMode.dark,
      );
      if (!saved) {
        return false;
      }
      if (preferences.containsKey(systemModeKey)) {
        return await preferences.remove(systemModeKey);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> hasSavedTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return preferences.get(systemModeKey) == true ||
          preferences.get(storageKey) is bool;
    } catch (_) {
      return false;
    }
  }

  /// Clearing both keys restores the original light-mode default.
  static Future<bool> resetTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final systemCleared = !preferences.containsKey(systemModeKey) ||
          await preferences.remove(systemModeKey);
      final legacyCleared = await preferences.remove(storageKey);
      return systemCleared && legacyCleared;
    } catch (_) {
      return false;
    }
  }
}
