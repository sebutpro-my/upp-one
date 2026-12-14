import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upp_one/core/theme/app_theme_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('fresh installation retains light default', () async {
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.light);
    expect(await AppThemeStorage.loadTheme(), isFalse);
    expect(await AppThemeStorage.hasSavedTheme(), isFalse);
  });

  test('legacy false preference loads as explicit light', () async {
    SharedPreferences.setMockInitialValues({AppThemeStorage.storageKey: false});
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.light);
    expect(await AppThemeStorage.hasSavedTheme(), isTrue);
  });

  test('legacy true preference loads as explicit dark', () async {
    SharedPreferences.setMockInitialValues({AppThemeStorage.storageKey: true});
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.dark);
    expect(await AppThemeStorage.loadTheme(), isTrue);
  });

  test('system mode persists without replacing legacy Boolean', () async {
    expect(await AppThemeStorage.saveTheme(true), isTrue);
    expect(await AppThemeStorage.saveThemeMode(ThemeMode.system), isTrue);
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.system);
    expect(await AppThemeStorage.loadTheme(), isTrue);
    expect(await AppThemeStorage.hasSavedTheme(), isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(AppThemeStorage.storageKey), isTrue);
    expect(preferences.getBool(AppThemeStorage.systemModeKey), isTrue);
  });

  test('explicit light replaces system selection', () async {
    expect(await AppThemeStorage.saveThemeMode(ThemeMode.system), isTrue);
    expect(await AppThemeStorage.saveThemeMode(ThemeMode.light), isTrue);
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.light);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(AppThemeStorage.storageKey), isFalse);
    expect(preferences.containsKey(AppThemeStorage.systemModeKey), isFalse);
  });

  test('legacy saveTheme can replace system with explicit dark', () async {
    expect(await AppThemeStorage.saveThemeMode(ThemeMode.system), isTrue);
    expect(await AppThemeStorage.saveTheme(true), isTrue);
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.dark);
    expect(await AppThemeStorage.loadTheme(), isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey(AppThemeStorage.systemModeKey), isFalse);
  });

  test('reset removes both keys and restores original default', () async {
    await AppThemeStorage.saveTheme(true);
    await AppThemeStorage.saveThemeMode(ThemeMode.system);
    expect(await AppThemeStorage.resetTheme(), isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.containsKey(AppThemeStorage.storageKey), isFalse);
    expect(preferences.containsKey(AppThemeStorage.systemModeKey), isFalse);
    expect(await AppThemeStorage.hasSavedTheme(), isFalse);
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.light);
  });

  test('invalid legacy values fall back safely', () async {
    SharedPreferences.setMockInitialValues({
      AppThemeStorage.storageKey: 'invalid',
      AppThemeStorage.systemModeKey: 'invalid',
    });
    expect(await AppThemeStorage.loadThemeMode(), ThemeMode.light);
    expect(await AppThemeStorage.loadTheme(), isFalse);
    expect(await AppThemeStorage.hasSavedTheme(), isFalse);
  });
}
