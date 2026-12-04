import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_logo.dart';
import 'package:upp_one/widgets/app_text_field.dart';
import 'package:upp_one/widgets/app_button.dart';
import 'package:upp_one/pages/login_page.dart';

Widget buildTestApp({
  bool isDark = false,
  VoidCallback? onToggleTheme,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: LoginPage(
      onToggleTheme: onToggleTheme,
    ),
  );
}

Future<void> openLogin(
  WidgetTester tester, {
  bool isDark = false,
  VoidCallback? onToggleTheme,
}) async {
  await tester.pumpWidget(
    buildTestApp(
      isDark: isDark,
      onToggleTheme: onToggleTheme,
    ),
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

Future<void> tapVisible(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'LoginPage displays official logo',
    (WidgetTester tester) async {
      await openLogin(tester);

      expect(
        find.byType(AppLogo),
        findsOneWidget,
      );

      expect(
        find.byKey(const Key('login_logo')),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginPage displays department identity',
    (WidgetTester tester) async {
      await openLogin(tester);

      expect(
        find.text(
          'Unit Pembangunan dan Penyelenggaraan',
        ),
        findsOneWidget,
      );

      expect(
        find.text(
          'Jabatan Agama Islam Negeri Johor',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginPage displays welcome heading',
    (WidgetTester tester) async {
      await openLogin(tester);

      expect(
        find.text('Selamat Datang'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Sila log masuk ke akaun '
          'kakitangan anda untuk meneruskan.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'LoginPage displays email and password fields',
    (WidgetTester tester) async {
      await openLogin(tester);

      expect(
        find.byType(AppTextField),
        findsNWidgets(2),
      );

      expect(emailField(), findsOneWidget);
      expect(passwordField(), findsOneWidget);

      expect(
        find.byType(Form),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginPage accepts email input',
    (WidgetTester tester) async {
      await openLogin(tester);

      await tester.ensureVisible(emailField());
      await tester.pumpAndSettle();

      await tester.enterText(
        emailField(),
        'ujian@example.com',
      );

      await tester.pumpAndSettle();

      final editable = tester.widget<EditableText>(
        find.descendant(
          of: emailField(),
          matching: find.byType(EditableText),
        ),
      );

      expect(
        editable.controller.text,
        'ujian@example.com',
      );

      expect(
        editable.keyboardType,
        TextInputType.emailAddress,
      );
    },
  );

  testWidgets(
    'LoginPage hides password by default',
    (WidgetTester tester) async {
      await openLogin(tester);

      final editable = tester.widget<EditableText>(
        find.descendant(
          of: passwordField(),
          matching: find.byType(EditableText),
        ),
      );

      expect(editable.obscureText, isTrue);

      expect(
        find.byIcon(Icons.visibility_outlined),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'LoginPage toggles password visibility',
    (WidgetTester tester) async {
      await openLogin(tester);

      final visibilityButton = find.byKey(
        const Key('login_password_visibility'),
      );

      bool isPasswordHidden() {
        return tester.widget<EditableText>(
          find.descendant(
            of: passwordField(),
            matching: find.byType(EditableText),
          ),
        ).obscureText;
      }

      expect(isPasswordHidden(), isTrue);

      await tapVisible(
        tester,
        visibilityButton,
      );

      expect(isPasswordHidden(), isFalse);

      await tapVisible(
        tester,
        visibilityButton,
      );

      expect(isPasswordHidden(), isTrue);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginPage displays login button',
    (WidgetTester tester) async {
      await openLogin(tester);

      expect(
        find.byKey(const Key('login_submit')),
        findsOneWidget,
      );

      expect(
        find.byType(AppButton),
        findsOneWidget,
      );

      expect(
        find.text('Log Masuk'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'LoginPage forgot password opens recovery page',
    (WidgetTester tester) async {
      await openLogin(tester);

      await tapVisible(
        tester,
        find.byKey(
          const Key('login_forgot_password'),
        ),
      );

      await tester.pumpAndSettle();

expect(
  find.byKey(
    const Key('forgot_password_page'),
  ),
  findsOneWidget,
);

expect(
  find.byKey(
    const Key('recovery_email'),
  ),
  findsOneWidget,
);

expect(
  find.byKey(
    const Key('recovery_submit'),
  ),
  findsOneWidget,
);

expect(
  find.byKey(
    const Key('recovery_return'),
  ),
  findsOneWidget,
);

      await tester.pump(
        const Duration(seconds: 4),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginPage theme toggle invokes callback',
    (WidgetTester tester) async {
      int callbackCount = 0;

      await openLogin(
        tester,
        onToggleTheme: () {
          callbackCount++;
        },
      );

      await tapVisible(
        tester,
        find.byKey(
          const Key('login_theme_toggle'),
        ),
      );

      expect(callbackCount, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginPage adapts to light and dark themes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await openLogin(
          tester,
          isDark: isDark,
        );

        final scaffold = tester.widget<Scaffold>(
          find.byType(Scaffold),
        );

        expect(
          scaffold.backgroundColor,
          AppColors.background(isDark),
        );

        expect(
          find.text('Selamat Datang'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'LoginPage supports mobile screen size',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize =
          const Size(320, 568);

      addTearDown(
        tester.view.resetPhysicalSize,
      );

      addTearDown(
        tester.view.resetDevicePixelRatio,
      );

      await openLogin(tester);

      expect(
        find.byType(SingleChildScrollView),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.text(
          'Sistem Pengurusan Dalaman UPP JAINJ',
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Akses kakitangan yang dibenarkan sahaja',
        ),
        findsOneWidget,
      );

      expect(
        find.text('UPP ONE | V1.0'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
