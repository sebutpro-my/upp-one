import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/widgets/app_checkbox.dart';
import 'package:upp_one/widgets/app_switch.dart';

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
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: child,
      ),
    ),
  );
}

void main() {
  group('UPP ONE AppCheckbox', () {
    testWidgets(
      'AppCheckbox displays label and subtitle',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            AppCheckbox(
              label: 'Pengesahan',
              subtitle: 'Sahkan maklumat surat',
              value: false,
              onChanged: (_) {},
            ),
          ),
        );

        expect(
          find.text('Pengesahan'),
          findsOneWidget,
        );

        expect(
          find.text('Sahkan maklumat surat'),
          findsOneWidget,
        );

        expect(
          find.byType(CheckboxListTile),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AppCheckbox supports checked initial value',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            AppCheckbox(
              label: 'Pengesahan',
              value: true,
              onChanged: (_) {},
            ),
          ),
        );

        final checkbox =
            tester.widget<CheckboxListTile>(
          find.byType(CheckboxListTile),
        );

        expect(checkbox.value, isTrue);
      },
    );

    testWidgets(
      'AppCheckbox toggles and executes callback',
      (WidgetTester tester) async {
        bool checked = false;
        int callbackCount = 0;

        await tester.pumpWidget(
          buildTestApp(
            StatefulBuilder(
              builder: (context, setState) {
                return AppCheckbox(
                  label: 'Pengesahan',
                  value: checked,
                  onChanged: (value) {
                    setState(() {
                      checked = value;
                      callbackCount++;
                    });
                  },
                );
              },
            ),
          ),
        );

        await tester.tap(
          find.byType(CheckboxListTile),
        );

        await tester.pumpAndSettle();

        expect(checked, isTrue);
        expect(callbackCount, 1);

        await tester.tap(
          find.byType(CheckboxListTile),
        );

        await tester.pumpAndSettle();

        expect(checked, isFalse);
        expect(callbackCount, 2);
      },
    );

    testWidgets(
      'AppCheckbox validates required confirmation',
      (WidgetTester tester) async {
        final formKey = GlobalKey<FormState>();
        bool checked = false;

        await tester.pumpWidget(
          buildTestApp(
            Form(
              key: formKey,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return AppCheckbox(
                    label: 'Pengesahan',
                    value: checked,
                    isRequired: true,
                    onChanged: (value) {
                      setState(() {
                        checked = value;
                      });
                    },
                  );
                },
              ),
            ),
          ),
        );

        expect(
          formKey.currentState!.validate(),
          isFalse,
        );

        await tester.pumpAndSettle();

        expect(
          find.text('Pengesahan diperlukan.'),
          findsOneWidget,
        );

        await tester.tap(
          find.byType(CheckboxListTile),
        );

        await tester.pumpAndSettle();

        expect(
          formKey.currentState!.validate(),
          isTrue,
        );

        await tester.pumpAndSettle();

        expect(
          find.text('Pengesahan diperlukan.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'AppCheckbox supports custom validation',
      (WidgetTester tester) async {
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          buildTestApp(
            Form(
              key: formKey,
              child: AppCheckbox(
                label: 'Kelulusan',
                value: false,
                onChanged: (_) {},
                validator: (value) {
                  return value == true
                      ? null
                      : 'Kelulusan diperlukan.';
                },
              ),
            ),
          ),
        );

        expect(
          formKey.currentState!.validate(),
          isFalse,
        );

        await tester.pumpAndSettle();

        expect(
          find.text('Kelulusan diperlukan.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AppCheckbox supports disabled state',
      (WidgetTester tester) async {
        int callbackCount = 0;

        await tester.pumpWidget(
          buildTestApp(
            AppCheckbox(
              label: 'Pengesahan',
              value: false,
              enabled: false,
              onChanged: (_) {
                callbackCount++;
              },
            ),
          ),
        );

        final checkbox =
            tester.widget<CheckboxListTile>(
          find.byType(CheckboxListTile),
        );

        expect(checkbox.onChanged, isNull);

        await tester.tap(
          find.byType(CheckboxListTile),
        );

        await tester.pumpAndSettle();

        expect(callbackCount, 0);
      },
    );

    testWidgets(
      'AppCheckbox adapts to both themes',
      (WidgetTester tester) async {
        for (final isDark in [false, true]) {
          await tester.pumpWidget(
            buildTestApp(
              AppCheckbox(
                label: 'Pengesahan',
                value: true,
                onChanged: (_) {},
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          final checkbox =
              tester.widget<CheckboxListTile>(
            find.byType(CheckboxListTile),
          );

          expect(
            checkbox.activeColor,
            AppColors.primary(isDark),
          );

          expect(
            checkbox.checkColor,
            AppColors.onPrimary(isDark),
          );

          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('UPP ONE AppSwitch', () {
    testWidgets(
      'AppSwitch displays label subtitle and icon',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            AppSwitch(
              label: 'Aktifkan Notifikasi',
              subtitle: 'Makluman tindakan susulan',
              icon: Icons.notifications_outlined,
              value: true,
              onChanged: (_) {},
            ),
          ),
        );

        expect(
          find.text('Aktifkan Notifikasi'),
          findsOneWidget,
        );

        expect(
          find.text('Makluman tindakan susulan'),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.notifications_outlined),
          findsOneWidget,
        );

        expect(
          find.byType(SwitchListTile),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AppSwitch supports initial value',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            AppSwitch(
              label: 'Notifikasi',
              value: true,
              onChanged: (_) {},
            ),
          ),
        );

        final switchTile =
            tester.widget<SwitchListTile>(
          find.byType(SwitchListTile),
        );

        expect(switchTile.value, isTrue);
      },
    );

    testWidgets(
      'AppSwitch toggles and executes callback',
      (WidgetTester tester) async {
        bool enabled = false;
        int callbackCount = 0;

        await tester.pumpWidget(
          buildTestApp(
            StatefulBuilder(
              builder: (context, setState) {
                return AppSwitch(
                  label: 'Notifikasi',
                  value: enabled,
                  onChanged: (value) {
                    setState(() {
                      enabled = value;
                      callbackCount++;
                    });
                  },
                );
              },
            ),
          ),
        );

        await tester.tap(
          find.byType(SwitchListTile),
        );

        await tester.pumpAndSettle();

        expect(enabled, isTrue);
        expect(callbackCount, 1);

        await tester.tap(
          find.byType(SwitchListTile),
        );

        await tester.pumpAndSettle();

        expect(enabled, isFalse);
        expect(callbackCount, 2);
      },
    );

    testWidgets(
      'AppSwitch supports disabled state',
      (WidgetTester tester) async {
        int callbackCount = 0;

        await tester.pumpWidget(
          buildTestApp(
            AppSwitch(
              label: 'Notifikasi',
              value: true,
              enabled: false,
              onChanged: (_) {
                callbackCount++;
              },
            ),
          ),
        );

        final switchTile =
            tester.widget<SwitchListTile>(
          find.byType(SwitchListTile),
        );

        expect(switchTile.onChanged, isNull);

        await tester.tap(
          find.byType(SwitchListTile),
        );

        await tester.pumpAndSettle();

        expect(callbackCount, 0);
      },
    );

    testWidgets(
      'AppSwitch adapts to both themes',
      (WidgetTester tester) async {
        for (final isDark in [false, true]) {
          await tester.pumpWidget(
            buildTestApp(
              AppSwitch(
                label: 'Notifikasi',
                value: true,
                onChanged: (_) {},
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          final switchTile =
              tester.widget<SwitchListTile>(
            find.byType(SwitchListTile),
          );

          expect(
            switchTile.activeThumbColor,
            AppColors.onPrimary(isDark),
          );

          expect(
            switchTile.activeTrackColor,
            AppColors.primary(isDark),
          );

          expect(switchTile.value, isTrue);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
