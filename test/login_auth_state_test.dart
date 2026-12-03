import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/auth_result.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/login_page.dart';
import 'package:upp_one/widgets/app_button.dart';

typedef TestAuthenticator = Future<AuthResult> Function({
  required String email,
  required String password,
});

const testEmail = 'ujian@example.com';
const testPassword = 'Ujian123!';

const invalidCredentialsMessage =
    'Alamat e-mel atau kata laluan '
    'tidak tepat. Sila cuba semula.';

const networkErrorMessage =
    'Sambungan ke pelayan gagal. '
    'Sila semak sambungan internet anda.';

const serviceUnavailableMessage =
    'Perkhidmatan Log Masuk '
    'belum bersedia. '
    'Sila cuba semula kemudian.';

class PendingAuthentication {
  final Completer<AuthResult> completer =
      Completer<AuthResult>();

  int calls = 0;

  Future<AuthResult> authenticate({
    required String email,
    required String password,
  }) {
    calls++;
    return completer.future;
  }

  void fail() {
    completer.complete(
      const AuthResult.failed(
        error: AuthError.invalidCredentials,
      ),
    );
  }

  void succeed() {
    completer.complete(
      const AuthResult.authenticated(),
    );
  }
}

Future<AuthResult> rejectLogin({
  required String email,
  required String password,
}) async {
  return const AuthResult.failed(
    error: AuthError.invalidCredentials,
  );
}

Future<AuthResult> acceptLogin({
  required String email,
  required String password,
}) async {
  return const AuthResult.authenticated();
}

Finder emailField() {
  return find.descendant(
    of: find.byKey(
      const Key('login_email'),
    ),
    matching: find.byType(TextFormField),
  );
}

Finder passwordField() {
  return find.descendant(
    of: find.byKey(
      const Key('login_password'),
    ),
    matching: find.byType(TextFormField),
  );
}

Finder authError() {
  return find.byKey(
    const Key('login_auth_error'),
  );
}

Finder authErrorMessage() {
  return find.byKey(
    const Key('login_auth_error_message'),
  );
}

Finder loginButton() {
  return find.byKey(
    const Key('login_submit'),
  );
}

Finder visibilityButton() {
  return find.byKey(
    const Key('login_password_visibility'),
  );
}

Finder forgotPasswordButton() {
  return find.byKey(
    const Key('login_forgot_password'),
  );
}

