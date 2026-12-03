import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/auth_result.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/login_page.dart';

const requiredEmailMessage =
    'Alamat E-mel wajib diisi.';

const requiredPasswordMessage =
    'Kata Laluan wajib diisi.';

const invalidLoginMessage =
    'Sila semak maklumat log masuk anda.';

const validLoginMessage =
    'Pengesahan input berjaya. '
    'Fungsi autentikasi akan diaktifkan '
    'dalam Modul 1.4.';

Widget buildTestApp({
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: LoginPage(
      authenticator: ({
        required String email,
        required String password,
      }) async {
        expect(email, 'ujian@example.com');
        expect(password, 'Ujian123');

        return const AuthResult.authenticated();
      },
    ),
  );
}

Future<void> openLogin(
  WidgetTester tester, {
  bool isDark = false,
}) async {
  await tester.pumpWidget(
    buildTestApp(isDark: isDark),
  );

  await tester.pumpAndSettle();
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

Future<void> submitLogin(
  WidgetTester tester,
) async {
  final button = find.byKey(
    const Key('login_submit'),
  );

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();

  await tester.tap(button);

  await tester.pumpAndSettle();
}

Future<void> dismissMessage(
  WidgetTester tester,
) async {
  await tester.pump(
    const Duration(seconds: 4),
  );

  await tester.pumpAndSettle();
}

String? fieldError(
  WidgetTester tester,
  Finder field,
) {
  return tester
      .state<FormFieldState<String>>(field)
      .errorText;
}

void main() {
  testWidgets(
    'Login validation rejects empty fields',
    (WidgetTester tester) async {
      await openLogin(tester);

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        requiredEmailMessage,
      );

      expect(
        fieldError(tester, passwordField()),
        requiredPasswordMessage,
      );

      expect(
        find.text(invalidLoginMessage),
        findsOneWidget,
      );

      expect(
        find.text(validLoginMessage),
        findsNothing,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login validation requires email',
    (WidgetTester tester) async {
      await openLogin(tester);

      await fillField(
        tester,
        passwordField(),
        'Ujian123',
      );

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        requiredEmailMessage,
      );

      expect(
        fieldError(tester, passwordField()),
        isNull,
      );

      expect(
        find.text(invalidLoginMessage),
        findsOneWidget,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login validation rejects invalid email',
    (WidgetTester tester) async {
      await openLogin(tester);

      await fillField(
        tester,
        emailField(),
        'abc123',
      );

      await fillField(
        tester,
        passwordField(),
        'Ujian123',
      );

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        isNotNull,
      );

      expect(
        fieldError(tester, emailField()),
        isNot(requiredEmailMessage),
      );

      expect(
        fieldError(tester, passwordField()),
        isNull,
      );

      expect(
        find.text(invalidLoginMessage),
        findsOneWidget,
      );

      expect(
        find.text(validLoginMessage),
        findsNothing,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login validation requires password',
    (WidgetTester tester) async {
      await openLogin(tester);

      await fillField(
        tester,
        emailField(),
        'ujian@example.com',
      );

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        isNull,
      );

      expect(
        fieldError(tester, passwordField()),
        requiredPasswordMessage,
      );

      expect(
        find.text(invalidLoginMessage),
        findsOneWidget,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login validation rejects whitespace input',
    (WidgetTester tester) async {
      await openLogin(tester);

      await fillField(
        tester,
        emailField(),
        '   ',
      );

      await fillField(
        tester,
        passwordField(),
        '   ',
      );

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        requiredEmailMessage,
      );

      expect(
        fieldError(tester, passwordField()),
        requiredPasswordMessage,
      );

      expect(
        find.text(invalidLoginMessage),
        findsOneWidget,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login validation accepts valid input',
    (WidgetTester tester) async {
      await openLogin(tester);

      await fillField(
        tester,
        emailField(),
        'ujian@example.com',
      );

      await fillField(
        tester,
        passwordField(),
        'Ujian123',
      );

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        isNull,
      );

      expect(
        fieldError(tester, passwordField()),
        isNull,
      );

      expect(
        find.text(validLoginMessage),
        findsOneWidget,
      );

      expect(
        find.text(invalidLoginMessage),
        findsNothing,
      );

      expect(
        find.byType(LoginPage),
        findsOneWidget,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login validation clears errors after correction',
    (WidgetTester tester) async {
      await openLogin(tester);

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        isNotNull,
      );

      expect(
        fieldError(tester, passwordField()),
        isNotNull,
      );

      await dismissMessage(tester);

      await fillField(
        tester,
        emailField(),
        'ujian@example.com',
      );

      await fillField(
        tester,
        passwordField(),
        'Ujian123',
      );

      expect(
        fieldError(tester, emailField()),
        isNull,
      );

      expect(
        fieldError(tester, passwordField()),
        isNull,
      );

      await submitLogin(tester);

      expect(
        find.text(validLoginMessage),
        findsOneWidget,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Login validation works in dark mode',
    (WidgetTester tester) async {
      await openLogin(
        tester,
        isDark: true,
      );

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        requiredEmailMessage,
      );

      expect(
        fieldError(tester, passwordField()),
        requiredPasswordMessage,
      );

      await dismissMessage(tester);

      await fillField(
        tester,
        emailField(),
        'ujian@example.com',
      );

      await fillField(
        tester,
        passwordField(),
        'Ujian123',
      );

      await submitLogin(tester);

      expect(
        fieldError(tester, emailField()),
        isNull,
      );

      expect(
        fieldError(tester, passwordField()),
        isNull,
      );

      expect(
        find.text(validLoginMessage),
        findsOneWidget,
      );

      expect(
        find.byType(LoginPage),
        findsOneWidget,
      );

      await dismissMessage(tester);

      expect(tester.takeException(), isNull);
    },
  );
}
