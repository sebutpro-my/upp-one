import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/main.dart';
import 'package:upp_one/core/theme/app_theme_storage.dart';

const themeToggleKey = Key('theme_toggle');

ThemeMode currentThemeMode(
  WidgetTester tester,
) {
  return tester.widget<MaterialApp>(
    find.byType(MaterialApp),
  ).themeMode!;
}

Future<void> openApp(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const MyApp(showDesignPreview: true),
  );

  await tester.pumpAndSettle();
}

Future<void> toggleTheme(
  WidgetTester tester,
) async {
  await tester.tap(
    find.byKey(themeToggleKey),
  );

  await tester.pumpAndSettle();
}

Future<void> restartApp(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pumpAndSettle();

  await openApp(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'UPP ONE starts in Light Mode with empty storage',
    (WidgetTester tester) async {
      await openApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      expect(
        find.byKey(themeToggleKey),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE restores saved Dark Mode on startup',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: true,
      });

      await openApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE restores saved Light Mode on startup',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: false,
      });

      await openApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE saves Dark Mode when theme is toggled',
    (WidgetTester tester) async {
      await openApp(tester);

      await toggleTheme(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      final preferences =
          await SharedPreferences.getInstance();

      expect(
        preferences.getBool(
          AppThemeStorage.storageKey,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'UPP ONE saves Light Mode when theme is toggled',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: true,
      });

      await openApp(tester);

      await toggleTheme(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      final preferences =
          await SharedPreferences.getInstance();

      expect(
        preferences.getBool(
          AppThemeStorage.storageKey,
        ),
        isFalse,
      );
    },
  );

  testWidgets(
    'UPP ONE retains Dark Mode after app restart',
    (WidgetTester tester) async {
      await openApp(tester);

      await toggleTheme(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      await restartApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE retains Light Mode after app restart',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: true,
      });

      await openApp(tester);

      await toggleTheme(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      await restartApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE retains latest theme after multiple changes',
    (WidgetTester tester) async {
      await openApp(tester);

      final preferences =
          await SharedPreferences.getInstance();

      for (int i = 0; i < 5; i++) {
        await toggleTheme(tester);

        final expectedDark = i.isEven;

        expect(
          currentThemeMode(tester),
          expectedDark
              ? ThemeMode.dark
              : ThemeMode.light,
        );

        expect(
          preferences.getBool(
            AppThemeStorage.storageKey,
          ),
          expectedDark,
        );
      }

      await restartApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE handles invalid saved theme safely',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: 'invalid',
      });

      await openApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      await toggleTheme(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      final preferences =
          await SharedPreferences.getInstance();

      expect(
        preferences.getBool(
          AppThemeStorage.storageKey,
        ),
        isTrue,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE returns to default after theme reset',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: true,
      });

      await openApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      await tester.runAsync(() async {
        expect(
          await AppThemeStorage.resetTheme(),
          isTrue,
        );
      });

      await restartApp(tester);

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StatusPreview inherits restored Dark Mode',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: true,
      });

      await openApp(tester);

      final openButton = find.text(
        'Buka Pengujian Status',
      );

      await tester.ensureVisible(openButton);
      await tester.pump();
      await tester.tap(openButton);
      await tester.pumpAndSettle();

      final heading = find.text(
        'Pengujian Status dan Notifikasi',
      );

      expect(heading, findsOneWidget);

      final context = tester.element(heading);

      expect(
        Theme.of(context).brightness,
        Brightness.dark,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        currentThemeMode(tester),
        ThemeMode.dark,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StatusPreview inherits restored Light Mode',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        AppThemeStorage.storageKey: false,
      });

      await openApp(tester);

      final openButton = find.text(
        'Buka Pengujian Status',
      );

      await tester.ensureVisible(openButton);
      await tester.pump();
      await tester.tap(openButton);
      await tester.pumpAndSettle();

      final heading = find.text(
        'Pengujian Status dan Notifikasi',
      );

      expect(heading, findsOneWidget);

      final context = tester.element(heading);

      expect(
        Theme.of(context).brightness,
        Brightness.light,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        currentThemeMode(tester),
        ThemeMode.light,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
