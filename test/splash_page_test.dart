import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_logo.dart';
import 'package:upp_one/pages/splash_page.dart';

Widget buildTestApp({
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: const SplashPage(),
  );
}

Future<void> openSplash(
  WidgetTester tester, {
  bool isDark = false,
}) async {
  await tester.pumpWidget(
    buildTestApp(isDark: isDark),
  );

  await tester.pump(
    const Duration(milliseconds: 300),
  );
}

void main() {
  testWidgets(
    'SplashPage displays official logo',
    (WidgetTester tester) async {
      await openSplash(tester);

      expect(
        find.byType(AppLogo),
        findsOneWidget,
      );

      expect(
        find.byKey(const Key('splash_logo')),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SplashPage displays department identity',
    (WidgetTester tester) async {
      await openSplash(tester);

      expect(
        find.text(
          'Unit Pembangunan dan Penyelenggaraan',
        ),
        findsOneWidget,
      );

      expect(
        find.text(
          'Jabatan Agama Islam Negeri Johor',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SplashPage displays official slogan',
    (WidgetTester tester) async {
      await openSplash(tester);

      expect(
        find.text(
          'Satu Sistem. Satu Pusat Data. '
          'Satu Pengurusan.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'SplashPage displays loading indicator',
    (WidgetTester tester) async {
      await openSplash(tester);

      expect(
        find.byKey(
          const Key('splash_loading'),
        ),
        findsOneWidget,
      );

      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
      );

      expect(
        find.text('Memulakan sistem...'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'SplashPage displays system footer',
    (WidgetTester tester) async {
      await openSplash(tester);

      expect(
        find.text('UPP ONE | V1.0'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Sistem Pengurusan Dalaman UPP JAINJ',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'SplashPage uses light theme background',
    (WidgetTester tester) async {
      await openSplash(tester);

      final scaffold =
          tester.widget<Scaffold>(
        find.byType(Scaffold),
      );

      expect(
        scaffold.backgroundColor,
        AppColors.lightBackground,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SplashPage uses dark theme background',
    (WidgetTester tester) async {
      await openSplash(
        tester,
        isDark: true,
      );

      final scaffold =
          tester.widget<Scaffold>(
        find.byType(Scaffold),
      );

      expect(
        scaffold.backgroundColor,
        AppColors.darkBackground,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SplashPage loading indicator adapts to theme',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await openSplash(
          tester,
          isDark: isDark,
        );

        final indicator =
            tester.widget<CircularProgressIndicator>(
          find.byKey(
            const Key('splash_loading'),
          ),
        );

        expect(
          indicator.color,
          AppColors.primary(isDark),
        );

        expect(
          indicator.backgroundColor,
          AppColors.secondarySurface(isDark),
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'SplashPage adapts to mobile screen size',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize =
          const Size(320, 568);

      addTearDown(
        tester.view.resetPhysicalSize,
      );

      addTearDown(
        tester.view.resetDevicePixelRatio,
      );

      await openSplash(tester);

      expect(
        find.byType(SingleChildScrollView),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.text(
          'Sistem Pengurusan Dalaman UPP JAINJ',
        ),
      );

      await tester.pump(
        const Duration(milliseconds: 300),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SplashPage adapts to desktop screen size',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize =
          const Size(1440, 900);

      addTearDown(
        tester.view.resetPhysicalSize,
      );

      addTearDown(
        tester.view.resetDevicePixelRatio,
      );

      await openSplash(tester);

      expect(
        find.byType(AppLogo),
        findsOneWidget,
      );

      expect(
        find.text('Memulakan sistem...'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
