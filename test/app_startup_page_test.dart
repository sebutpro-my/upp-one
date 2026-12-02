import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/app_startup_page.dart';
import 'package:upp_one/pages/splash_page.dart';
import 'package:upp_one/pages/login_page.dart';

Widget buildTestApp({
  bool isThemeReady = true,
  bool isDark = false,
  VoidCallback? onToggleTheme,
  Duration splashDuration =
      const Duration(seconds: 2),
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: AppStartupPage(
      isThemeReady: isThemeReady,
      onToggleTheme: onToggleTheme ?? () {},
      splashDuration: splashDuration,
    ),
  );
}

void expectSplash() {
  expect(
    find.byType(SplashPage),
    findsOneWidget,
  );

  expect(
    find.byType(LoginPage),
    findsNothing,
  );
}

void expectLogin() {
  expect(
    find.byType(SplashPage),
    findsNothing,
  );

  expect(
    find.byType(LoginPage),
    findsOneWidget,
  );
}

Future<void> closeApp(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pump();

  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets(
    'AppStartupPage displays splash initially',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      expectSplash();

      expect(
        find.byKey(
          const Key('startup_splash_page'),
        ),
        findsOneWidget,
      );

      await closeApp(tester);
    },
  );

  testWidgets(
    'AppStartupPage respects minimum splash duration',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pump(
        const Duration(milliseconds: 1999),
      );

      expectSplash();

      await tester.pump(
        const Duration(milliseconds: 1),
      );

      expectLogin();

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppStartupPage waits for theme readiness',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          isThemeReady: false,
        ),
      );

      await tester.pump(
        const Duration(seconds: 3),
      );

      expectSplash();

      await tester.pump(
        const Duration(seconds: 2),
      );

      expectSplash();

      await closeApp(tester);
    },
  );

  testWidgets(
    'AppStartupPage opens login when delayed theme is ready',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          isThemeReady: false,
        ),
      );

      await tester.pump(
        const Duration(seconds: 3),
      );

      expectSplash();

      await tester.pumpWidget(
        buildTestApp(
          isThemeReady: true,
        ),
      );

      await tester.pumpAndSettle();

      expectLogin();

      expect(
        find.byKey(
          const Key('startup_login_page'),
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppStartupPage waits for timer after early theme readiness',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          isThemeReady: false,
        ),
      );

      await tester.pump(
        const Duration(seconds: 1),
      );

      await tester.pumpWidget(
        buildTestApp(
          isThemeReady: true,
        ),
      );

      expectSplash();

      await tester.pump(
        const Duration(milliseconds: 999),
      );

      expectSplash();

      await tester.pump(
        const Duration(milliseconds: 1),
      );

      expectLogin();

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppStartupPage forwards theme toggle callback',
    (WidgetTester tester) async {
      int callbackCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          onToggleTheme: () {
            callbackCount++;
          },
        ),
      );

      await tester.pump(
        const Duration(seconds: 2),
      );

      await tester.pumpAndSettle();

      expectLogin();

      final toggle = find.byKey(
        const Key('login_theme_toggle'),
      );

      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(callbackCount, 1);

      expectLogin();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppStartupPage remains on login during theme changes',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          isDark: false,
        ),
      );

      await tester.pump(
        const Duration(seconds: 2),
      );

      await tester.pumpAndSettle();

      expectLogin();

      await tester.pumpWidget(
        buildTestApp(
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      expectLogin();

      final loginContext = tester.element(
        find.byType(LoginPage),
      );

      expect(
        Theme.of(loginContext).brightness,
        Brightness.dark,
      );

      await tester.pumpWidget(
        buildTestApp(
          isDark: false,
        ),
      );

      await tester.pumpAndSettle();

      expectLogin();

      final lightContext = tester.element(
        find.byType(LoginPage),
      );

      expect(
        Theme.of(lightContext).brightness,
        Brightness.light,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppStartupPage cancels timer when disposed',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pump(
        const Duration(milliseconds: 500),
      );

      expectSplash();

      await closeApp(tester);

      await tester.pump(
        const Duration(seconds: 3),
      );

      expect(
        find.byType(AppStartupPage),
        findsNothing,
      );

      expect(
        find.byType(LoginPage),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
