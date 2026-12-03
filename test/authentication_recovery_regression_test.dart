import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/core/controllers/sign_out_controller.dart';
import 'package:upp_one/core/models/sign_out_result.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/app_startup_page.dart';

import 'authentication_flow_test.dart' as flow;

Future<void> openCustomFlow(
  WidgetTester tester,
  flow.FlowFixture fixture, {
  required bool? Function() sessionExists,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: AppStartupPage(
        isThemeReady: true,
        onToggleTheme: () {},
        splashDuration: flow.splashDuration,
        enableAuthenticationFlow: true,
        authenticator: fixture.authenticate,
        sessionProvider: fixture.readSession,
        sessionExists: sessionExists,
        signOutAction: fixture.signOut,
      ),
    ),
  );

  await tester.pump(
    flow.splashDuration,
  );

  await tester.pumpAndSettle();
}

void expectLoginPage() {
  expect(
    find.byKey(flow.loginKey),
    findsOneWidget,
  );

  expect(
    find.byKey(flow.sessionKey),
    findsNothing,
  );

  expect(
    find.byKey(flow.successKey),
    findsNothing,
  );

  expect(
    find.byKey(flow.recoveryKey),
    findsNothing,
  );
}

void expectRecoveryPage() {
  expect(
    find.byKey(flow.recoveryKey),
    findsOneWidget,
  );

  expect(
    find.byKey(flow.successKey),
    findsNothing,
  );

  expect(
    find.byKey(flow.loginKey),
    findsNothing,
  );
}

Future<void> pressRecovery(
  WidgetTester tester,
) async {
  await flow.pressButton(
    tester,
    flow.recoveryButtonKey,
  );

  await tester.pumpAndSettle();
}