Future<void> openLogin(
  WidgetTester tester, {
  required TestAuthenticator authenticator,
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
        authenticator: authenticator,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> fillField(
  WidgetTester tester,
  Finder field,
  String value,
) async {
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();

  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Future<void> fillCredentials(
  WidgetTester tester,
) async {
  await fillField(
    tester,
    emailField(),
    testEmail,
  );

  await fillField(
    tester,
    passwordField(),
    testPassword,
  );
}

Future<void> submitLogin(
  WidgetTester tester, {
  bool settle = true,
}) async {
  await tester.ensureVisible(
    loginButton(),
  );

  await tester.pumpAndSettle();

  await tester.tap(
    loginButton(),
  );

  await tester.pump();

  if (settle) {
    await tester.pumpAndSettle();
  }
}

Future<void> openFailedLogin(
  WidgetTester tester, {
  bool isDark = false,
}) async {
  await openLogin(
    tester,
    authenticator: rejectLogin,
    isDark: isDark,
  );

  await fillCredentials(tester);
  await submitLogin(tester);
}

Future<void> startPendingLogin(
  WidgetTester tester,
  PendingAuthentication pending,
) async {
  await openLogin(
    tester,
    authenticator: pending.authenticate,
  );

  await fillCredentials(tester);

  await submitLogin(
    tester,
    settle: false,
  );
}

bool fieldEnabled(
  WidgetTester tester,
  Finder field,
) {
  return tester
      .widget<TextFormField>(field)
      .enabled;
}

void main() {
  group('Authentication error display', () {
    testWidgets(
      'No authentication error initially',
      (tester) async {
        await openLogin(
          tester,
          authenticator: rejectLogin,
        );

        expect(authError(), findsNothing);
        expect(
          authErrorMessage(),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Invalid credentials show inline error',
      (tester) async {
        await openFailedLogin(tester);

        expect(authError(), findsOneWidget);

        expect(
          find.text('Log Masuk Gagal'),
          findsOneWidget,
        );

        expect(
          find.text(invalidCredentialsMessage),
          findsOneWidget,
        );

        expect(
          find.byType(SnackBar),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Authentication error persists after ten seconds',
      (tester) async {
        await openFailedLogin(tester);

        await tester.pump(
          const Duration(seconds: 10),
        );

        await tester.pumpAndSettle();

        expect(authError(), findsOneWidget);

        expect(
          find.text(invalidCredentialsMessage),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Network failure shows safe error message',
      (tester) async {
        await openLogin(
          tester,
          authenticator: ({
            required String email,
            required String password,
          }) async {
            return const AuthResult.failed(
              error: AuthError.networkError,
            );
          },
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(authError(), findsOneWidget);

        expect(
          find.text(networkErrorMessage),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Unavailable service shows safe error message',
      (tester) async {
        await openLogin(
          tester,
          authenticator: ({
            required String email,
            required String password,
          }) async {
            return const AuthResult.failed(
              error: AuthError.serviceUnavailable,
            );
          },
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(authError(), findsOneWidget);

        expect(
          find.text(serviceUnavailableMessage),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Authentication error works in dark mode',
      (tester) async {
        await openFailedLogin(
          tester,
          isDark: true,
        );

        expect(authError(), findsOneWidget);

        expect(
          find.text(invalidCredentialsMessage),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Authentication error clearing', () {
    testWidgets(
      'Changing email clears authentication error',
      (tester) async {
        await openFailedLogin(tester);

        expect(authError(), findsOneWidget);

        await fillField(
          tester,
          emailField(),
          'ujian2@example.com',
        );

        expect(authError(), findsNothing);
      },
    );

    testWidgets(
      'Changing password clears authentication error',
      (tester) async {
        await openFailedLogin(tester);

        expect(authError(), findsOneWidget);

        await fillField(
          tester,
          passwordField(),
          'Ujian456!',
        );

        expect(authError(), findsNothing);
      },
    );

    testWidgets(
      'Retry replaces previous authentication error',
      (tester) async {
        final pending = PendingAuthentication();

        int calls = 0;

        await openLogin(
          tester,
          authenticator: ({
            required String email,
            required String password,
          }) async {
            calls++;

            if (calls == 1) {
              return const AuthResult.failed(
                error: AuthError.invalidCredentials,
              );
            }

            return pending.authenticate(
              email: email,
              password: password,
            );
          },
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(authError(), findsOneWidget);

        await submitLogin(
          tester,
          settle: false,
        );

        expect(authError(), findsNothing);

        pending.fail();

        await tester.pumpAndSettle();

        expect(authError(), findsOneWidget);
        expect(calls, 2);
      },
    );

    testWidgets(
      'Invalid input does not call authenticator',
      (tester) async {
        int calls = 0;

        await openLogin(
          tester,
          authenticator: ({
            required String email,
            required String password,
          }) async {
            calls++;
            return const AuthResult.authenticated();
          },
        );

        await submitLogin(tester);

        expect(calls, 0);
        expect(authError(), findsNothing);

        expect(
          find.text(
            'Sila semak maklumat log masuk anda.',
          ),
          findsOneWidget,
        );

        await tester.pump(
          const Duration(seconds: 4),
        );

        await tester.pumpAndSettle();
      },
    );
  });

  group('Loading and input locking', () {
    testWidgets(
      'Login button enters loading state',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        final button =
            tester.widget<AppButton>(
          loginButton(),
        );

        expect(button.isLoading, isTrue);
        expect(pending.calls, 1);

        pending.fail();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Email field is disabled during authentication',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        expect(
          fieldEnabled(tester, emailField()),
          isFalse,
        );

        pending.fail();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Password field is disabled during authentication',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        expect(
          fieldEnabled(tester, passwordField()),
          isFalse,
        );

        pending.fail();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Password visibility is disabled during authentication',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        final button =
            tester.widget<IconButton>(
          visibilityButton(),
        );

        expect(button.onPressed, isNull);

        pending.fail();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Forgot password is disabled during authentication',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        final button =
            tester.widget<TextButton>(
          forgotPasswordButton(),
        );

        expect(button.onPressed, isNull);

        pending.fail();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Repeated login taps do not duplicate requests',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        final button =
            tester.widget<AppButton>(
          loginButton(),
        );

        expect(button.onPressed, isNull);

        await tester.tap(
          loginButton(),
          warnIfMissed: false,
        );

        await tester.pump();

        expect(pending.calls, 1);

        pending.fail();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Input fields unlock after authentication failure',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        pending.fail();
        await tester.pumpAndSettle();

        expect(
          fieldEnabled(tester, emailField()),
          isTrue,
        );

        expect(
          fieldEnabled(tester, passwordField()),
          isTrue,
        );

        expect(
          tester
              .widget<IconButton>(
                visibilityButton(),
              )
              .onPressed,
          isNotNull,
        );

        expect(
          tester
              .widget<TextButton>(
                forgotPasswordButton(),
              )
              .onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'Login button recovers after authentication failure',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        pending.fail();
        await tester.pumpAndSettle();

        final button =
            tester.widget<AppButton>(
          loginButton(),
        );

        expect(button.isLoading, isFalse);
        expect(button.onPressed, isNotNull);
        expect(authError(), findsOneWidget);
      },
    );
  });

  group('Successful authentication', () {
    testWidgets(
      'Successful authentication shows success message',
      (tester) async {
        await openLogin(
          tester,
          authenticator: acceptLogin,
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(
          find.text('Log Masuk berjaya.'),
          findsOneWidget,
        );

        expect(authError(), findsNothing);

        await tester.pump(
          const Duration(seconds: 4),
        );

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Password is cleared after successful authentication',
      (tester) async {
        await openLogin(
          tester,
          authenticator: acceptLogin,
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        final editable =
            tester.widget<EditableText>(
          find.descendant(
            of: passwordField(),
            matching: find.byType(EditableText),
          ),
        );

        expect(editable.controller.text, isEmpty);

        expect(
          tester
              .state<FormFieldState<String>>(
                passwordField(),
              )
              .errorText,
          isNull,
        );

        await tester.pump(
          const Duration(seconds: 4),
        );

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Input remains locked after successful authentication',
      (tester) async {
        await openLogin(
          tester,
          authenticator: acceptLogin,
        );

        await fillCredentials(tester);
        await submitLogin(tester);

        expect(
          fieldEnabled(tester, emailField()),
          isFalse,
        );

        expect(
          fieldEnabled(tester, passwordField()),
          isFalse,
        );

        expect(
          tester
              .widget<IconButton>(
                visibilityButton(),
              )
              .onPressed,
          isNull,
        );

        expect(
          tester
              .widget<TextButton>(
                forgotPasswordButton(),
              )
              .onPressed,
          isNull,
        );

        await tester.pump(
          const Duration(seconds: 4),
        );

        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'Login button stays disabled after success',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        pending.succeed();
        await tester.pumpAndSettle();

        final button =
            tester.widget<AppButton>(
          loginButton(),
        );

        expect(button.isLoading, isFalse);
        expect(button.onPressed, isNull);
        expect(pending.calls, 1);

        await tester.pump(
          const Duration(seconds: 4),
        );

        await tester.pumpAndSettle();
      },
    );
  });

  group('Lifecycle and responsive layout', () {
    testWidgets(
      'Pending authentication can finish after page disposal',
      (tester) async {
        final pending = PendingAuthentication();

        await startPendingLogin(
          tester,
          pending,
        );

        await tester.pumpWidget(
          const SizedBox.shrink(),
        );

        await tester.pump();

        pending.succeed();

        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Authentication error fits small mobile screen',
      (tester) async {
        await tester.binding.setSurfaceSize(
          const Size(320, 568),
        );

        addTearDown(() async {
          await tester.binding.setSurfaceSize(null);
        });

        await openFailedLogin(tester);

        await tester.ensureVisible(
          authError(),
        );

        await tester.pumpAndSettle();

        expect(authError(), findsOneWidget);

        expect(
          authErrorMessage(),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
