import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/supabase_startup_controller.dart';
import 'package:upp_one/core/models/supabase_startup_result.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/app_startup_page.dart';

const Key splashKey =
    Key('startup_splash_page');

const Key loginKey =
    Key('startup_login_page');

const Key errorKey =
    Key('startup_error_page');

const Key retryKey =
    Key('startup_error_retry');

Widget buildTestApp(
  SupabaseStartupController controller, {
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode:
        isDark ? ThemeMode.dark : ThemeMode.light,
    home: ListenableBuilder(
      listenable: controller,
      builder: (context, child) {
        return AppStartupPage(
          isThemeReady: true,
          startupResult: controller.result,
          onRetry: controller.canRetry
              ? controller.retry
              : null,
          isRetrying: controller.isInitializing,
          onToggleTheme: () {},
        );
      },
    ),
  );
}

Future<void> cleanup(
  WidgetTester tester,
  SupabaseStartupController controller,
) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pump();

  controller.dispose();
}

void main() {
  group('Startup retry integration', () {
    testWidgets(
      'successful initialization opens login',
      (tester) async {
        final controller =
            SupabaseStartupController(
          initializer: () async =>
              const SupabaseStartupResult.ready(),
        );

        await tester.pumpWidget(
          buildTestApp(controller),
        );

        await controller.start();

        await tester.pump();

        await tester.pump(
          const Duration(seconds: 2),
        );

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(controller.attemptCount, 1);

        await cleanup(tester, controller);
      },
    );

    testWidgets(
      'timeout displays startup error and retry',
      (tester) async {
        final controller =
            SupabaseStartupController(
          initializer: () async =>
              const SupabaseStartupResult.failed(
            error: SupabaseStartupError.timeout,
          ),
        );

        await tester.pumpWidget(
          buildTestApp(controller),
        );

        await controller.start();

        await tester.pump();

        expect(
          find.byKey(errorKey),
          findsOneWidget,
        );

        expect(
          find.byKey(retryKey),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );

        expect(controller.canRetry, isTrue);

        await cleanup(tester, controller);
      },
    );

    testWidgets(
      'successful retry recovers from timeout',
      (tester) async {
        int calls = 0;

        final pending =
            Completer<SupabaseStartupResult>();

        final controller =
            SupabaseStartupController(
          initializer: () async {
            calls++;

            if (calls == 1) {
              return const SupabaseStartupResult.failed(
                error: SupabaseStartupError.timeout,
              );
            }

            return pending.future;
          },
        );

        await tester.pumpWidget(
          buildTestApp(controller),
        );

        await controller.start();

        await tester.pump();

        await tester.pump(
          const Duration(seconds: 2),
        );

        expect(
          find.byKey(errorKey),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(retryKey),
        );

        await tester.tap(
          find.byKey(retryKey),
        );

        await tester.pump();

        expect(
          find.byKey(splashKey),
          findsOneWidget,
        );

        expect(controller.isInitializing, isTrue);

        pending.complete(
          const SupabaseStartupResult.ready(),
        );

        await tester.pump();
        await tester.pump();

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(errorKey),
          findsNothing,
        );

        expect(controller.attemptCount, 2);

        await cleanup(tester, controller);
      },
    );

    testWidgets(
      'failed retry returns to startup error',
      (tester) async {
        final controller =
            SupabaseStartupController(
          initializer: () async =>
              const SupabaseStartupResult.failed(
            error: SupabaseStartupError.initializationFailed,
          ),
        );

        await tester.pumpWidget(
          buildTestApp(controller),
        );

        await controller.start();

        await tester.pump();

        await tester.ensureVisible(
          find.byKey(retryKey),
        );

        await tester.tap(
          find.byKey(retryKey),
        );

        await tester.pump();
        await tester.pump();

        expect(
          find.byKey(errorKey),
          findsOneWidget,
        );

        expect(controller.attemptCount, 2);
        expect(controller.canRetry, isTrue);

        expect(
          find.byKey(loginKey),
          findsNothing,
        );

        await cleanup(tester, controller);
      },
    );

    testWidgets(
      'invalid configuration blocks retry',
      (tester) async {
        final controller =
            SupabaseStartupController(
          initializer: () async =>
              const SupabaseStartupResult.failed(
            error: SupabaseStartupError.invalidConfiguration,
          ),
        );

        await tester.pumpWidget(
          buildTestApp(controller),
        );

        await controller.start();

        await tester.pump();

        expect(
          find.byKey(errorKey),
          findsOneWidget,
        );

        expect(
          find.byKey(retryKey),
          findsNothing,
        );

        expect(controller.canRetry, isFalse);

        await controller.retry();

        expect(controller.attemptCount, 1);

        await cleanup(tester, controller);
      },
    );

    testWidgets(
      'concurrent retry requests are blocked',
      (tester) async {
        int calls = 0;

        final pending =
            Completer<SupabaseStartupResult>();

        final controller =
            SupabaseStartupController(
          initializer: () async {
            calls++;

            if (calls == 1) {
              return const SupabaseStartupResult.failed(
                error: SupabaseStartupError.timeout,
              );
            }

            return pending.future;
          },
        );

        await tester.pumpWidget(
          buildTestApp(controller),
        );

        await controller.start();

        await tester.pump();

        final retryFuture = controller.retry();

        await controller.retry();
        await controller.retry();

        await tester.pump();

        expect(controller.attemptCount, 2);
        expect(controller.canRetry, isFalse);
        expect(calls, 2);

        pending.complete(
          const SupabaseStartupResult.ready(),
        );

        await retryFuture;

        await tester.pump();

        await tester.pump(
          const Duration(seconds: 2),
        );

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        await cleanup(tester, controller);
      },
    );

    testWidgets(
      'startup error supports dark theme',
      (tester) async {
        final controller =
            SupabaseStartupController(
          initializer: () async =>
              const SupabaseStartupResult.failed(
            error: SupabaseStartupError.timeout,
          ),
        );

        await tester.pumpWidget(
          buildTestApp(
            controller,
            isDark: true,
          ),
        );

        await controller.start();

        await tester.pump();

        final errorPage =
            find.byKey(errorKey);

        expect(errorPage, findsOneWidget);

        expect(
          Theme.of(
            tester.element(errorPage),
          ).brightness,
          Brightness.dark,
        );

        expect(
          find.byKey(retryKey),
          findsOneWidget,
        );

        await cleanup(tester, controller);
      },
    );

    testWidgets(
      'unexpected initializer error is handled',
      (tester) async {
        final controller =
            SupabaseStartupController(
          initializer: () async {
            throw StateError(
              'Simulated initialization error',
            );
          },
        );

        await tester.pumpWidget(
          buildTestApp(controller),
        );

        await controller.start();

        await tester.pump();

        expect(
          find.byKey(errorKey),
          findsOneWidget,
        );

        expect(
          controller.result.error,
          SupabaseStartupError.unknown,
        );

        expect(
          find.text(
            'Simulated initialization error',
          ),
          findsNothing,
        );

        expect(
          find.byKey(retryKey),
          findsOneWidget,
        );

        await cleanup(tester, controller);
      },
    );
  });
}
