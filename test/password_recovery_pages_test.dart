import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/password_recovery_result.dart';
import 'package:upp_one/pages/forgot_password_page.dart';
import 'package:upp_one/pages/reset_password_page.dart';

const testEmail = 'ujian@example.com';

const validPassword = 'UjianUPP123!';

const emailKey = Key('recovery_email');

const recoverySubmitKey = Key(
  'recovery_submit',
);

const passwordKey = Key(
  'reset_password_input',
);

const confirmationKey = Key(
  'reset_password_confirmation',
);

const resetSubmitKey = Key(
  'reset_password_submit',
);

Future<void> openPage(
  WidgetTester tester,
  Widget page, {
  bool isDark = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: isDark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: page,
    ),
  );

  await tester.pumpAndSettle();
}

Future<void> tapKey(
  WidgetTester tester,
  Key key,
) async {
  final finder = find.byKey(key);

  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> enterPasswords(
  WidgetTester tester, {
  required String password,
  required String confirmation,
}) async {
  final passwordFinder =
      find.byKey(passwordKey);

  final confirmationFinder =
      find.byKey(confirmationKey);

  await tester.ensureVisible(
    passwordFinder,
  );

  await tester.enterText(
    passwordFinder,
    password,
  );

  await tester.pump();

  await tester.ensureVisible(
    confirmationFinder,
  );

  await tester.enterText(
    confirmationFinder,
    confirmation,
  );

  await tester.pump();
}

void main() {
  group('Forgot Password Page', () {
    testWidgets(
      'Invalid email prevents submission',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          ForgotPasswordPage(
            onReturnToLogin: () {},
            requestAction: ({
              required String email,
            }) async {
              calls++;

              return const PasswordRecoveryResult
                  .submitted();
            },
          ),
        );

        await tester.enterText(
          find.byKey(emailKey),
          'invalid-email',
        );

        await tapKey(
          tester,
          recoverySubmitKey,
        );

        await tester.pumpAndSettle();

        expect(calls, 0);

        expect(
          find.text(
            'Sila masukkan alamat e-mel yang sah.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Valid request displays generic success',
      (tester) async {
        String? receivedEmail;

        await openPage(
          tester,
          ForgotPasswordPage(
            onReturnToLogin: () {},
            requestAction: ({
              required String email,
            }) async {
              receivedEmail = email;

              return const PasswordRecoveryResult
                  .submitted();
            },
          ),
        );

        await tester.enterText(
          find.byKey(emailKey),
          '  $testEmail  ',
        );

        await tapKey(
          tester,
          recoverySubmitKey,
        );

        await tester.pumpAndSettle();

        expect(receivedEmail, testEmail);

        expect(
          find.byKey(
            const Key('recovery_success'),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(recoverySubmitKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Failed request displays safe error and allows retry',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          ForgotPasswordPage(
            onReturnToLogin: () {},
            requestAction: ({
              required String email,
            }) async {
              calls++;

              if (calls == 1) {
                return const PasswordRecoveryResult
                    .failed(
                  error: PasswordRecoveryError
                      .networkError,
                );
              }

              return const PasswordRecoveryResult
                  .submitted();
            },
          ),
        );

        await tester.enterText(
          find.byKey(emailKey),
          testEmail,
        );

        await tapKey(
          tester,
          recoverySubmitKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const Key('recovery_error'),
          ),
          findsOneWidget,
        );

        await tapKey(
          tester,
          recoverySubmitKey,
        );

        await tester.pumpAndSettle();

        expect(calls, 2);

        expect(
          find.byKey(
            const Key('recovery_success'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Pending recovery disables submit and return',
      (tester) async {
        final pending =
            Completer<PasswordRecoveryResult>();

        int calls = 0;

        await openPage(
          tester,
          ForgotPasswordPage(
            onReturnToLogin: () {},
            requestAction: ({
              required String email,
            }) {
              calls++;

              return pending.future;
            },
          ),
        );

        await tester.enterText(
          find.byKey(emailKey),
          testEmail,
        );

        await tapKey(
          tester,
          recoverySubmitKey,
        );

        expect(calls, 1);

        final submit =
            tester.widget<ElevatedButton>(
          find.byKey(recoverySubmitKey),
        );

        final back = tester.widget<TextButton>(
          find.byKey(
            const Key('recovery_return'),
          ),
        );

        expect(submit.onPressed, isNull);
        expect(back.onPressed, isNull);

        pending.complete(
          const PasswordRecoveryResult.submitted(),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const Key('recovery_success'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Return to login works in dark mode',
      (tester) async {
        int returnCalls = 0;

        await openPage(
          tester,
          ForgotPasswordPage(
            onReturnToLogin: () {
              returnCalls++;
            },
          ),
          isDark: true,
        );

        final context = tester.element(
          find.byKey(
            const Key('forgot_password_page'),
          ),
        );

        expect(
          Theme.of(context).brightness,
          Brightness.dark,
        );

        await tapKey(
          tester,
          const Key('recovery_return'),
        );

        expect(returnCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Reset Password Page', () {
    testWidgets('Displays verified account identity before reset', (tester) async {
      await openPage(
        tester,
        ResetPasswordPage(
          verifiedEmail: 'pic@example.com',
          onReturnToLogin: () {},
          onUpdatePassword: ({required String password}) async => true,
        ),
      );
      expect(find.byKey(const Key('reset_verified_email')), findsOneWidget);
      expect(find.text('Akaun disahkan: pic@example.com'), findsOneWidget);
    });

    testWidgets(
      'Weak password prevents update',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          ResetPasswordPage(
            onReturnToLogin: () {},
            onUpdatePassword: ({
              required String password,
            }) async {
              calls++;

              return true;
            },
          ),
        );

        await enterPasswords(
          tester,
          password: 'abc',
          confirmation: 'abc',
        );

        await tapKey(
          tester,
          resetSubmitKey,
        );

        await tester.pumpAndSettle();

        expect(calls, 0);

        expect(
          find.text(
            'Kata laluan mestilah '
            'sekurang-kurangnya 12 aksara.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Mismatched confirmation prevents update',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          ResetPasswordPage(
            onReturnToLogin: () {},
            onUpdatePassword: ({
              required String password,
            }) async {
              calls++;

              return true;
            },
          ),
        );

        await enterPasswords(
          tester,
          password: validPassword,
          confirmation: 'Different123!',
        );

        await tapKey(
          tester,
          resetSubmitKey,
        );

        await tester.pumpAndSettle();

        expect(calls, 0);

        expect(
          find.text(
            'Kata laluan tidak sepadan.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Valid password displays requirements and completes',
      (tester) async {
        String? receivedPassword;

        int calls = 0;

        await openPage(
          tester,
          ResetPasswordPage(
            onReturnToLogin: () {},
            onUpdatePassword: ({
              required String password,
            }) async {
              calls++;
              receivedPassword = password;

              return true;
            },
          ),
        );

        await enterPasswords(
          tester,
          password: validPassword,
          confirmation: validPassword,
        );

        expect(
          find.text('5/5 syarat dipenuhi'),
          findsOneWidget,
        );

        await tapKey(
          tester,
          resetSubmitKey,
        );

        await tester.pumpAndSettle();

        expect(calls, 1);

        expect(
          receivedPassword,
          validPassword,
        );

        expect(
          find.byKey(
            const Key(
              'reset_password_success',
            ),
          ),
          findsOneWidget,
        );

        expect(
          find.byKey(passwordKey),
          findsNothing,
        );

        expect(
          find.byKey(confirmationKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Failed update displays error and allows retry',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          ResetPasswordPage(
            onReturnToLogin: () {},
            onUpdatePassword: ({
              required String password,
            }) async {
              calls++;

              return calls > 1;
            },
          ),
        );

        await enterPasswords(
          tester,
          password: validPassword,
          confirmation: validPassword,
        );

        await tapKey(
          tester,
          resetSubmitKey,
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const Key('reset_password_error'),
          ),
          findsOneWidget,
        );

        await tapKey(
          tester,
          resetSubmitKey,
        );

        await tester.pumpAndSettle();

        expect(calls, 2);

        expect(
          find.byKey(
            const Key(
              'reset_password_success',
            ),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Password visibility works in dark mode',
      (tester) async {
        await openPage(
          tester,
          ResetPasswordPage(
            onReturnToLogin: () {},
            onUpdatePassword: ({
              required String password,
            }) async => false,
          ),
          isDark: true,
        );

        final editableFinder =
            find.descendant(
          of: find.byKey(passwordKey),
          matching: find.byType(EditableText),
        );

        expect(
          tester.widget<EditableText>(
            editableFinder,
          ).obscureText,
          isTrue,
        );

        await tapKey(
          tester,
          const Key(
            'reset_password_visibility',
          ),
        );

        expect(
          tester.widget<EditableText>(
            editableFinder,
          ).obscureText,
          isFalse,
        );

        await tapKey(
          tester,
          const Key(
            'reset_password_visibility',
          ),
        );

        expect(
          tester.widget<EditableText>(
            editableFinder,
          ).obscureText,
          isTrue,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
