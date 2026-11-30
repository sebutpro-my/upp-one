import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_card.dart';
import 'package:upp_one/widgets/app_form_section.dart';
import 'package:upp_one/widgets/app_text_field.dart';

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
    'AppFormSection displays section title',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppFormSection(
            title: 'Maklumat Surat',
            children: [
              Text('Kandungan Borang'),
            ],
          ),
        ),
      );

      expect(
        find.text('Maklumat Surat'),
        findsOneWidget,
      );

      expect(
        find.text('Kandungan Borang'),
        findsOneWidget,
      );

      expect(
        find.byType(AppCard),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppFormSection displays description and icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppFormSection(
            title: 'Maklumat Surat',
            description: 'Butiran asas surat diterima.',
            icon: Icons.description_outlined,
            children: [
              Text('Kandungan'),
            ],
          ),
        ),
      );

      expect(
        find.text('Butiran asas surat diterima.'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.description_outlined),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppFormSection displays multiple children',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppFormSection(
            title: 'Maklumat Pengirim',
            children: [
              AppTextField(
                label: 'Nama Pengirim',
              ),
              AppTextField(
                label: 'Alamat E-mel',
              ),
              AppTextField(
                label: 'No. Telefon',
              ),
            ],
          ),
        ),
      );

      expect(
        find.byType(AppTextField),
        findsNWidgets(3),
      );

      expect(
        find.text('Nama Pengirim'),
        findsOneWidget,
      );

      expect(
        find.text('Alamat E-mel'),
        findsOneWidget,
      );

      expect(
        find.text('No. Telefon'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppFormSection supports divider visibility',
    (WidgetTester tester) async {
      for (final showDivider in [true, false]) {
        await tester.pumpWidget(
          buildTestApp(
            AppFormSection(
              title: 'Maklumat Surat',
              showDivider: showDivider,
              children: const [
                Text('Kandungan'),
              ],
            ),
          ),
        );

        expect(
          find.byType(Divider),
          showDivider
              ? findsOneWidget
              : findsNothing,
        );
      }
    },
  );

  testWidgets(
    'AppFormSection supports custom child spacing',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppFormSection(
            title: 'Maklumat Surat',
            spacing: 30,
            children: [
              SizedBox(
                key: Key('first_child'),
                height: 40,
              ),
              SizedBox(
                key: Key('second_child'),
                height: 40,
              ),
            ],
          ),
        ),
      );

      final first = tester.getRect(
        find.byKey(const Key('first_child')),
      );

      final second = tester.getRect(
        find.byKey(const Key('second_child')),
      );

      expect(
        second.top - first.bottom,
        closeTo(30, 0.01),
      );
    },
  );

  testWidgets(
    'AppFormSection supports custom padding',
    (WidgetTester tester) async {
      const customPadding = EdgeInsets.all(32);

      await tester.pumpWidget(
        buildTestApp(
          const AppFormSection(
            title: 'Maklumat Surat',
            padding: customPadding,
            children: [
              Text('Kandungan'),
            ],
          ),
        ),
      );

      final card = tester.widget<AppCard>(
        find.byType(AppCard),
      );

      expect(card.padding, customPadding);
    },
  );

  testWidgets(
    'AppFormSection supports empty children',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppFormSection(
            title: 'Tiada Maklumat',
            children: [],
          ),
        ),
      );

      expect(
        find.text('Tiada Maklumat'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppFormSection supports nested form validation',
    (WidgetTester tester) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: const AppFormSection(
              title: 'Maklumat Surat',
              children: [
                AppTextField(
                  label: 'Tajuk Surat',
                  isRequired: true,
                ),
              ],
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
        find.text('Tajuk Surat wajib diisi.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextFormField),
        'Permohonan Baik Pulih',
      );

      expect(
        formKey.currentState!.validate(),
        isTrue,
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Tajuk Surat wajib diisi.'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppFormSection survives theme changes',
    (WidgetTester tester) async {
      for (final isDark in [false, true, false]) {
        await tester.pumpWidget(
          buildTestApp(
            const AppFormSection(
              title: 'Maklumat Surat',
              description: 'Butiran surat',
              icon: Icons.description_outlined,
              children: [
                AppTextField(
                  label: 'Tajuk Surat',
                ),
              ],
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final context = tester.element(
          find.byType(AppFormSection),
        );

        expect(
          Theme.of(context).brightness,
          isDark
              ? Brightness.dark
              : Brightness.light,
        );

        expect(
          find.text('Maklumat Surat'),
          findsOneWidget,
        );

        expect(
          find.text('Butiran surat'),
          findsOneWidget,
        );

        expect(
          find.byType(AppTextField),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );
}
