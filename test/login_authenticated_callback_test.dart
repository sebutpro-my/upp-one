import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/core/models/auth_result.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/login_page.dart';
import 'package:upp_one/widgets/app_button.dart';

const testEmail = 'ujian@example.com';
const testPassword = 'Ujian123!';

const emailKey = Key('login_email');
const passwordKey = Key('login_password');
const submitKey = Key('login_submit');
const authErrorKey = Key('login_auth_error');

typedef TestAuthenticator = Future<AuthResult> Function({
  required String email,
  required String password,
});

class LoginFixture {
  int authCalls = 0;
  int callbackCalls = 0;

  String? receivedEmail;
  String? receivedPassword;

  TestAuthenticator? customAuthenticator;

  Future<AuthResult> authenticate({
    required String email,
    required String password,
  }) async {
    authCalls++;

    receivedEmail = email;
    receivedPassword = password;

    final action = customAuthenticator;

    if (action != null) {
      return await action(
        email: email,
        password: password,
      );
    }

    return const AuthResult.authenticated();
  }

  void onAuthenticated() {
    callbackCalls++;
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

Future<void> openLogin(
  WidgetTester tester,
  LoginFixture fixture, {
  bool withCallback = true,
  bool isDark = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: isDark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: LoginPage(
        authenticator: fixture.authenticate,
        onAuthenticated: withCallback
            ? fixture.onAuthenticated
            : null,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> fillCredentials(
  WidgetTester tester, {
  String email = testEmail,
  String password = testPassword,
}) async {
  await tester.ensureVisible(emailField());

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

Future<void> submitLogin(
  WidgetTester tester,
) async {
  final button = find.byKey(submitKey);

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();

  await tester.tap(button);
  await tester.pump();
}

String readPassword(
  WidgetTester tester,
) {
  final field = tester.widget<TextFormField>(
    passwordField(),
  );

  return field.controller?.text ?? '';
}

void main() {
  group('Login authenticated callback success', () {
    testWidgets(
      'Successful authentication invokes callback once',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        expect(fixture.authCalls, 1);
        expect(fixture.callbackCalls, 1);
      },
    );

    testWidgets(
      'Callback receives completed authentication flow',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        expect(
          fixture.receivedEmail,
          testEmail,
        );

        expect(
          fixture.receivedPassword,
          testPassword,
        );

        expect(fixture.callbackCalls, 1);
      },
    );

    testWidgets(
      'Password is cleared after success with callback',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(tester, fixture);

        await fillCredentials(tester);

        expect(
          readPassword(tester),
          testPassword,
        );

        await submitLogin(tester);
        await tester.pumpAndSettle();

        expect(
          readPassword(tester),
          isEmpty,
        );

        expect(fixture.callbackCalls, 1);
      },
    );

    testWidgets(
      'Success snackbar is omitted when callback exists',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        expect(fixture.callbackCalls, 1);

        expect(
          find.text('Log Masuk berjaya.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Login action remains disabled after success',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        final button = tester.widget<AppButton>(
          find.byKey(submitKey),
        );

        expect(button.onPressed, isNull);
        expect(button.isLoading, isFalse);
        expect(fixture.callbackCalls, 1);
      },
    );
  });

  group('Login callback validation and failure', () {
    testWidgets(
      'Empty input does not invoke authentication or callback',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(tester, fixture);

        await submitLogin(tester);
        await tester.pumpAndSettle();

        expect(fixture.authCalls, 0);
        expect(fixture.callbackCalls, 0);
      },
    );

    testWidgets(
      'Invalid email does not invoke callback',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(tester, fixture);

        await fillCredentials(
          tester,
          email: 'invalid-email',
        );

        await submitLogin(tester);
        await tester.pumpAndSettle();

        expect(fixture.authCalls, 0);
        expect(fixture.callbackCalls, 0);
      },
    );

    testWidgets(
      'Failed authentication does not invoke callback',
      (tester) async {
        final fixture = LoginFixture();

        fixture.customAuthenticator = ({
          required String email,
          required String password,
        }) async {
          return const AuthResult.failed(
            error: AuthError.invalidCredentials,
          );
        };

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        expect(fixture.authCalls, 1);
        expect(fixture.callbackCalls, 0);

        expect(
          find.byKey(authErrorKey),
          findsOneWidget,
        );

        expect(
          find.byType(LoginPage),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Retry invokes callback only after successful authentication',
      (tester) async {
        final fixture = LoginFixture();

        fixture.customAuthenticator = ({
          required String email,
          required String password,
        }) async {
          if (fixture.authCalls == 1) {
            return const AuthResult.failed(
              error: AuthError.networkError,
            );
          }

          return const AuthResult.authenticated();
        };

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        expect(fixture.callbackCalls, 0);

        await submitLogin(tester);
        await tester.pumpAndSettle();

        expect(fixture.authCalls, 2);
        expect(fixture.callbackCalls, 1);

        expect(
          find.byKey(authErrorKey),
          findsNothing,
        );
      },
    );
  });

  group('Login callback loading protection', () {
    testWidgets(
      'Callback is not invoked during authentication loading',
      (tester) async {
        final fixture = LoginFixture();

        final pending = Completer<AuthResult>();

        fixture.customAuthenticator = ({
          required String email,
          required String password,
        }) {
          return pending.future;
        };

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(fixture.authCalls, 1);
        expect(fixture.callbackCalls, 0);

        final button = tester.widget<AppButton>(
          find.byKey(submitKey),
        );

        expect(button.isLoading, isTrue);
        expect(button.onPressed, isNull);

        pending.complete(
          const AuthResult.authenticated(),
        );

        await tester.pumpAndSettle();

        expect(fixture.callbackCalls, 1);
      },
    );

    testWidgets(
      'Repeated login actions invoke authentication only once',
      (tester) async {
        final fixture = LoginFixture();

        final pending = Completer<AuthResult>();

        fixture.customAuthenticator = ({
          required String email,
          required String password,
        }) {
          return pending.future;
        };

        await openLogin(tester, fixture);

        await fillCredentials(tester);

        final callback =
            tester.widget<AppButton>(
          find.byKey(submitKey),
        ).onPressed!;

        callback();
        callback();
        callback();

        await tester.pump();

        expect(fixture.authCalls, 1);
        expect(fixture.callbackCalls, 0);

        pending.complete(
          const AuthResult.authenticated(),
        );

        await tester.pumpAndSettle();

        expect(fixture.authCalls, 1);
        expect(fixture.callbackCalls, 1);
      },
    );

    testWidgets(
      'Failed asynchronous response does not invoke callback',
      (tester) async {
        final fixture = LoginFixture();

        final pending = Completer<AuthResult>();

        fixture.customAuthenticator = ({
          required String email,
          required String password,
        }) {
          return pending.future;
        };

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(fixture.callbackCalls, 0);

        pending.complete(
          const AuthResult.failed(
            error: AuthError.networkError,
          ),
        );

        await tester.pumpAndSettle();

        expect(fixture.callbackCalls, 0);

        expect(
          find.byKey(authErrorKey),
          findsOneWidget,
        );

        final button = tester.widget<AppButton>(
          find.byKey(submitKey),
        );

        expect(button.isLoading, isFalse);
        expect(button.onPressed, isNotNull);
      },
    );
  });

  group('Login callback compatibility and lifecycle', () {
    testWidgets(
      'Original success snackbar remains without callback',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(
          tester,
          fixture,
          withCallback: false,
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pump(
          const Duration(milliseconds: 300),
        );

        expect(
          find.text('Log Masuk berjaya.'),
          findsOneWidget,
        );

        expect(fixture.callbackCalls, 0);
        expect(readPassword(tester), isEmpty);
      },
    );

    testWidgets(
      'Dark mode supports authentication callback',
      (tester) async {
        final fixture = LoginFixture();

        await openLogin(
          tester,
          fixture,
          isDark: true,
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        expect(fixture.callbackCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Disposal prevents late successful callback',
      (tester) async {
        final fixture = LoginFixture();

        final pending = Completer<AuthResult>();

        fixture.customAuthenticator = ({
          required String email,
          required String password,
        }) {
          return pending.future;
        };

        await openLogin(tester, fixture);

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(fixture.authCalls, 1);

        await tester.pumpWidget(
          const SizedBox.shrink(),
        );

        await tester.pump();

        pending.complete(
          const AuthResult.authenticated(),
        );

        await tester.pump();

        expect(fixture.callbackCalls, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Callback can replace login page safely',
      (tester) async {
        final fixture = LoginFixture();

        bool authenticated = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: StatefulBuilder(
              builder: (context, setState) {
                if (authenticated) {
                  return const Scaffold(
                    body: Center(
                      child: Text(
                        'Authentication completed',
                      ),
                    ),
                  );
                }

                return LoginPage(
                  authenticator:
                      fixture.authenticate,
                  onAuthenticated: () {
                    fixture.onAuthenticated();

                    setState(() {
                      authenticated = true;
                    });
                  },
                );
              },
            ),
          ),
        );

        await tester.pumpAndSettle();

        await fillCredentials(tester);
        await submitLogin(tester);

        await tester.pumpAndSettle();

        expect(fixture.callbackCalls, 1);

        expect(
          find.byType(LoginPage),
          findsNothing,
        );

        expect(
          find.text(
            'Authentication completed',
          ),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
