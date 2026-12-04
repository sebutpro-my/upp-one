import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'managed_session_page_test.dart'
    as managed_test;

const logoutKey = Key(
  'auth_success_end_session',
);

const dialogKey = Key(
  'logout_confirmation_dialog',
);

const cancelKey = Key(
  'logout_confirmation_cancel',
);

const confirmKey = Key(
  'logout_confirmation_confirm',
);

Future<void> openLogoutDialog(
  WidgetTester tester,
  managed_test.ManagedSessionFixture fixture,
) async {
  await tester.ensureVisible(
    find.byKey(logoutKey),
  );

  await tester.tap(
    find.byKey(logoutKey),
  );

  await fixture.flush(tester);

  expect(
    find.byKey(dialogKey),
    findsOneWidget,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );
  });

  testWidgets(
    'Cancel logout preserves active session',
    (tester) async {
      final fixture =
          managed_test.ManagedSessionFixture();

      try {
        await fixture.open(tester);

        expect(
          find.text('Log Keluar'),
          findsOneWidget,
        );

        await openLogoutDialog(
          tester,
          fixture,
        );

        await tester.tap(
          find.byKey(cancelKey),
        );

        await fixture.flush(tester);

        expect(
          find.byKey(dialogKey),
          findsNothing,
        );

        expect(
          find.text('Log Masuk Berjaya'),
          findsOneWidget,
        );

        expect(fixture.logoutCalls, 0);
        expect(fixture.endedCalls, 0);
        expect(fixture.exists, isTrue);
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Confirmed logout ends managed session',
    (tester) async {
      final fixture =
          managed_test.ManagedSessionFixture();

      try {
        await fixture.open(tester);

        await openLogoutDialog(
          tester,
          fixture,
        );

        expect(fixture.logoutCalls, 0);

        await tester.tap(
          find.byKey(confirmKey),
        );

        await fixture.flush(tester);

        expect(fixture.logoutCalls, 1);
        expect(fixture.endedCalls, 1);
        expect(fixture.exists, isFalse);

        expect(
          find.byKey(dialogKey),
          findsNothing,
        );

        expect(
          find.text('Log Masuk Berjaya'),
          findsNothing,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Failed confirmed logout keeps access blocked',
    (tester) async {
      final fixture =
          managed_test.ManagedSessionFixture();

      fixture.failLogout = true;

      try {
        await fixture.open(tester);

        await openLogoutDialog(
          tester,
          fixture,
        );

        await tester.tap(
          find.byKey(confirmKey),
        );

        await fixture.flush(tester);

        expect(fixture.logoutCalls, 1);
        expect(fixture.endedCalls, 0);

        expect(
          find.byKey(dialogKey),
          findsNothing,
        );

        expect(
          find.text('Log Masuk Berjaya'),
          findsNothing,
        );

        expect(
          find.byKey(
            const Key(
              'managed_session_blocked',
            ),
          ),
          findsOneWidget,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Automatic logout closes an open confirmation dialog',
    (tester) async {
      final fixture =
          managed_test.ManagedSessionFixture();

      try {
        await fixture.open(tester);

        await openLogoutDialog(
          tester,
          fixture,
        );

        await fixture.advance(
          tester,
          const Duration(minutes: 30),
        );

        await fixture.flush(tester);

        expect(fixture.logoutCalls, 1);
        expect(fixture.endedCalls, 1);
        expect(fixture.exists, isFalse);

        expect(
          find.byKey(dialogKey),
          findsNothing,
        );

        expect(
          find.text('Log Masuk Berjaya'),
          findsNothing,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );
}
