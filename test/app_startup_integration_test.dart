import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/main.dart';
import 'package:upp_one/core/theme/app_theme_storage.dart';
import 'package:upp_one/pages/splash_page.dart';
import 'package:upp_one/pages/login_page.dart';
import 'package:upp_one/pages/app_startup_page.dart';

Future<void> openApp(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const MyApp(),
  );

  await tester.pump();

  expect(
    find.byType(AppStartupPage),
    findsOneWidget,
  );

  await tester.pump(
    const Duration(seconds: 2),
  );

  await tester.pump();

  await tester.pumpAndSettle();

  expect(
    find.byType(LoginPage),
    findsOneWidget,
  );

  expect(
    find.byType(SplashPage),
    findsNothing,
  );
}

Future<void> closeApp(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pumpAndSettle();
}

Brightness loginBrightness(
  WidgetTester tester,
) {
  final context = tester.element(
    find.byType(LoginPage),
  );

  return Theme.of(context).brightness;
}

Future<void> toggleTheme(
  WidgetTester tester,
) async {
  final toggle = find.byKey(
    const Key('login_theme_toggle'),
  );

  await tester.ensureVisible(toggle);
  await tester.pumpAndSettle();

  await tester.tap(toggle);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );
  });

  testWidgets(
    'MyApp opens splash and login by default',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MyApp(),
      );

      expect(
        find.byType(AppStartupPage),
        findsOneWidget,
      );

      expect(
        find.byType(SplashPage),
        findsOneWidget,
      );

      expect(
        find.byType(LogoPreviewPage),
        findsNothing,
      );

      await tester.pump();

      await tester.pump(
        const Duration(seconds: 2),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(LoginPage),
        findsOneWidget,
      );

      expect(
        find.byType(SplashPage),
        findsNothing,
      );

      expect(
        find.byType(LogoPreviewPage),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MyApp uses light theme on first launch',
    (WidgetTester tester) async {
      await openApp(tester);

      expect(
        loginBrightness(tester),
        Brightness.light,
      );

      expect(
        find.text('Selamat Datang'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MyApp restores saved dark theme on startup',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{
          AppThemeStorage.storageKey: true,
        },
      );

      await openApp(tester);

      expect(
        loginBrightness(tester),
        Brightness.dark,
      );

      expect(
        find.byType(SplashPage),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MyApp restores saved light theme on startup',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{
          AppThemeStorage.storageKey: false,
        },
      );

      await openApp(tester);

      expect(
        loginBrightness(tester),
        Brightness.light,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login theme toggle persists after app restart',
    (WidgetTester tester) async {
      await openApp(tester);

      expect(
        loginBrightness(tester),
        Brightness.light,
      );

      await toggleTheme(tester);

      expect(
        loginBrightness(tester),
        Brightness.dark,
      );

      expect(
        find.byType(SplashPage),
        findsNothing,
      );

      final preferences =
          await SharedPreferences.getInstance();

      expect(
        preferences.getBool(
          AppThemeStorage.storageKey,
        ),
        isTrue,
      );

      await closeApp(tester);

      await openApp(tester);

      expect(
        loginBrightness(tester),
        Brightness.dark,
      );

      await toggleTheme(tester);

      expect(
        loginBrightness(tester),
        Brightness.light,
      );

      expect(
        preferences.getBool(
          AppThemeStorage.storageKey,
        ),
        isFalse,
      );

      await closeApp(tester);

      await openApp(tester);

      expect(
        loginBrightness(tester),
        Brightness.light,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MyApp preserves explicit design preview mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MyApp(
          showDesignPreview: true,
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(LogoPreviewPage),
        findsOneWidget,
      );

      expect(
        find.byType(AppStartupPage),
        findsNothing,
      );

      expect(
        find.byType(SplashPage),
        findsNothing,
      );

      expect(
        find.byType(LoginPage),
        findsNothing,
      );

      expect(
        find.byKey(
          const Key('open_design_system'),
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
