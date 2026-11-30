import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/core/utils/app_validators.dart';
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
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'AppTextField displays label hint and icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppTextField(
            label: 'Nama Pengirim',
            hint: 'Masukkan nama',
            prefixIcon: Icons.person_outline,
          ),
        ),
      );

      expect(
        find.text('Nama Pengirim'),
        findsOneWidget,
      );

      expect(
        find.text('Masukkan nama'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.person_outline),
        findsOneWidget,
      );

      expect(
        find.byType(TextFormField),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppTextField accepts text and callback',
    (WidgetTester tester) async {
      String result = '';

      await tester.pumpWidget(
        buildTestApp(
          AppTextField(
            label: 'Nama',
            onChanged: (value) {
              result = value;
            },
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField),
        'Pegawai Ujian',
      );

      await tester.pump();

      expect(result, 'Pegawai Ujian');

      expect(
        find.text('Pegawai Ujian'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppTextField validates required input',
    (WidgetTester tester) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: const AppTextField(
              label: 'Tajuk Surat',
              isRequired: true,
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
    'AppTextField supports custom email validation',
    (WidgetTester tester) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: const AppTextField(
              label: 'Alamat E-mel',
              keyboardType:
                  TextInputType.emailAddress,
              validator: AppValidators.email,
            ),
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField),
        'ujian@',
      );

      expect(
        formKey.currentState!.validate(),
        isFalse,
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Alamat e-mel tidak sah.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byType(TextFormField),
        'ujian@example.com',
      );

      expect(
        formKey.currentState!.validate(),
        isTrue,
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Alamat e-mel tidak sah.'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppTextField supports password obscuring',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppTextField(
            label: 'Kata Laluan',
            obscureText: true,
          ),
        ),
      );

      final editable = tester.widget<EditableText>(
        find.byType(EditableText),
      );

      expect(editable.obscureText, isTrue);
      expect(editable.maxLines, 1);
    },
  );

  testWidgets(
    'AppTextField supports multiline input',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppTextField(
            label: 'Catatan',
            maxLines: 4,
          ),
        ),
      );

      final editable = tester.widget<EditableText>(
        find.byType(EditableText),
      );

      expect(editable.maxLines, 4);
      expect(editable.obscureText, isFalse);
    },
  );

  testWidgets(
    'AppTextField supports read only input',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppTextField(
            label: 'No. Rujukan',
            readOnly: true,
          ),
        ),
      );

      final editable = tester.widget<EditableText>(
        find.byType(EditableText),
      );

      expect(editable.readOnly, isTrue);
    },
  );

  testWidgets(
    'AppTextField supports disabled state',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppTextField(
            label: 'No. Rekod',
            enabled: false,
          ),
        ),
      );

      final field = tester.widget<TextField>(
        find.byType(TextField),
      );

      expect(field.enabled, isFalse);
    },
  );

  testWidgets(
    'AppTextField enforces maximum length',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppTextField(
            label: 'Kod',
            maxLength: 5,
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField),
        '123456789',
      );

      await tester.pump();

      final editable = tester.widget<EditableText>(
        find.byType(EditableText),
      );

      expect(editable.controller.text, '12345');
    },
  );

  testWidgets(
    'AppTextField adapts to both themes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            const AppTextField(
              label: 'Nama',
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final field = tester.widget<TextField>(
          find.byType(TextField),
        );

        final decoration = field.decoration!;

        expect(
          decoration.fillColor,
          AppColors.surface(isDark),
        );

        final enabledBorder =
            decoration.enabledBorder
                as OutlineInputBorder;

        final focusedBorder =
            decoration.focusedBorder
                as OutlineInputBorder;

        final errorBorder =
            decoration.errorBorder
                as OutlineInputBorder;

        expect(
          enabledBorder.borderSide.color,
          AppColors.border(isDark),
        );

        expect(
          focusedBorder.borderSide.color,
          AppColors.primary(isDark),
        );

        expect(
          errorBorder.borderSide.color,
          AppColors.statusError(isDark),
        );

        expect(tester.takeException(), isNull);
      }
    },
  );
}
