import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/authentication_success_page.dart';
import 'package:upp_one/widgets/app_button.dart';

const testEmail = 'ujian@example.com';

const logoKey = Key(
  'auth_success_logo',
);

const titleKey = Key(
  'auth_success_title',
);

const emailKey = Key(
  'auth_success_email',
);

const themeKey = Key(
  'auth_success_theme_toggle',
);

const endSessionKey = Key(
  'auth_success_end_session',
);

const errorKey = Key(
  'auth_success_session_error',
);

Future<void> openPage(
  WidgetTester tester, {
  String email = testEmail,
  bool isDark = false,
  bool isEndingSession = false,
  String? errorMessage,
  VoidCallback? onToggleTheme,
  VoidCallback? onEndSession,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: isDark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: AuthenticationSuccessPage(
        email: email,
        isEndingSession: isEndingSession,
        errorMessage: errorMessage,
        onToggleTheme: onToggleTheme,
        onEndSession: onEndSession,
      ),
    ),
  );

  await tester.pump();

  if (!isEndingSession) {
    await tester.pumpAndSettle();
  }
}

void main() {
  group('AuthenticationSuccessPage content', () {
    testWidgets(
      'Displays UPP ONE logo',
      (tester) async {
        await openPage(tester);

        expect(
          find.byKey(logoKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Displays authentication success title',
      (tester) async {
        await openPage(tester);

        expect(
          find.byKey(titleKey),
          findsOneWidget,
        );

        expect(
          find.text('Log Masuk Berjaya'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Displays identity confirmation message',
      (tester) async {
        await openPage(tester);

        expect(
          find.text(
            'Identiti pengguna telah disahkan.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Displays supplied user email',
      (tester) async {
        await openPage(tester);

        final emailText = tester.widget<Text>(
          find.byKey(emailKey),
        );

        expect(
          emailText.data,
          testEmail,
        );
      },
    );

    testWidgets(
      'Displays UPP ONE user label',
      (tester) async {
        await openPage(tester);

        expect(
          find.text('Pengguna UPP ONE'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Displays authentication information',
      (tester) async {
        await openPage(tester);

        expect(
          find.text('Autentikasi'),
          findsOneWidget,
        );

        expect(
          find.text('Disahkan'),
          findsOneWidget,
        );

        expect(
          find.text('Supabase Auth'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Displays development mode notice',
      (tester) async {
        await openPage(tester);

        expect(
          find.text('Mod Pembangunan'),
          findsOneWidget,
        );

        expect(
          find.text(
            'Dashboard UPP ONE akan '
            'disediakan dalam modul '
            'pembangunan seterusnya.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Displays access notice and footer',
      (tester) async {
        await openPage(tester);

        expect(
          find.text(
            'Akses kakitangan yang '
            'dibenarkan sahaja',
          ),
          findsOneWidget,
        );

        expect(
          find.text('UPP ONE | V1.0'),
          findsOneWidget,
        );

        expect(
          find.text(
            'Sistem Pengurusan Dalaman '
            'UPP JAINJ',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('AuthenticationSuccessPage interaction', () {
    testWidgets(
      'Theme control is hidden without callback',
      (tester) async {
        await openPage(tester);

        expect(
          find.byKey(themeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Theme control invokes supplied callback',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          onToggleTheme: () {
            calls++;
          },
        );

        final button = find.byKey(themeKey);

        expect(button, findsOneWidget);

        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(calls, 1);
      },
    );

    testWidgets(
      'End session button invokes callback',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          onEndSession: () {
            calls++;
          },
        );

        final button = find.byKey(
          endSessionKey,
        );

        await tester.ensureVisible(button);
        await tester.pumpAndSettle();

        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(calls, 1);
      },
    );

    testWidgets(
      'End session button is disabled without callback',
      (tester) async {
        await openPage(tester);

        final button = tester.widget<AppButton>(
          find.byKey(endSessionKey),
        );

        expect(button.onPressed, isNull);
        expect(button.isLoading, isFalse);
      },
    );
  });

  group('AuthenticationSuccessPage loading and errors', () {
    testWidgets(
      'Normal state does not display session error',
      (tester) async {
        await openPage(tester);

        expect(
          find.byKey(errorKey),
          findsNothing,
        );

        final button = tester.widget<AppButton>(
          find.byKey(endSessionKey),
        );

        expect(button.isLoading, isFalse);
      },
    );

    testWidgets(
      'Loading state disables end session action',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          isEndingSession: true,
          onEndSession: () {
            calls++;
          },
        );

        final button = tester.widget<AppButton>(
          find.byKey(endSessionKey),
        );

        expect(button.isLoading, isTrue);
        expect(button.onPressed, isNull);
        expect(calls, 0);

        await tester.pumpWidget(
          const SizedBox.shrink(),
        );

        await tester.pump();
      },
    );

    testWidgets(
      'Session error message is displayed',
      (tester) async {
        const message =
            'Sesi ujian tidak dapat ditamatkan. '
            'Sila cuba semula.';

        await openPage(
          tester,
          errorMessage: message,
        );

        expect(
          find.byKey(errorKey),
          findsOneWidget,
        );

        expect(
          find.text(message),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Empty error message is not displayed',
      (tester) async {
        await openPage(
          tester,
          errorMessage: '',
        );

        expect(
          find.byKey(errorKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Retry action remains available after error',
      (tester) async {
        int calls = 0;

        await openPage(
          tester,
          errorMessage:
              'Sambungan ke pelayan gagal.',
          onEndSession: () {
            calls++;
          },
        );

        final button = find.byKey(
          endSessionKey,
        );

        final widget = tester.widget<AppButton>(
          button,
        );

        expect(widget.onPressed, isNotNull);
        expect(widget.isLoading, isFalse);

        await tester.ensureVisible(button);
        await tester.pumpAndSettle();

        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(calls, 1);
      },
    );
  });

  group('AuthenticationSuccessPage theme and layout', () {
    testWidgets(
      'Light mode uses correct background',
      (tester) async {
        await openPage(
          tester,
          onToggleTheme: () {},
        );

        final scaffold = tester.widget<Scaffold>(
          find.byType(Scaffold),
        );

        expect(
          scaffold.backgroundColor,
          AppColors.background(false),
        );

        expect(
          find.byTooltip(
            'Tukar kepada Dark Mode',
          ),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Dark mode uses correct background',
      (tester) async {
        await openPage(
          tester,
          isDark: true,
          onToggleTheme: () {},
        );

        final scaffold = tester.widget<Scaffold>(
          find.byType(Scaffold),
        );

        expect(
          scaffold.backgroundColor,
          AppColors.background(true),
        );

        expect(
          find.byTooltip(
            'Tukar kepada Light Mode',
          ),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Small screen supports long email and scrolling',
      (tester) async {
        await tester.binding.setSurfaceSize(
          const Size(320, 568),
        );

        addTearDown(() async {
          await tester.binding.setSurfaceSize(
            null,
          );
        });

        const longEmail =
            'pengguna.ujian.alamat.emel.'
            'yang.sangat.panjang@example.com';

        await openPage(
          tester,
          email: longEmail,
          onEndSession: () {},
        );

        expect(
          find.byType(SingleChildScrollView),
          findsOneWidget,
        );

        expect(
          find.text(longEmail),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(endSessionKey),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(endSessionKey).hitTestable(),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
