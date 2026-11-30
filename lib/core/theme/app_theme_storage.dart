import 'package:shared_preferences/shared_preferences.dart';

class AppThemeStorage {
  AppThemeStorage._();

  static const String storageKey =
      'upp_one_dark_mode';

  static const bool defaultIsDarkMode = false;

  /// Mendapatkan semula pilihan tema pengguna.
  ///
  /// Light Mode digunakan jika tiada pilihan
  /// disimpan atau storan gagal diakses.
  static Future<bool> loadTheme() async {
    try {
      final preferences =
          await SharedPreferences.getInstance();

      return preferences.getBool(storageKey) ??
          defaultIsDarkMode;
    } catch (_) {
      return defaultIsDarkMode;
    }
  }

  /// Menyimpan pilihan tema pengguna.
  ///
  /// true  = Dark Mode
  /// false = Light Mode
  ///
  /// Mengembalikan true jika penyimpanan berjaya.
  static Future<bool> saveTheme(
    bool isDarkMode,
  ) async {
    try {
      final preferences =
          await SharedPreferences.getInstance();

      return await preferences.setBool(
        storageKey,
        isDarkMode,
      );
    } catch (_) {
      return false;
    }
  }

  /// Menyemak sama ada pilihan tema
  /// yang sah telah disimpan.
  static Future<bool> hasSavedTheme() async {
    try {
      final preferences =
          await SharedPreferences.getInstance();

      return preferences.get(storageKey) is bool;
    } catch (_) {
      return false;
    }
  }

  /// Mengosongkan pilihan tema yang disimpan.
  ///
  /// Aplikasi akan kembali menggunakan
  /// Light Mode apabila tema dimuatkan semula.
  static Future<bool> resetTheme() async {
    try {
      final preferences =
          await SharedPreferences.getInstance();

      return await preferences.remove(
        storageKey,
      );
    } catch (_) {
      return false;
    }
  }
}
