import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/logout_confirmation_dialog.dart';

const dialogKey = Key(
  'logout_confirmation_dialog',
);

const cancelKey = Key(
  'logout_confirmation_cancel',
);

const confirmKey = Key(
  'logout_confirmation_confirm',
);

const openKey = Key(
  'open_logout_dialog',
);

class LogoutDialogFixture {
  bool? result;

  int completedCalls = 0;

  Future<void> open(
    WidgetTester tester, {
    bool isDark = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: isDark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) {
                return ElevatedButton(
                  key: openKey,
                  onPressed: () async {
                    result =
                        await LogoutConfirmationDialog
                            .show(context);

                    completedCalls++;
                  },
                  child: const Text(
                    'Buka Dialog',
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(
      find.byKey(openKey),
    );

    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets(
    'Logout dialog displays required information',
    (tester) async {
      final fixture = LogoutDialogFixture();

      await fixture.open(tester);

      expect(
        find.byKey(dialogKey),
        findsOneWidget,
      );

      expect(
        find.text('Log Keluar?'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Adakah anda pasti mahu '
          'Log Keluar daripada UPP ONE?',
        ),
        findsOneWidget,
      );

      expect(
        find.byKey(cancelKey),
        findsOneWidget,
      );

      expect(
        find.byKey(confirmKey),
        findsOneWidget,
      );

      expect(fixture.completedCalls, 0);

      await tester.tap(
        find.byKey(cancelKey),
      );

      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Cancel returns false',
    (tester) async {
      final fixture = LogoutDialogFixture();

      await fixture.open(tester);

      await tester.tap(
        find.byKey(cancelKey),
      );

      await tester.pumpAndSettle();

      expect(fixture.result, isFalse);
      expect(fixture.completedCalls, 1);

      expect(
        find.byKey(dialogKey),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Confirmation returns true',
    (tester) async {
      final fixture = LogoutDialogFixture();

      await fixture.open(tester);

      await tester.tap(
        find.byKey(confirmKey),
      );

      await tester.pumpAndSettle();

      expect(fixture.result, isTrue);
      expect(fixture.completedCalls, 1);

      expect(
        find.byKey(dialogKey),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Outside tap does not confirm or dismiss',
    (tester) async {
      final fixture = LogoutDialogFixture();

      await fixture.open(tester);

      await tester.tapAt(
        const Offset(5, 5),
      );

      await tester.pumpAndSettle();

      expect(
        find.byKey(dialogKey),
        findsOneWidget,
      );

      expect(fixture.result, isNull);
      expect(fixture.completedCalls, 0);

      await tester.tap(
        find.byKey(cancelKey),
      );

      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Back action cancels logout',
    (tester) async {
      final fixture = LogoutDialogFixture();

      await fixture.open(tester);

      await tester.binding.handlePopRoute();

      await tester.pumpAndSettle();

      expect(fixture.result, isFalse);
      expect(fixture.completedCalls, 1);

      expect(
        find.byKey(dialogKey),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Logout dialog supports dark mode',
    (tester) async {
      final fixture = LogoutDialogFixture();

      await fixture.open(
        tester,
        isDark: true,
      );

      final context = tester.element(
        find.byKey(dialogKey),
      );

      expect(
        Theme.of(context).brightness,
        Brightness.dark,
      );

      expect(
        find.byKey(cancelKey),
        findsOneWidget,
      );

      expect(
        find.byKey(confirmKey),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(confirmKey),
      );

      await tester.pumpAndSettle();

      expect(fixture.result, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
