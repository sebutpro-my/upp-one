import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_alert.dart';

Widget buildTestApp(
  Widget child, {
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'AppAlert displays title and message',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppAlert(
            title: 'Makluman Sistem',
            message: 'Sila kemas kini profil.',
          ),
        ),
      );

      expect(
        find.text('Makluman Sistem'),
        findsOneWidget,
      );

      expect(
        find.text('Sila kemas kini profil.'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.info_outline),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppAlert supports all four types',
    (WidgetTester tester) async {
      const icons = [
        Icons.info_outline,
        Icons.check_circle_outline,
        Icons.warning_amber_rounded,
        Icons.error_outline,
      ];

      for (
        int i = 0;
        i < AppAlertType.values.length;
        i++
      ) {
        await tester.pumpWidget(
          buildTestApp(
            AppAlert(
              title: 'Makluman Ujian',
              message: 'Data simulasi.',
              type: AppAlertType.values[i],
            ),
          ),
        );

        expect(
          find.byIcon(icons[i]),
          findsOneWidget,
        );

        expect(
          find.text('Makluman Ujian'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppAlert supports custom icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppAlert(
            title: 'Surat Baharu',
            message: 'Surat telah diterima.',
            icon: Icons.mail_outline,
          ),
        ),
      );

      expect(
        find.byIcon(Icons.mail_outline),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.info_outline),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppAlert supports hiding icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppAlert(
            title: 'Makluman',
            message: 'Data simulasi.',
            showIcon: false,
          ),
        ),
      );

      expect(
        find.byType(Icon),
        findsNothing,
      );

      expect(
        find.text('Makluman'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppAlert hides dismiss button by default',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppAlert(
            title: 'Makluman',
            message: 'Data simulasi.',
          ),
        ),
      );

      expect(
        find.byTooltip('Tutup makluman'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppAlert dismiss executes callback',
    (WidgetTester tester) async {
      bool visible = true;
      int callbackCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          StatefulBuilder(
            builder: (context, setState) {
              if (!visible) {
                return const SizedBox.shrink();
              }

              return AppAlert(
                title: 'Makluman Sistem',
                message: 'Data simulasi.',
                onDismiss: () {
                  setState(() {
                    visible = false;
                    callbackCount++;
                  });
                },
              );
            },
          ),
        ),
      );

      expect(
        find.byTooltip('Tutup makluman'),
        findsOneWidget,
      );

      await tester.tap(
        find.byTooltip('Tutup makluman'),
      );

      await tester.pumpAndSettle();

      expect(callbackCount, 1);
      expect(visible, isFalse);

      expect(
        find.byType(AppAlert),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppAlert action executes callback',
    (WidgetTester tester) async {
      int callbackCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppAlert(
            title: 'Peringatan Projek',
            message: 'Semak maklumat projek.',
            type: AppAlertType.warning,
            actionLabel: 'Lihat Projek',
            onAction: () {
              callbackCount++;
            },
          ),
        ),
      );

      expect(
        find.text('Lihat Projek'),
        findsOneWidget,
      );

      await tester.tap(
        find.text('Lihat Projek'),
      );

      await tester.pumpAndSettle();

      expect(callbackCount, 1);

      expect(
        find.byType(AppAlert),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppAlert hides action without callback',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppAlert(
            title: 'Makluman',
            message: 'Data simulasi.',
            actionLabel: 'Lihat Projek',
          ),
        ),
      );

      expect(
        find.byType(TextButton),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppAlert hides action with empty label',
    (WidgetTester tester) async {
      for (final label in <String?>[
        null,
        '',
        '   ',
      ]) {
        await tester.pumpWidget(
          buildTestApp(
            AppAlert(
              title: 'Makluman',
              message: 'Data simulasi.',
              actionLabel: label,
              onAction: () {},
            ),
          ),
        );

        expect(
          find.byType(TextButton),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppAlert uses correct theme colors',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        final colors = <AppAlertType, Color>{
          AppAlertType.info:
              AppColors.statusInfo(isDark),
          AppAlertType.success:
              AppColors.statusSuccess(isDark),
          AppAlertType.warning:
              AppColors.statusWarning(isDark),
          AppAlertType.error:
              AppColors.statusError(isDark),
        };

        for (final entry in colors.entries) {
          await tester.pumpWidget(
            buildTestApp(
              AppAlert(
                title: 'Makluman Ujian',
                message: 'Data simulasi.',
                type: entry.key,
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          final title = tester.widget<Text>(
            find.text('Makluman Ujian'),
          );

          final message = tester.widget<Text>(
            find.text('Data simulasi.'),
          );

          final icon = tester.widget<Icon>(
            find.byType(Icon),
          );

          expect(
            title.style?.color,
            entry.value,
          );

          expect(icon.color, entry.value);

          expect(
            message.style?.color,
            AppColors.primaryText(isDark),
          );

          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'AppAlert handles narrow layout',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Center(
            child: SizedBox(
              width: 280,
              child: AppAlert(
                title: 'Peringatan Tempoh Kontrak',
                message:
                    'Projek di bawah seliaan anda '
                    'akan mencapai tarikh tamat '
                    'kontrak dalam masa terdekat. '
                    'Sila semak maklumat projek.',
                type: AppAlertType.warning,
                actionLabel: 'Lihat Projek',
                onAction: () {},
                onDismiss: () {},
              ),
            ),
          ),
        ),
      );

      expect(
        find.text('Peringatan Tempoh Kontrak'),
        findsOneWidget,
      );

      expect(
        find.text('Lihat Projek'),
        findsOneWidget,
      );

      expect(
        find.byTooltip('Tutup makluman'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppAlert supports action and dismiss together',
    (WidgetTester tester) async {
      int actionCount = 0;
      int dismissCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppAlert(
            title: 'Ralat Penyimpanan',
            message: 'Sila cuba semula.',
            type: AppAlertType.error,
            actionLabel: 'Cuba Semula',
            onAction: () {
              actionCount++;
            },
            onDismiss: () {
              dismissCount++;
            },
          ),
        ),
      );

      await tester.tap(
        find.text('Cuba Semula'),
      );

      await tester.pumpAndSettle();

      expect(actionCount, 1);
      expect(dismissCount, 0);

      await tester.tap(
        find.byTooltip('Tutup makluman'),
      );

      await tester.pumpAndSettle();

      expect(actionCount, 1);
      expect(dismissCount, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
