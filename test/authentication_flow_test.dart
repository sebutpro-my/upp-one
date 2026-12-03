import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/core/models/auth_result.dart';
import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/models/sign_out_result.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/app_startup_page.dart';
import 'package:upp_one/pages/login_page.dart';
import 'package:upp_one/pages/authentication_session_page.dart';
import 'package:upp_one/pages/authentication_success_page.dart';
import 'package:upp_one/widgets/app_button.dart';

const testEmail = 'ujian@example.com';
const testPassword = 'Ujian123!';

const splashKey = Key('startup_splash_page');
const loginKey = Key('startup_login_page');

const sessionKey = Key(
  'startup_authentication_session_page',
);

const successKey = Key(
  'authentication_session_success',
);

const recoveryKey = Key(
  'authentication_session_unavailable',
);

const emailKey = Key('login_email');
const passwordKey = Key('login_password');
const submitKey = Key('login_submit');

const endSessionKey = Key(
  'auth_success_end_session',
);

const recoveryButtonKey = Key(
  'session_recovery_button',
);

const authErrorKey = Key(
  'login_auth_error',
);

const sessionEmailKey = Key(
  'auth_success_email',
);

const splashDuration = Duration(
  milliseconds: 100,
);

AuthSessionInfo createSession({
  String email = testEmail,
  bool expired = false,
}) {
  final now = DateTime.now().toUtc();

  return AuthSessionInfo(
    userId: 'test-user-001',
    email: email,
    expiresAt: expired
        ? now.subtract(
            const Duration(minutes: 1),
          )
        : now.add(
            const Duration(hours: 1),
          ),
  );
}

class FlowFixture {
  AuthSessionInfo? session;

  bool? exists = false;

  int authCalls = 0;
  int signOutCalls = 0;
  int sessionReads = 0;

  Future<AuthResult> Function()?
      customAuthentication;

  Future<SignOutResult> Function()?
      customSignOut;

  void establishSession({
    String email = testEmail,
    bool expired = false,
  }) {
    session = createSession(
      email: email,
      expired: expired,
    );

    exists = true;
  }

  void removeSession() {
    session = null;
    exists = false;
  }

  AuthSessionInfo? readSession() {
    sessionReads++;

    return session;
  }

  Future<AuthResult> authenticate({
    required String email,
    required String password,
  }) async {
    authCalls++;

    final action = customAuthentication;

    if (action != null) {
      return await action();
    }

    establishSession(email: email);

    return const AuthResult.authenticated();
  }

  Future<SignOutResult> signOut() async {
    signOutCalls++;

    final action = customSignOut;

    if (action != null) {
      return await action();
    }

    removeSession();

    return const SignOutResult.signedOut();
  }
}

Future<void> openFlow(
  WidgetTester tester,
  FlowFixture fixture, {
  bool enableFlow = true,
  bool isThemeReady = true,
  bool isSupabaseReady = true,
  bool hasSupabaseError = false,
  bool isDark = false,
  bool finishStartup = true,
  VoidCallback? onToggleTheme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: isDark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: AppStartupPage(
        isThemeReady: isThemeReady,
        isSupabaseReady: isSupabaseReady,
        hasSupabaseError: hasSupabaseError,
        onToggleTheme: onToggleTheme ?? () {},
        splashDuration: splashDuration,
        enableAuthenticationFlow: enableFlow,
        authenticator: fixture.authenticate,
        sessionProvider: fixture.readSession,
        sessionExists: () => fixture.exists,
        signOutAction: fixture.signOut,
      ),
    ),
  );

  await tester.pump();

  if (finishStartup) {
    await tester.pump(splashDuration);
    await tester.pump();
    await tester.pumpAndSettle();
  }
}

Finder emailField() {
  return find.descendant(
    of: find.byKey(emailKey),
    matching: find.byType(TextFormField),
  );
}

Finder passwordField() {
  return find.descendant(
    of: find.byKey(passwordKey),
    matching: find.byType(TextFormField),
  );
}

