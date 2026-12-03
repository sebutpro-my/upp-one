import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/models/sign_out_result.dart';
import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/authentication_session_page.dart';
import 'package:upp_one/pages/authentication_success_page.dart';
import 'package:upp_one/widgets/app_button.dart';

const testUserId = 'test-user-001';
const testEmail = 'ujian@example.com';

const successKey = Key(
  'authentication_session_success',
);

const unavailableKey = Key(
  'authentication_session_unavailable',
);

const emailKey = Key(
  'auth_success_email',
);

const endSessionKey = Key(
  'auth_success_end_session',
);

const recoveryButtonKey = Key(
  'session_recovery_button',
);

const recoveryErrorKey = Key(
  'session_recovery_error',
);

const successErrorKey = Key(
  'auth_success_session_error',
);

AuthSessionInfo createSession({
  String userId = testUserId,
  String email = testEmail,
}) {
  return AuthSessionInfo(
    userId: userId,
    email: email,
    expiresAt: DateTime.now().toUtc().add(
      const Duration(hours: 1),
    ),
  );
}

class SessionFixture {
  AuthSessionInfo? session = createSession();

  bool? exists = true;

  int actionCalls = 0;

  int endedCalls = 0;

  Future<SignOutResult> Function()?
      customAction;

  Future<SignOutResult> signOut() async {
    actionCalls++;

    final action = customAction;

    if (action != null) {
      return await action();
    }

    session = null;
    exists = false;

    return const SignOutResult.signedOut();
  }
}

