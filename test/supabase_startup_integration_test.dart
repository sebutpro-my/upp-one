import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/pages/app_startup_page.dart';

const Key splashKey =
    Key('startup_splash_page');

const Key loginKey =
    Key('startup_login_page');

const Key errorKey =
    Key('startup_error_page');

Widget buildApp({
  bool isThemeReady = true,
  bool isSupabaseReady = true,
  bool hasSupabaseError = false,
  bool isDark = false,
}) {
  return MaterialApp(
    theme: ThemeData.light(),
    darkTheme: ThemeData.dark(),
    themeMode:
        isDark ? ThemeMode.dark : ThemeMode.light,
    home: AppStartupPage(
      isThemeReady: isThemeReady,
      isSupabaseReady: isSupabaseReady,
      hasSupabaseError: hasSupabaseError,
      onToggleTheme: () {},
      splashDuration:
          const Duration(seconds: 2),
    ),
  );
}

Future<void> cleanup(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pump();
}

void main() {
  group('Supabase startup integration', () {
    testWidgets(
      'shows splash while Supabase is pending',
      (tester) async {
        await tester.pumpWidget(
          buildApp(isSupabaseReady: false),
        );

        expect(find.byKey(splashKey), findsOneWidget);
        expect(find.byKey(loginKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'keeps splash after minimum duration if Supabase is pending',
      (tester) async {
        await tester.pumpWidget(
          buildApp(isSupabaseReady: false),
        );

        await tester.pump(
          const Duration(seconds: 3),
        );

        expect(find.byKey(splashKey), findsOneWidget);
        expect(find.byKey(loginKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'shows login when all startup conditions are ready',
      (tester) async {
        await tester.pumpWidget(buildApp());

        await tester.pump(
          const Duration(seconds: 2),
        );

        expect(find.byKey(loginKey), findsOneWidget);
        expect(find.byKey(splashKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'shows login when delayed Supabase becomes ready',
      (tester) async {
        await tester.pumpWidget(
          buildApp(isSupabaseReady: false),
        );

        await tester.pump(
          const Duration(seconds: 3),
        );

        await tester.pumpWidget(buildApp());
        await tester.pump();

        expect(find.byKey(loginKey), findsOneWidget);
        expect(find.byKey(splashKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'waits for theme even when Supabase is ready',
      (tester) async {
        await tester.pumpWidget(
          buildApp(isThemeReady: false),
        );

        await tester.pump(
          const Duration(seconds: 3),
        );

        expect(find.byKey(splashKey), findsOneWidget);
        expect(find.byKey(loginKey), findsNothing);

        await tester.pumpWidget(buildApp());
        await tester.pump();

        expect(find.byKey(loginKey), findsOneWidget);

        await cleanup(tester);
      },
    );

    testWidgets(
      'shows startup error when initialization fails',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            isSupabaseReady: false,
            hasSupabaseError: true,
          ),
        );

        expect(find.byKey(errorKey), findsOneWidget);

        expect(
          find.text('Sistem Belum Bersedia'),
          findsOneWidget,
        );

        expect(find.byKey(loginKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'changes splash to error when initialization fails',
      (tester) async {
        await tester.pumpWidget(
          buildApp(isSupabaseReady: false),
        );

        expect(find.byKey(splashKey), findsOneWidget);

        await tester.pumpWidget(
          buildApp(
            isSupabaseReady: false,
            hasSupabaseError: true,
          ),
        );

        await tester.pump();

        expect(find.byKey(errorKey), findsOneWidget);
        expect(find.byKey(splashKey), findsNothing);
        expect(find.byKey(loginKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'does not show login after timer when error exists',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            isSupabaseReady: false,
            hasSupabaseError: true,
          ),
        );

        await tester.pump(
          const Duration(seconds: 3),
        );

        expect(find.byKey(errorKey), findsOneWidget);
        expect(find.byKey(loginKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'supports startup error in dark mode',
      (tester) async {
        await tester.pumpWidget(
          buildApp(
            isSupabaseReady: false,
            hasSupabaseError: true,
            isDark: true,
          ),
        );

        final Finder errorPage =
            find.byKey(errorKey);

        expect(errorPage, findsOneWidget);

        expect(
          Theme.of(
            tester.element(errorPage),
          ).brightness,
          Brightness.dark,
        );

        expect(find.byKey(loginKey), findsNothing);

        await cleanup(tester);
      },
    );

    testWidgets(
      'theme change does not restart completed startup',
      (tester) async {
        await tester.pumpWidget(buildApp());

        await tester.pump(
          const Duration(seconds: 2),
        );

        expect(find.byKey(loginKey), findsOneWidget);

        await tester.pumpWidget(
          buildApp(isDark: true),
        );

        await tester.pump(
          const Duration(milliseconds: 300),
        );

        expect(find.byKey(loginKey), findsOneWidget);
        expect(find.byKey(splashKey), findsNothing);

        await cleanup(tester);
      },
    );
  });
}