Future<void> fillCredentials(
  WidgetTester tester, {
  String email = testEmail,
  String password = testPassword,
}) async {
  await tester.ensureVisible(
    emailField(),
  );

  await tester.enterText(
    emailField(),
    email,
  );

  await tester.ensureVisible(
    passwordField(),
  );

  await tester.enterText(
    passwordField(),
    password,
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

Future<void> loginSuccessfully(
  WidgetTester tester,
  FlowFixture fixture,
) async {
  await openFlow(tester, fixture);

  await fillCredentials(tester);

  await pressButton(
    tester,
    submitKey,
  );

  await tester.pumpAndSettle();

  expect(
    find.byKey(successKey),
    findsOneWidget,
  );
}

Future<void> disposeFlow(
  WidgetTester tester,
) async {
  await tester.pumpWidget(
    const SizedBox.shrink(),
  );

  await tester.pump();
}

void main() {
  group('Authentication flow startup', () {
    testWidgets(
      'Splash appears before minimum duration',
      (tester) async {
        final fixture = FlowFixture();

        await openFlow(
          tester,
          fixture,
          finishStartup: false,
        );

        expect(
          find.byKey(splashKey),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );

        await tester.pump(splashDuration);
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Startup without session opens login',
      (tester) async {
        final fixture = FlowFixture();

        await openFlow(tester, fixture);

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );

        expect(fixture.authCalls, 0);
      },
    );

    testWidgets(
      'Existing valid session opens success page',
      (tester) async {
        final fixture = FlowFixture()
          ..establishSession();

        await openFlow(tester, fixture);

        expect(
          find.byKey(sessionKey),
          findsOneWidget,
        );

        expect(
          find.byKey(successKey),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );

        expect(fixture.authCalls, 0);
      },
    );

    testWidgets(
      'Existing expired session opens recovery',
      (tester) async {
        final fixture = FlowFixture()
          ..establishSession(expired: true);

        await openFlow(tester, fixture);

        expect(
          find.byKey(recoveryKey),
          findsOneWidget,
        );

        expect(
          find.byKey(successKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Unknown startup session opens recovery',
      (tester) async {
        final fixture = FlowFixture()
          ..exists = null;

        await openFlow(tester, fixture);

        expect(
          find.byKey(recoveryKey),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Startup does not finish before theme is ready',
      (tester) async {
        final fixture = FlowFixture();

        await openFlow(
          tester,
          fixture,
          isThemeReady: false,
          finishStartup: false,
        );

        await tester.pump(splashDuration);
        await tester.pump();

        expect(
          find.byKey(splashKey),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );

        await disposeFlow(tester);
      },
    );

    testWidgets(
      'Startup waits until Supabase is ready',
      (tester) async {
        final fixture = FlowFixture();

        await openFlow(
          tester,
          fixture,
          isSupabaseReady: false,
          finishStartup: false,
        );

        await tester.pump(splashDuration);
        await tester.pump();

        expect(
          find.byKey(splashKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );

        await disposeFlow(tester);
      },
    );

    testWidgets(
      'Startup error blocks authentication flow',
      (tester) async {
        final fixture = FlowFixture()
          ..establishSession();

        await openFlow(
          tester,
          fixture,
          hasSupabaseError: true,
          finishStartup: false,
        );

        await tester.pump(splashDuration);
        await tester.pump();

        expect(
          find.byKey(
            const Key('startup_error_page'),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );

        await disposeFlow(tester);
      },
    );
  });

  group('Authentication flow login transition', () {
    testWidgets(
      'Successful login opens session and success pages',
      (tester) async {
        final fixture = FlowFixture();

        await loginSuccessfully(
          tester,
          fixture,
        );

        expect(fixture.authCalls, 1);

        expect(
          find.byType(
            AuthenticationSessionPage,
          ),
          findsOneWidget,
        );

        expect(
          find.byType(
            AuthenticationSuccessPage,
          ),
          findsOneWidget,
        );

        expect(
          find.byType(LoginPage),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Displayed identity comes from session data',
      (tester) async {
        final fixture = FlowFixture();

        fixture.customAuthentication =
            () async {
          fixture.establishSession(
            email: 'sesi@example.com',
          );

          return const AuthResult.authenticated();
        };

        await loginSuccessfully(
          tester,
          fixture,
        );

        final emailText = tester.widget<Text>(
          find.byKey(sessionEmailKey),
        );

        expect(
          emailText.data,
          'sesi@example.com',
        );
      },
    );

    testWidgets(
      'Successful auth without session opens recovery',
      (tester) async {
        final fixture = FlowFixture();

        fixture.customAuthentication =
            () async {
          return const AuthResult.authenticated();
        };

        await openFlow(tester, fixture);
        await fillCredentials(tester);

        await pressButton(
          tester,
          submitKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(recoveryKey),
          findsOneWidget,
        );

        expect(
          find.byKey(successKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Failed authentication remains on login page',
      (tester) async {
        final fixture = FlowFixture();

        fixture.customAuthentication =
            () async {
          return const AuthResult.failed(
            error: AuthError.invalidCredentials,
          );
        };

        await openFlow(tester, fixture);
        await fillCredentials(tester);

        await pressButton(
          tester,
          submitKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(authErrorKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Invalid input does not start authentication',
      (tester) async {
        final fixture = FlowFixture();

        await openFlow(tester, fixture);

        await pressButton(
          tester,
          submitKey,
        );

        await tester.pumpAndSettle();

        expect(fixture.authCalls, 0);

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Pending authentication does not navigate early',
      (tester) async {
        final fixture = FlowFixture();

        final pending = Completer<AuthResult>();

        fixture.customAuthentication =
            () => pending.future;

        await openFlow(tester, fixture);
        await fillCredentials(tester);

        await pressButton(
          tester,
          submitKey,
        );

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );

        final button = tester.widget<AppButton>(
          find.byKey(submitKey),
        );

        expect(button.isLoading, isTrue);

        fixture.establishSession();

        pending.complete(
          const AuthResult.authenticated(),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(successKey),
          findsOneWidget,
        );
      },
    );
  });

  group('Authentication flow sign out transition', () {
    testWidgets(
      'Successful sign out returns to login',
      (tester) async {
        final fixture = FlowFixture();

        await loginSuccessfully(
          tester,
          fixture,
        );

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(fixture.signOutCalls, 1);
        expect(fixture.exists, isFalse);

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Returned login page has empty fields',
      (tester) async {
        final fixture = FlowFixture();

        await loginSuccessfully(
          tester,
          fixture,
        );

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        final email = tester.widget<TextFormField>(
          emailField(),
        );

        final password =
            tester.widget<TextFormField>(
          passwordField(),
        );

        expect(
          email.controller?.text,
          isEmpty,
        );

        expect(
          password.controller?.text,
          isEmpty,
        );

        final button = tester.widget<AppButton>(
          find.byKey(submitKey),
        );

        expect(button.onPressed, isNotNull);
      },
    );

    testWidgets(
      'Login and sign out can be repeated',
      (tester) async {
        final fixture = FlowFixture();

        await loginSuccessfully(
          tester,
          fixture,
        );

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        await fillCredentials(
          tester,
          email: 'kedua@example.com',
        );

        await pressButton(
          tester,
          submitKey,
        );

        await tester.pumpAndSettle();

        final emailText = tester.widget<Text>(
          find.byKey(sessionEmailKey),
        );

        expect(
          emailText.data,
          'kedua@example.com',
        );

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(fixture.authCalls, 2);
        expect(fixture.signOutCalls, 2);

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Failed sign out keeps existing session page',
      (tester) async {
        final fixture = FlowFixture();

        fixture.customSignOut = () async {
          return const SignOutResult.failed(
            error: SignOutError.networkError,
          );
        };

        await loginSuccessfully(
          tester,
          fixture,
        );

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(successKey),
          findsOneWidget,
        );

        expect(
          find.byKey(
            const Key(
              'auth_success_session_error',
            ),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Sign out failure with removed session returns to login',
      (tester) async {
        final fixture = FlowFixture();

        fixture.customSignOut = () async {
          fixture.removeSession();

          return const SignOutResult.failed(
            error: SignOutError.networkError,
          );
        };

        await loginSuccessfully(
          tester,
          fixture,
        );

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pump(
          const Duration(milliseconds: 300),
        );

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );

        expect(
          find.text(
            'Sesi setempat telah tiada. '
            'Pembatalan sesi di pelayan '
            'tidak dapat disahkan.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Recovery without session returns to login safely',
      (tester) async {
        final fixture = FlowFixture();

        fixture.customAuthentication =
            () async {
          return const AuthResult.authenticated();
        };

        await openFlow(tester, fixture);
        await fillCredentials(tester);

        await pressButton(
          tester,
          submitKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(recoveryKey),
          findsOneWidget,
        );

        await pressButton(
          tester,
          recoveryButtonKey,
        );

        await tester.pumpAndSettle();

        expect(fixture.signOutCalls, 0);

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );
      },
    );
  });

  group('Authentication flow compatibility', () {
    testWidgets(
      'Disabled authentication flow keeps original behavior',
      (tester) async {
        final fixture = FlowFixture()
          ..establishSession();

        await openFlow(
          tester,
          fixture,
          enableFlow: false,
        );

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        await fillCredentials(tester);

        await pressButton(
          tester,
          submitKey,
        );

        await tester.pump(
          const Duration(milliseconds: 300),
        );

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );

        expect(
          find.text('Log Masuk berjaya.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Dark mode supports complete flow',
      (tester) async {
        final fixture = FlowFixture();

        await openFlow(
          tester,
          fixture,
          isDark: true,
        );

        await fillCredentials(tester);

        await pressButton(
          tester,
          submitKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(successKey),
          findsOneWidget,
        );

        await pressButton(
          tester,
          endSessionKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(loginKey),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Theme change preserves authenticated page',
      (tester) async {
        final fixture = FlowFixture()
          ..establishSession();

        bool isDark = false;

        await tester.pumpWidget(
          StatefulBuilder(
            builder: (context, setState) {
              return MaterialApp(
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: isDark
                    ? ThemeMode.dark
                    : ThemeMode.light,
                home: AppStartupPage(
                  isThemeReady: true,
                  splashDuration: splashDuration,
                  enableAuthenticationFlow: true,
                  authenticator:
                      fixture.authenticate,
                  sessionProvider:
                      fixture.readSession,
                  sessionExists:
                      () => fixture.exists,
                  signOutAction:
                      fixture.signOut,
                  onToggleTheme: () {
                    setState(() {
                      isDark = !isDark;
                    });
                  },
                ),
              );
            },
          ),
        );

        await tester.pump(splashDuration);
        await tester.pumpAndSettle();

        final button = find.byKey(
          const Key(
            'auth_success_theme_toggle',
          ),
        );

        await tester.ensureVisible(button);
        await tester.tap(button);

        await tester.pumpAndSettle();

        expect(isDark, isTrue);

        expect(
          find.byKey(successKey),
          findsOneWidget,
        );

        expect(
          find.byKey(loginKey),
          findsNothing,
        );

        expect(fixture.authCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Disposal during authentication prevents late transition',
      (tester) async {
        final fixture = FlowFixture();

        final pending = Completer<AuthResult>();

        fixture.customAuthentication =
            () => pending.future;

        await openFlow(tester, fixture);
        await fillCredentials(tester);

        await pressButton(
          tester,
          submitKey,
        );

        expect(fixture.authCalls, 1);

        await disposeFlow(tester);

        fixture.establishSession();

        pending.complete(
          const AuthResult.authenticated(),
        );

        await tester.pump();

        expect(
          find.byKey(sessionKey),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
