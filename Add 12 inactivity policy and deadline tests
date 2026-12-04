import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/session_timeout_dialog.dart';

const continueKey =
    Key('session_timeout_continue');

const logoutKey =
    Key('session_timeout_logout');

Future<void> openWarningDialog(
  WidgetTester tester, {
  Duration remaining =
      const Duration(minutes: 5),
  bool isDark = false,
  bool isProcessing = false,
  VoidCallback? onContinue,
  VoidCallback? onLogout,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: isDark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return Center(
              child: ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) {
                      return SessionTimeoutDialog(
                        remaining: remaining,
                        onContinue: onContinue,
                        onLogout: onLogout,
                        isProcessing: isProcessing,
                      );
                    },
                  );
                },
                child: const Text(
                  'Open test dialog',
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  await tester.tap(
    find.text('Open test dialog'),
  );

  if (isProcessing) {
    await tester.pump();
    await tester.pump(
      const Duration(milliseconds: 300),
    );
  } else {
    await tester.pumpAndSettle();
  }
}

void main() {
  test('Countdown formats duration correctly', () {
    expect(
      SessionTimeoutDialog.formatRemaining(
        const Duration(minutes: 5),
      ),
      '05:00',
    );

    expect(
      SessionTimeoutDialog.formatRemaining(
        const Duration(
          minutes: 2,
          seconds: 9,
        ),
      ),
      '02:09',
    );

    expect(
      SessionTimeoutDialog.formatRemaining(
        const Duration(milliseconds: 500),
      ),
      '00:01',
    );

    expect(
      SessionTimeoutDialog.formatRemaining(
        Duration.zero,
      ),
      '00:00',
    );

    expect(
      SessionTimeoutDialog.formatRemaining(
        const Duration(seconds: -5),
      ),
      '00:00',
    );
  });

  testWidgets(
    'Warning displays title countdown and actions',
    (tester) async {
      await openWarningDialog(tester);

      expect(
        find.text('Sesi Akan Ditamatkan'),
        findsOneWidget,
      );

      expect(
        find.text('05:00'),
        findsOneWidget,
      );

      expect(
        find.byKey(continueKey),
        findsOneWidget,
      );

      expect(
        find.byKey(logoutKey),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Continue action invokes callback',
    (tester) async {
      int calls = 0;

      await openWarningDialog(
        tester,
        onContinue: () {
          calls++;
        },
      );

      await tester.ensureVisible(
        find.byKey(continueKey),
      );

      await tester.tap(
        find.byKey(continueKey),
      );

      await tester.pump();

      expect(calls, 1);
    },
  );

  testWidgets(
    'Logout action invokes callback',
    (tester) async {
      int calls = 0;

      await openWarningDialog(
        tester,
        onLogout: () {
          calls++;
        },
      );

      await tester.ensureVisible(
        find.byKey(logoutKey),
      );

      await tester.tap(
        find.byKey(logoutKey),
      );

      await tester.pump();

      expect(calls, 1);
    },
  );

  testWidgets(
    'Expired countdown prevents continuation',
    (tester) async {
      int calls = 0;

      await openWarningDialog(
        tester,
        remaining: Duration.zero,
        onContinue: () {
          calls++;
        },
      );

      expect(
        find.text('Sesi Ditamatkan'),
        findsOneWidget,
      );

      expect(
        find.text('00:00'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(continueKey),
      );

      await tester.tap(
        find.byKey(continueKey),
      );

      await tester.pump();

      expect(calls, 0);
    },
  );

  testWidgets(
    'Processing blocks both actions',
    (tester) async {
      int continueCalls = 0;
      int logoutCalls = 0;

      await openWarningDialog(
        tester,
        isProcessing: true,
        onContinue: () {
          continueCalls++;
        },
        onLogout: () {
          logoutCalls++;
        },
      );

      await tester.ensureVisible(
        find.byKey(continueKey),
      );

      await tester.tap(
        find.byKey(continueKey),
      );

      await tester.ensureVisible(
        find.byKey(logoutKey),
      );

      await tester.tap(
        find.byKey(logoutKey),
      );

      await tester.pump();

      expect(continueCalls, 0);
      expect(logoutCalls, 0);

      await tester.pumpWidget(
        const SizedBox.shrink(),
      );
    },
  );

  testWidgets(
    'Dialog supports dark mode',
    (tester) async {
      await openWarningDialog(
        tester,
        isDark: true,
      );

      final context = tester.element(
        find.byKey(
          const Key(
            'session_timeout_dialog',
          ),
        ),
      );

      expect(
        Theme.of(context).brightness,
        Brightness.dark,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Dialog supports small mobile viewport',
    (tester) async {
      tester.view.physicalSize =
          const Size(320, 568);

      tester.view.devicePixelRatio = 1;

      addTearDown(
        tester.view.resetPhysicalSize,
      );

      addTearDown(
        tester.view.resetDevicePixelRatio,
      );

      await openWarningDialog(tester);

      await tester.ensureVisible(
        find.byKey(logoutKey),
      );

      await tester.pumpAndSettle();

      expect(
        find.byKey(logoutKey),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