Future<void> openPage(
  WidgetTester tester,
  SessionFixture fixture, {
  bool isDark = false,
  VoidCallback? onToggleTheme,
  AuthSessionInfo? Function()?
      sessionProvider,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: isDark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: AuthenticationSessionPage(
        onSessionEnded: () {
          fixture.endedCalls++;
        },
        onToggleTheme: onToggleTheme,
        sessionProvider: sessionProvider ??
            () => fixture.session,
        sessionExists: () =>
            fixture.exists,
        signOutAction: fixture.signOut,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> pressButton(
  WidgetTester tester,
  Key key,
) async {
  final button = find.byKey(key);

  expect(button, findsOneWidget);

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();

  await tester.tap(button);
  await tester.pump();
}

Future<void> disposePage(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pump();
}

void main() {
  group('AuthenticationSessionPage session validation', () {
    testWidgets(
      'Valid session displays success page',
      (tester) async {
        final fixture = SessionFixture();

        await openPage(tester, fixture);

        expect(
          find.byType(
            AuthenticationSuccessPage,
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(successKey),
          findsOneWidget,
        );

        expect(
          find.byKey(unavailableKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Email is obtained from session provider',
      (tester) async {
        final fixture = SessionFixture();

        fixture.session = createSession(
          email: 'kakitangan@example.com',
        );

        await openPage(tester, fixture);

        final email = tester.widget<Text>(
          find.byKey(emailKey),
        );

        expect(
          email.data,
          'kakitangan@example.com',
        );
      },
    );

    testWidgets(
      'Missing session displays recovery page',
      (tester) async {
        final fixture = SessionFixture()
          ..session = null
          ..exists = false;

        await openPage(tester, fixture);

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );

        expect(
          find.text('Sesi Tidak Tersedia'),
          findsOneWidget,
        );

        expect(
          find.byKey(successKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Expired session is rejected',
      (tester) async {
        final fixture = SessionFixture();

        fixture.session = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
          expiresAt: DateTime.now()
              .toUtc()
              .subtract(
                const Duration(minutes: 1),
              ),
        );

        await openPage(tester, fixture);

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );

        expect(
          find.byKey(emailKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Session without expiry is rejected',
      (tester) async {
        final fixture = SessionFixture();

        fixture.session =
            const AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
        );

        await openPage(tester, fixture);

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Session without user ID is rejected',
      (tester) async {
        final fixture = SessionFixture();

        fixture.session = createSession(
          userId: '',
        );

        await openPage(tester, fixture);

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );

        expect(
          find.byKey(successKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Session without email is rejected',
      (tester) async {
        final fixture = SessionFixture();

        fixture.session = createSession(
          email: '   ',
        );

        await openPage(tester, fixture);

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Session provider exception is handled safely',
      (tester) async {
        final fixture = SessionFixture();

        await openPage(
          tester,
          fixture,
          sessionProvider: () {
            throw StateError(
              'Simulated session failure',
            );
          },
        );

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );

        expect(
          find.byKey(successKey),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('AuthenticationSessionPage sign out', () {
    testWidgets(
      'Active session has enabled end session button',
      (tester) async {
        final fixture = SessionFixture();

        await openPage(tester, fixture);

        final button = tester.widget<AppButton>(
          find.byKey(endSessionKey),
        );

        expect(button.onPressed, isNotNull);
        expect(button.isLoading, isFalse);
        expect(fixture.actionCalls, 0);
      },
    );

    testWidgets(
      'Successful sign out invokes session ended callback',
      (tester) async {
        final fixture = SessionFixture();

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pump();

        expect(fixture.actionCalls, 1);
        expect(fixture.endedCalls, 1);
        expect(fixture.exists, isFalse);

        await disposePage(tester);
      },
    );

    testWidgets(
      'Already missing session skips sign out request',
      (tester) async {
        final fixture = SessionFixture()
          ..session = null
          ..exists = false;

        await openPage(tester, fixture);

        await pressButton(
          tester,
          recoveryButtonKey,
        );

        await tester.pump();

        expect(fixture.actionCalls, 0);
        expect(fixture.endedCalls, 1);

        await disposePage(tester);
      },
    );

    testWidgets(
      'Loading disables end session button',
      (tester) async {
        final fixture = SessionFixture();

        final pending =
            Completer<SignOutResult>();

        fixture.customAction =
            () => pending.future;

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        final button = tester.widget<AppButton>(
          find.byKey(endSessionKey),
        );

        expect(button.isLoading, isTrue);
        expect(button.onPressed, isNull);
        expect(fixture.endedCalls, 0);

        fixture.session = null;
        fixture.exists = false;

        pending.complete(
          const SignOutResult.signedOut(),
        );

        await tester.pump();
        await disposePage(tester);
      },
    );

    testWidgets(
      'Repeated action is blocked during loading',
      (tester) async {
        final fixture = SessionFixture();

        final pending =
            Completer<SignOutResult>();

        fixture.customAction =
            () => pending.future;

        await openPage(tester, fixture);

        final callback =
            tester.widget<AppButton>(
          find.byKey(endSessionKey),
        ).onPressed!;

        callback();
        callback();
        callback();

        await tester.pump();

        expect(fixture.actionCalls, 1);
        expect(fixture.endedCalls, 0);

        fixture.session = null;
        fixture.exists = false;

        pending.complete(
          const SignOutResult.signedOut(),
        );

        await tester.pump();
        await tester.pump();

        expect(fixture.endedCalls, 1);

        await disposePage(tester);
      },
    );

    testWidgets(
      'Recovery page can end an existing expired session',
      (tester) async {
        final fixture = SessionFixture();

        fixture.session = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
          expiresAt: DateTime.now()
              .toUtc()
              .subtract(
                const Duration(minutes: 1),
              ),
        );

        await openPage(tester, fixture);

        expect(
          find.byKey(recoveryButtonKey),
          findsOneWidget,
        );

        await pressButton(
          tester,
          recoveryButtonKey,
        );

        await tester.pump();

        expect(fixture.actionCalls, 1);
        expect(fixture.endedCalls, 1);

        await disposePage(tester);
      },
    );
  });

  group('AuthenticationSessionPage failure and recovery', () {
    testWidgets(
      'Sign out failure with active session displays error',
      (tester) async {
        final fixture = SessionFixture();

        fixture.customAction = () async {
          return const SignOutResult.failed(
            error: SignOutError.networkError,
          );
        };

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(successErrorKey),
          findsOneWidget,
        );

        expect(
          find.text(
            'Sambungan ke pelayan gagal. '
            'Sila semak sambungan internet anda.',
          ),
          findsOneWidget,
        );

        expect(fixture.endedCalls, 0);
      },
    );

    testWidgets(
      'Retry succeeds after sign out failure',
      (tester) async {
        final fixture = SessionFixture();

        fixture.customAction = () async {
          if (fixture.actionCalls == 1) {
            return const SignOutResult.failed(
              error: SignOutError.networkError,
            );
          }

          fixture.session = null;
          fixture.exists = false;

          return const SignOutResult.signedOut();
        };

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(fixture.endedCalls, 0);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pump();

        expect(fixture.actionCalls, 2);
        expect(fixture.endedCalls, 1);

        await disposePage(tester);
      },
    );

    testWidgets(
      'Failed request with removed session ends local flow',
      (tester) async {
        final fixture = SessionFixture();

        fixture.customAction = () async {
          fixture.session = null;
          fixture.exists = false;

          return const SignOutResult.failed(
            error: SignOutError.networkError,
          );
        };

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pump(
          const Duration(milliseconds: 300),
        );

        expect(fixture.endedCalls, 1);

        expect(
          find.text(
            'Sesi setempat telah tiada. '
            'Pembatalan sesi di pelayan '
            'tidak dapat disahkan.',
          ),
          findsOneWidget,
        );

        await disposePage(tester);
      },
    );

    testWidgets(
      'Signed out result with remaining session opens recovery',
      (tester) async {
        final fixture = SessionFixture();

        fixture.customAction = () async {
          return const SignOutResult.signedOut();
        };

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );

        expect(
          find.byKey(recoveryErrorKey),
          findsOneWidget,
        );

        expect(
          find.text(
            'Semak Semula Sesi',
          ),
          findsOneWidget,
        );

        expect(fixture.endedCalls, 0);
      },
    );

    testWidgets(
      'Recovery can retry after inconsistent signed out result',
      (tester) async {
        final fixture = SessionFixture();

        fixture.customAction = () async {
          if (fixture.actionCalls > 1) {
            fixture.session = null;
            fixture.exists = false;
          }

          return const SignOutResult.signedOut();
        };

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(recoveryButtonKey),
          findsOneWidget,
        );

        await pressButton(
          tester,
          recoveryButtonKey,
        );

        await tester.pump();

        expect(fixture.actionCalls, 2);
        expect(fixture.endedCalls, 1);

        await disposePage(tester);
      },
    );

    testWidgets(
      'Unknown session state does not falsely end session',
      (tester) async {
        final fixture = SessionFixture();

        fixture.customAction = () async {
          fixture.session = null;
          fixture.exists = null;

          return const SignOutResult.signedOut();
        };

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(fixture.endedCalls, 0);

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );

        expect(
          find.byKey(recoveryErrorKey),
          findsOneWidget,
        );

        await pressButton(
          tester,
          recoveryButtonKey,
        );

        await tester.pumpAndSettle();

        expect(fixture.actionCalls, 1);
        expect(fixture.endedCalls, 0);

        fixture.exists = false;

        await pressButton(
          tester,
          recoveryButtonKey,
        );

        await tester.pump();

        expect(fixture.endedCalls, 1);

        await disposePage(tester);
      },
    );
  });

  group('AuthenticationSessionPage lifecycle and layout', () {
    testWidgets(
      'Theme callback is available on success page',
      (tester) async {
        final fixture = SessionFixture();

        int themeCalls = 0;

        await openPage(
          tester,
          fixture,
          onToggleTheme: () {
            themeCalls++;
          },
        );

        final button = find.byKey(
          const Key(
            'auth_success_theme_toggle',
          ),
        );

        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(themeCalls, 1);
      },
    );

    testWidgets(
      'Dark recovery page supports theme callback',
      (tester) async {
        final fixture = SessionFixture()
          ..session = null
          ..exists = false;

        int themeCalls = 0;

        await openPage(
          tester,
          fixture,
          isDark: true,
          onToggleTheme: () {
            themeCalls++;
          },
        );

        final scaffold = tester.widget<Scaffold>(
          find.byKey(unavailableKey),
        );

        expect(
          scaffold.backgroundColor,
          AppColors.background(true),
        );

        final button = find.byKey(
          const Key(
            'session_theme_toggle',
          ),
        );

        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(themeCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Disposal during sign out prevents late callback',
      (tester) async {
        final fixture = SessionFixture();

        final pending =
            Completer<SignOutResult>();

        fixture.customAction =
            () => pending.future;

        await openPage(tester, fixture);

        await pressButton(
          tester,
          endSessionKey,
        );

        expect(fixture.actionCalls, 1);

        await disposePage(tester);

        fixture.session = null;
        fixture.exists = false;

        pending.complete(
          const SignOutResult.signedOut(),
        );

        await tester.pump();

        expect(fixture.endedCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Recovery page supports small screen scrolling',
      (tester) async {
        await tester.binding.setSurfaceSize(
          const Size(320, 568),
        );

        addTearDown(() async {
          await tester.binding.setSurfaceSize(
            null,
          );
        });

        final fixture = SessionFixture()
          ..session = null
          ..exists = false;

        await openPage(
          tester,
          fixture,
          onToggleTheme: () {},
        );

        expect(
          find.byKey(unavailableKey),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(recoveryButtonKey),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(
            recoveryButtonKey,
          ).hitTestable(),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
