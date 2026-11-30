import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/theme/app_theme_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppThemeStorage', () {
    test(
      'uses correct storage key',
      () {
        expect(
          AppThemeStorage.storageKey,
          'upp_one_dark_mode',
        );
      },
    );

    test(
      'uses Light Mode as default theme',
      () {
        expect(
          AppThemeStorage.defaultIsDarkMode,
          isFalse,
        );
      },
    );

    test(
      'loads default theme when storage is empty',
      () async {
        final result =
            await AppThemeStorage.loadTheme();

        expect(result, isFalse);
      },
    );

    test(
      'detects no saved theme in empty storage',
      () async {
        final result =
            await AppThemeStorage.hasSavedTheme();

        expect(result, isFalse);
      },
    );

    test(
      'saves Dark Mode successfully',
      () async {
        final result =
            await AppThemeStorage.saveTheme(true);

        final preferences =
            await SharedPreferences.getInstance();

        expect(result, isTrue);

        expect(
          preferences.getBool(
            AppThemeStorage.storageKey,
          ),
          isTrue,
        );
      },
    );

    test(
      'saves Light Mode successfully',
      () async {
        final result =
            await AppThemeStorage.saveTheme(false);

        final preferences =
            await SharedPreferences.getInstance();

        expect(result, isTrue);

        expect(
          preferences.getBool(
            AppThemeStorage.storageKey,
          ),
          isFalse,
        );
      },
    );

    test(
      'loads previously saved Dark Mode',
      () async {
        SharedPreferences.setMockInitialValues({
          AppThemeStorage.storageKey: true,
        });

        final result =
            await AppThemeStorage.loadTheme();

        expect(result, isTrue);
      },
    );

    test(
      'loads previously saved Light Mode',
      () async {
        SharedPreferences.setMockInitialValues({
          AppThemeStorage.storageKey: false,
        });

        final result =
            await AppThemeStorage.loadTheme();

        expect(result, isFalse);
      },
    );

    test(
      'detects saved Dark Mode preference',
      () async {
        await AppThemeStorage.saveTheme(true);

        final result =
            await AppThemeStorage.hasSavedTheme();

        expect(result, isTrue);
      },
    );

    test(
      'detects saved Light Mode preference',
      () async {
        await AppThemeStorage.saveTheme(false);

        final result =
            await AppThemeStorage.hasSavedTheme();

        expect(result, isTrue);
      },
    );

    test(
      'overwrites previously saved theme',
      () async {
        await AppThemeStorage.saveTheme(true);

        expect(
          await AppThemeStorage.loadTheme(),
          isTrue,
        );

        await AppThemeStorage.saveTheme(false);

        expect(
          await AppThemeStorage.loadTheme(),
          isFalse,
        );

        await AppThemeStorage.saveTheme(true);

        expect(
          await AppThemeStorage.loadTheme(),
          isTrue,
        );
      },
    );

    test(
      'retains latest preference after multiple changes',
      () async {
        final values = [
          true,
          false,
          true,
          false,
          true,
        ];

        for (final value in values) {
          expect(
            await AppThemeStorage.saveTheme(value),
            isTrue,
          );
        }

        expect(
          await AppThemeStorage.loadTheme(),
          values.last,
        );
      },
    );

    test(
      'resets saved theme successfully',
      () async {
        await AppThemeStorage.saveTheme(true);

        final result =
            await AppThemeStorage.resetTheme();

        final preferences =
            await SharedPreferences.getInstance();

        expect(result, isTrue);

        expect(
          preferences.containsKey(
            AppThemeStorage.storageKey,
          ),
          isFalse,
        );

        expect(
          await AppThemeStorage.hasSavedTheme(),
          isFalse,
        );

        expect(
          await AppThemeStorage.loadTheme(),
          isFalse,
        );
      },
    );

    test(
      'reset theme is safe when storage is empty',
      () async {
        final result =
            await AppThemeStorage.resetTheme();

        expect(result, isTrue);

        expect(
          await AppThemeStorage.hasSavedTheme(),
          isFalse,
        );

        expect(
          await AppThemeStorage.loadTheme(),
          isFalse,
        );
      },
    );

    test(
      'falls back safely for invalid stored values',
      () async {
        final invalidValues = <Object>[
          'dark',
          'true',
          1,
          0,
          1.5,
          <String>['dark'],
        ];

        for (final value in invalidValues) {
          SharedPreferences.setMockInitialValues({
            AppThemeStorage.storageKey: value,
          });

          expect(
            await AppThemeStorage.loadTheme(),
            isFalse,
          );

          expect(
            await AppThemeStorage.hasSavedTheme(),
            isFalse,
          );
        }
      },
    );

    test(
      'replaces invalid stored value with valid theme',
      () async {
        SharedPreferences.setMockInitialValues({
          AppThemeStorage.storageKey: 'invalid',
        });

        expect(
          await AppThemeStorage.hasSavedTheme(),
          isFalse,
        );

        expect(
          await AppThemeStorage.saveTheme(true),
          isTrue,
        );

        expect(
          await AppThemeStorage.hasSavedTheme(),
          isTrue,
        );

        expect(
          await AppThemeStorage.loadTheme(),
          isTrue,
        );
      },
    );

    test(
      'saving theme preserves unrelated preferences',
      () async {
        SharedPreferences.setMockInitialValues({
          'upp_one_test_setting': 'retain',
          'upp_one_test_number': 25,
        });

        await AppThemeStorage.saveTheme(true);

        final preferences =
            await SharedPreferences.getInstance();

        expect(
          preferences.getString(
            'upp_one_test_setting',
          ),
          'retain',
        );

        expect(
          preferences.getInt(
            'upp_one_test_number',
          ),
          25,
        );

        expect(
          await AppThemeStorage.loadTheme(),
          isTrue,
        );
      },
    );

    test(
      'reset theme preserves unrelated preferences',
      () async {
        SharedPreferences.setMockInitialValues({
          AppThemeStorage.storageKey: true,
          'upp_one_test_setting': 'retain',
          'upp_one_test_number': 25,
        });

        expect(
          await AppThemeStorage.resetTheme(),
          isTrue,
        );

        final preferences =
            await SharedPreferences.getInstance();

        expect(
          preferences.getString(
            'upp_one_test_setting',
          ),
          'retain',
        );

        expect(
          preferences.getInt(
            'upp_one_test_number',
          ),
          25,
        );

        expect(
          await AppThemeStorage.hasSavedTheme(),
          isFalse,
        );
      },
    );
  });
}
