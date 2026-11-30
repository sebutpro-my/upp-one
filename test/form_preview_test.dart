import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_button.dart';
import 'package:upp_one/widgets/app_checkbox.dart';
import 'package:upp_one/widgets/app_date_field.dart';
import 'package:upp_one/widgets/app_dropdown.dart';
import 'package:upp_one/widgets/app_form_section.dart';
import 'package:upp_one/widgets/app_switch.dart';
import 'package:upp_one/widgets/app_text_field.dart';
import 'package:upp_one/widgets/form_preview.dart';

Widget buildTestApp({
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: const Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: FormPreview(),
        ),
      ),
    ),
  );
}

Finder fieldByLabel(String label) {
  return find.widgetWithText(
    AppTextField,
    label,
    skipOffstage: false,
  );
}

Finder inputByLabel(String label) {
  return find.descendant(
    of: find.byWidgetPredicate(
      (widget) =>
          widget is AppTextField &&
          widget.label == label,
      skipOffstage: false,
    ),
    matching: find.byType(
      TextFormField,
      skipOffstage: false,
    ),
  );
}

Future<void> enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final finder = inputByLabel(label);

  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();

  await tester.enterText(finder, value);
  await tester.pump();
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

Future<void> fillValidForm(
  WidgetTester tester,
) async {
  await enterField(
    tester,
    'No. Rujukan Surat',
    'UPP/2026/001',
  );

  await enterField(
    tester,
    'Tajuk Surat',
    'Permohonan Baik Pulih',
  );

  final dropdown = find.byType(
    DropdownButton<String>,
  );

  await tapVisible(tester, dropdown);

  await tester.tap(
    find.text('Johor Bahru').last,
  );

  await tester.pumpAndSettle();

  await tapVisible(
    tester,
    inputByLabel('Tarikh Terima'),
  );

  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();

  await enterField(
    tester,
    'Catatan',
    'Data simulasi pengujian.',
  );

  await enterField(
    tester,
    'Nama Pengirim',
    'Pegawai Ujian',
  );

  await enterField(
    tester,
    'Alamat E-mel',
    'ujian@example.com',
  );

  await enterField(
    tester,
    'No. Telefon',
    '0123456789',
  );

  await tapVisible(
    tester,
    find.byType(CheckboxListTile),
  );
}

String readField(
  WidgetTester tester,
  String label,
) {
  final editable = tester.widget<EditableText>(
    find.descendant(
      of: inputByLabel(label),
      matching: find.byType(
        EditableText,
        skipOffstage: false,
      ),
    ),
  );

  return editable.controller.text;
}