void main() {
  group('Startup session recovery regression', () {
    testWidgets(
      'Unknown startup session can recover when absent',
      (tester) async {
        final fixture = flow.FlowFixture()
          ..exists = null;

        await flow.openFlow(
          tester,
          fixture,
        );

        expectRecoveryPage();

        fixture.removeSession();

        await pressRecovery(tester);

        expectLoginPage();

        expect(
          fixture.signOutCalls,
          0,
        );
      },
    );

    testWidgets(
      'Expired startup session can be removed',
      (tester) async {
        final fixture = flow.FlowFixture()
          ..establishSession(
            expired: true,
          );

        await flow.openFlow(
          tester,
          fixture,
        );

        expectRecoveryPage();

        await pressRecovery(tester);

        expectLoginPage();

        expect(
          fixture.signOutCalls,
          1,
        );

        expect(
          fixture.exists,
          isFalse,
        );
      },
    );

    testWidgets(
      'Startup session read exception opens recovery',
      (tester) async {
        final fixture = flow.FlowFixture();

        await openCustomFlow(
          tester,
          fixture,
          sessionExists: () {
            throw StateError(
              'Simulated session read failure',
            );
          },
        );

        expectRecoveryPage();

        expect(
          fixture.authCalls,
          0,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'Existing session without identity requires recovery',
      (tester) async {
        final fixture = flow.FlowFixture()
          ..exists = true
          ..session = null;

        await flow.openFlow(
          tester,
          fixture,
        );

        expectRecoveryPage();

        expect(
          find.byKey(
            flow.sessionEmailKey,
          ),
          findsNothing,
        );

        await pressRecovery(tester);

        expectLoginPage();

        expect(
          fixture.signOutCalls,
          1,
        );
      },
    );
  });

  group('Inconsistent sign out recovery regression', () {
    testWidgets(
      'Remaining session can be removed on retry',
      (tester) async {
        final fixture = flow.FlowFixture();

        fixture.customSignOut = () async {
          if (fixture.signOutCalls > 1) {
            fixture.removeSession();
          }

          return const SignOutResult.signedOut();
        };

        await flow.loginSuccessfully(
          tester,
          fixture,
        );

        await flow.pressButton(
          tester,
          flow.endSessionKey,
        );

        await tester.pumpAndSettle();

        expectRecoveryPage();

        expect(
          fixture.exists,
          isTrue,
        );

        await pressRecovery(tester);

        expectLoginPage();

        expect(
          fixture.signOutCalls,
          2,
        );
      },
    );

    testWidgets(
      'Unknown sign out state blocks login transition',
      (tester) async {
        final fixture = flow.FlowFixture();

        fixture.customSignOut = () async {
          fixture.session = null;
          fixture.exists = null;

          return const SignOutResult.signedOut();
        };

        await flow.loginSuccessfully(
          tester,
          fixture,
        );

        await flow.pressButton(
          tester,
          flow.endSessionKey,
        );

        await tester.pumpAndSettle();

        expectRecoveryPage();

        await pressRecovery(tester);

        expectRecoveryPage();

        expect(
          fixture.signOutCalls,
          1,
        );

        fixture.removeSession();

        await pressRecovery(tester);

        expectLoginPage();
      },
    );

    testWidgets(
      'Unknown state that becomes present permits retry',
      (tester) async {
        final fixture = flow.FlowFixture();

        fixture.customSignOut = () async {
          if (fixture.signOutCalls == 1) {
            fixture.session = null;
            fixture.exists = null;
          } else {
            fixture.removeSession();
          }

          return const SignOutResult.signedOut();
        };

        await flow.loginSuccessfully(
          tester,
          fixture,
        );

        await flow.pressButton(
          tester,
          flow.endSessionKey,
        );

        await tester.pumpAndSettle();

        expectRecoveryPage();

        fixture.establishSession();

        await pressRecovery(tester);

        expectLoginPage();

        expect(
          fixture.signOutCalls,
          2,
        );
      },
    );

    testWidgets(
      'Repeated inconsistent responses remain recoverable',
      (tester) async {
        final fixture = flow.FlowFixture();

        fixture.customSignOut = () async {
          if (fixture.signOutCalls >= 3) {
            fixture.removeSession();
          }

          return const SignOutResult.signedOut();
        };

        await flow.loginSuccessfully(
          tester,
          fixture,
        );

        await flow.pressButton(
          tester,
          flow.endSessionKey,
        );

        await tester.pumpAndSettle();

        expectRecoveryPage();

        await pressRecovery(tester);

        expectRecoveryPage();

        expect(
          fixture.signOutCalls,
          2,
        );

        await pressRecovery(tester);

        expectLoginPage();

        expect(
          fixture.signOutCalls,
          3,
        );
      },
    );
  });

  group('Authentication transition callback regression', () {
    testWidgets(
      'Session ended callback does not repeat session read',
      (tester) async {
        final fixture = flow.FlowFixture()
          ..establishSession();

        int readsAfterRemoval = 0;

        await openCustomFlow(
          tester,
          fixture,
          sessionExists: () {
            if (fixture.exists == false) {
              readsAfterRemoval++;

              if (readsAfterRemoval == 1) {
                return false;
              }

              return null;
            }

            return fixture.exists;
          },
        );

        expect(
          find.byKey(flow.successKey),
          findsOneWidget,
        );

        await flow.pressButton(
          tester,
          flow.endSessionKey,
        );

        // Use bounded pumps so a loading
        // regression cannot settle indefinitely.

        await tester.pump();

        await tester.pump(
          const Duration(milliseconds: 300),
        );

        expectLoginPage();

        expect(
          readsAfterRemoval,
          1,
        );

        expect(
          fixture.signOutCalls,
          1,
        );
      },
    );

    testWidgets(
      'Disposal during sign out prevents late transition',
      (tester) async {
        final fixture = flow.FlowFixture();

        final pending =
            Completer<SignOutResult>();

        fixture.customSignOut =
            () => pending.future;

        await flow.loginSuccessfully(
          tester,
          fixture,
        );

        await flow.pressButton(
          tester,
          flow.endSessionKey,
        );

        expect(
          fixture.signOutCalls,
          1,
        );

        await flow.disposeFlow(
          tester,
        );

        fixture.removeSession();

        pending.complete(
          const SignOutResult.signedOut(),
        );

        await tester.pump();

        expect(
          find.byKey(flow.loginKey),
          findsNothing,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );

    testWidgets(
      'Recovery returns to a fresh login form',
      (tester) async {
        final fixture = flow.FlowFixture()
          ..establishSession(
            expired: true,
          );

        await flow.openFlow(
          tester,
          fixture,
        );

        expectRecoveryPage();

        await pressRecovery(tester);

        expectLoginPage();

        final email =
            tester.widget<TextFormField>(
          flow.emailField(),
        );

        final password =
            tester.widget<TextFormField>(
          flow.passwordField(),
        );

        expect(
          email.controller?.text,
          isEmpty,
        );

        expect(
          password.controller?.text,
          isEmpty,
        );
      },
    );

    testWidgets(
      'Recovered flow permits a fresh successful login',
      (tester) async {
        final fixture = flow.FlowFixture()
          ..exists = null;

        await flow.openFlow(
          tester,
          fixture,
        );

        expectRecoveryPage();

        fixture.removeSession();

        await pressRecovery(tester);

        expectLoginPage();

        await flow.fillCredentials(
          tester,
          email: 'pemulihan@example.com',
        );

        await flow.pressButton(
          tester,
          flow.submitKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(flow.successKey),
          findsOneWidget,
        );

        final email = tester.widget<Text>(
          find.byKey(
            flow.sessionEmailKey,
          ),
        );

        expect(
          email.data,
          'pemulihan@example.com',
        );

        expect(
          fixture.authCalls,
          1,
        );

        expect(
          tester.takeException(),
          isNull,
        );
      },
    );
  });

  group('SignOutController recovery reset regression', () {
    test(
      'Recovery reset preserves idle state',
      () {
        final controller =
            SignOutController(
          signOutAction: () async {
            return const SignOutResult.signedOut();
          },
        );

        addTearDown(controller.dispose);

        int notifications = 0;

        controller.addListener(() {
          notifications++;
        });

        controller.resetForSessionRecovery();

        expect(
          controller.isIdle,
          isTrue,
        );

        expect(
          controller.canSignOut,
          isTrue,
        );

        expect(
          controller.attemptCount,
          0,
        );

        expect(
          notifications,
          0,
        );
      },
    );

    test(
      'Recovery reset enables retry after signed out',
      () async {
        int calls = 0;

        final controller =
            SignOutController(
          signOutAction: () async {
            calls++;

            return const SignOutResult.signedOut();
          },
        );

        addTearDown(controller.dispose);

        await controller.signOut();

        expect(
          controller.isSignedOut,
          isTrue,
        );

        expect(
          controller.canSignOut,
          isFalse,
        );

        controller.resetForSessionRecovery();

        expect(
          controller.isIdle,
          isTrue,
        );

        expect(
          controller.canSignOut,
          isTrue,
        );

        expect(
          controller.attemptCount,
          1,
        );

        await controller.signOut();

        expect(
          controller.isSignedOut,
          isTrue,
        );

        expect(
          controller.attemptCount,
          2,
        );

        expect(calls, 2);
      },
    );

    test(
      'Recovery reset does not clear failed state',
      () async {
        final controller =
            SignOutController(
          signOutAction: () async {
            return const SignOutResult.failed(
              error: SignOutError.networkError,
            );
          },
        );

        addTearDown(controller.dispose);

        await controller.signOut();

        expect(
          controller.hasError,
          isTrue,
        );

        controller.resetForSessionRecovery();

        expect(
          controller.hasError,
          isTrue,
        );

        expect(
          controller.canSignOut,
          isTrue,
        );

        expect(
          controller.attemptCount,
          1,
        );
      },
    );

    test(
      'Recovery reset cannot interrupt pending sign out',
      () async {
        final pending =
            Completer<SignOutResult>();

        final controller =
            SignOutController(
          signOutAction: () => pending.future,
        );

        addTearDown(controller.dispose);

        final request =
            controller.signOut();

        expect(
          controller.isSigningOut,
          isTrue,
        );

        controller.resetForSessionRecovery();

        expect(
          controller.isSigningOut,
          isTrue,
        );

        expect(
          controller.canSignOut,
          isFalse,
        );

        expect(
          controller.attemptCount,
          1,
        );

        pending.complete(
          const SignOutResult.signedOut(),
        );

        await request;

        expect(
          controller.isSignedOut,
          isTrue,
        );

        expect(
          controller.attemptCount,
          1,
        );
      },
    );
  });
}