void main() {
  testWidgets(
    'FormPreview displays all form sections',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      expect(
        find.text(
          'Pengujian Komponen Borang',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      for (final title in [
        'Maklumat Surat',
        'Maklumat Pengirim',
        'Pengesahan dan Tetapan',
      ]) {
        expect(
          find.text(
            title,
            skipOffstage: false,
          ),
          findsOneWidget,
        );
      }

      expect(
        find.byType(
          AppFormSection,
          skipOffstage: false,
        ),
        findsNWidgets(3),
      );
    },
  );

  testWidgets(
    'FormPreview integrates all form components',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      expect(
        find.byType(
          AppTextField,
          skipOffstage: false,
        ),
        findsNWidgets(7),
      );

      expect(
        find.byType(
          AppDropdown<String>,
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      expect(
        find.byType(
          AppDateField,
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      expect(
        find.byType(
          AppCheckbox,
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      expect(
        find.byType(
          AppSwitch,
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      expect(
        find.byType(
          AppButton,
          skipOffstage: false,
        ),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    'FormPreview contains all ten Johor districts',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      final dropdown =
          tester.widget<AppDropdown<String>>(
        find.byType(AppDropdown<String>),
      );

      expect(dropdown.items.length, 10);

      expect(
        dropdown.items.map((item) => item.value),
        unorderedEquals([
          'Johor Bahru',
          'Batu Pahat',
          'Muar',
          'Kluang',
          'Kota Tinggi',
          'Pontian',
          'Segamat',
          'Mersing',
          'Kulai',
          'Tangkak',
        ]),
      );
    },
  );

  testWidgets(
    'FormPreview rejects incomplete form',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      await tapVisible(
        tester,
        find.text('Simpan Borang'),
      );

      for (final message in [
        'No. Rujukan Surat wajib diisi.',
        'Tajuk Surat wajib diisi.',
        'Daerah wajib dipilih.',
        'Tarikh Terima wajib diisi.',
        'Nama Pengirim wajib diisi.',
        'Pengesahan diperlukan.',
      ]) {
        expect(
          find.text(
            message,
            skipOffstage: false,
          ),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets(
    'FormPreview accepts complete valid form',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      await fillValidForm(tester);

      await tapVisible(
        tester,
        find.text('Simpan Borang'),
      );

      expect(
        find.text(
          'Ujian pengesahan borang berjaya.',
        ),
        findsOneWidget,
      );

      expect(
        readField(
          tester,
          'No. Rujukan Surat',
        ),
        'UPP/2026/001',
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FormPreview rejects invalid email and phone',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      await fillValidForm(tester);

      await enterField(
        tester,
        'Alamat E-mel',
        'ujian@',
      );

      await enterField(
        tester,
        'No. Telefon',
        '123abc',
      );

      await tapVisible(
        tester,
        find.text('Simpan Borang'),
      );

      expect(
        find.text(
          'Alamat e-mel tidak sah.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      expect(
        find.text(
          'Nombor telefon tidak sah.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'FormPreview resets all input values',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      await fillValidForm(tester);

      await tapVisible(
        tester,
        find.byType(SwitchListTile),
      );

      await tapVisible(
        tester,
        find.text('Kosongkan Borang'),
      );

      for (final label in [
        'No. Rujukan Surat',
        'Tajuk Surat',
        'Tarikh Terima',
        'Catatan',
        'Nama Pengirim',
        'Alamat E-mel',
        'No. Telefon',
      ]) {
        expect(
          readField(tester, label),
          isEmpty,
        );
      }

      final dropdown =
          tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );

      final checkbox =
          tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile),
      );

      final switchTile =
          tester.widget<SwitchListTile>(
        find.byType(SwitchListTile),
      );

      expect(dropdown.value, isNull);
      expect(checkbox.value, isFalse);
      expect(switchTile.value, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FormPreview reset clears validation errors',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      await tapVisible(
        tester,
        find.text('Simpan Borang'),
      );

      expect(
        find.text(
          'Pengesahan diperlukan.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );

      await tapVisible(
        tester,
        find.text('Kosongkan Borang'),
      );

      for (final message in [
        'No. Rujukan Surat wajib diisi.',
        'Tajuk Surat wajib diisi.',
        'Daerah wajib dipilih.',
        'Tarikh Terima wajib diisi.',
        'Nama Pengirim wajib diisi.',
        'Pengesahan diperlukan.',
      ]) {
        expect(
          find.text(
            message,
            skipOffstage: false,
          ),
          findsNothing,
        );
      }
    },
  );

  testWidgets(
    'FormPreview retains data across theme changes',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildTestApp());

      await fillValidForm(tester);

      for (final isDark in [true, false, true]) {
        await tester.pumpWidget(
          buildTestApp(isDark: isDark),
        );

        await tester.pumpAndSettle();

        expect(
          readField(
            tester,
            'No. Rujukan Surat',
          ),
          'UPP/2026/001',
        );

        expect(
          readField(
            tester,
            'Nama Pengirim',
          ),
          'Pegawai Ujian',
        );

        expect(
          readField(
            tester,
            'Tarikh Terima',
          ),
          isNotEmpty,
        );

        final dropdown =
            tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>),
        );

        final checkbox =
            tester.widget<CheckboxListTile>(
          find.byType(CheckboxListTile),
        );

        expect(dropdown.value, 'Johor Bahru');
        expect(checkbox.value, isTrue);

        final context = tester.element(
          find.byType(FormPreview),
        );

        expect(
          Theme.of(context).brightness,
          isDark
              ? Brightness.dark
              : Brightness.light,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'FormPreview accepts valid form in dark mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(isDark: true),
      );

      await fillValidForm(tester);

      await tapVisible(
        tester,
        find.text('Simpan Borang'),
      );

      expect(
        find.text(
          'Ujian pengesahan borang berjaya.',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
