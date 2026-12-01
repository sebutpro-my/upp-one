import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/design_form_page.dart';
import 'package:upp_one/pages/design_system_page.dart';
import 'package:upp_one/widgets/app_text_field.dart';
import 'package:upp_one/widgets/app_dropdown.dart';
import 'package:upp_one/widgets/app_date_field.dart';
import 'package:upp_one/widgets/app_checkbox.dart';
import 'package:upp_one/widgets/app_switch.dart';
import 'package:upp_one/widgets/app_form_section.dart';
import 'package:upp_one/widgets/app_button.dart';
import 'package:upp_one/widgets/form_preview.dart';

Widget buildTestApp(
  Widget page, {
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: page,
  );
}

Future<void> tapVisible(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> openFormPage(
  WidgetTester tester,
) async {
  await tapVisible(
    tester,
    find.text('Komponen Borang'),
  );
}

void main() {
  testWidgets(
    'DesignFormPage displays page heading',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Komponen Borang'),
        findsOneWidget,
      );

      expect(
        find.text('Komponen Borang UPP ONE'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage reuses FormPreview',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      expect(
        find.byType(FormPreview),
        findsOneWidget,
      );

      expect(
        find.byType(AppFormSection),
        findsNWidgets(3),
      );

      const sections = [
        'Maklumat Surat',
        'Maklumat Pengirim',
        'Pengesahan dan Tetapan',
      ];

      for (final section in sections) {
        expect(
          find.text(section),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage displays text input fields',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      final fields =
          tester.widgetList<AppTextField>(
        find.byType(AppTextField),
      );

      final labels = fields
          .map((field) => field.label)
          .toSet();

      expect(
        labels,
        containsAll([
          'No. Rujukan Surat',
          'Tajuk Surat',
          'Nama Pengirim',
          'Alamat E-mel',
          'No. Telefon',
          'Catatan',
        ]),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage displays selection fields',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      expect(
        find.byType(AppDropdown<String>),
        findsOneWidget,
      );

      expect(
        find.byType(AppDateField),
        findsOneWidget,
      );

      final districtField =
          tester.widget<AppDropdown<String>>(
        find.byType(AppDropdown<String>),
      );

      expect(
        districtField.label,
        'Daerah',
      );

      expect(
        districtField.items.length,
        10,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage displays selection controls',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      expect(
        find.byType(AppCheckbox),
        findsOneWidget,
      );

      expect(
        find.byType(AppSwitch),
        findsOneWidget,
      );

      expect(
  find.descendant(
    of: find.byType(AppCheckbox),
    matching: find.textContaining(
      'Saya mengesahkan maklumat ini',
      findRichText: true,
    ),
  ),
  findsOneWidget,
);

      expect(
        find.text('Aktifkan Notifikasi'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage displays form actions',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      expect(
        find.byType(AppButton),
        findsNWidgets(2),
      );

      expect(
        find.text('Simpan Borang'),
        findsOneWidget,
      );

      expect(
        find.text('Kosongkan Borang'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Borang simulasi. Tiada data disimpan.',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage validates empty form',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      await tapVisible(
        tester,
        find.text('Simpan Borang'),
      );

      expect(
        find.text(
          'Sila lengkapkan maklumat yang diperlukan.',
        ),
        findsOneWidget,
      );

      expect(
        find.text(
          'Ujian pengesahan borang berjaya.',
        ),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage resets entered information',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      final referenceField =
          find.byWidgetPredicate(
        (widget) =>
            widget is AppTextField &&
            widget.label == 'No. Rujukan Surat',
      );

      final textField = find.descendant(
        of: referenceField,
        matching: find.byType(TextField),
      );

      await tester.ensureVisible(textField);
      await tester.pump();

      await tester.enterText(
        textField,
        'UPP/TEST/001',
      );

      await tester.pump();

      expect(
        find.text('UPP/TEST/001'),
        findsOneWidget,
      );

      FocusManager.instance.primaryFocus
          ?.unfocus();

      await tester.pumpAndSettle();

      await tapVisible(
        tester,
        find.text('Kosongkan Borang'),
      );

      expect(
        find.text('UPP/TEST/001'),
        findsNothing,
      );

      expect(
        find.text('Borang telah dikosongkan.'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage supports Light Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Tema Aktif'),
        findsOneWidget,
      );

      expect(
        find.text('Light Mode'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.light_mode_outlined),
        findsOneWidget,
      );

      expect(
        find.text('Dark Mode'),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage supports Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Dark Mode'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.dark_mode_outlined),
        findsOneWidget,
      );

      expect(
        find.text('Light Mode'),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage displays usage guidelines',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      expect(
        find.text('Panduan Penggunaan Borang'),
        findsOneWidget,
      );

      const guidelines = [
        'Gunakan AppTextField untuk '
            'input teks dan maklumat pengguna.',
        'Gunakan AppDropdown untuk '
            'pilihan daripada senarai '
            'yang telah ditetapkan.',
        'Gunakan AppDateField untuk '
            'pemilihan tarikh yang konsisten.',
        'Gunakan AppCheckbox bagi '
            'pengesahan dan pilihan pengguna.',
        'Gunakan AppSwitch bagi '
            'tetapan aktif atau tidak aktif.',
        'Gunakan AppFormSection untuk '
            'menghimpunkan medan berkaitan.',
        'Gunakan AppValidators untuk '
            'pengesahan input yang seragam.',
        'Tandakan medan wajib dan '
            'paparkan mesej ralat yang jelas.',
        'Sahkan semua maklumat sebelum '
            'rekod dibenarkan untuk disimpan.',
        'Pastikan borang mudah digunakan '
            'dalam Light Mode, Dark Mode '
            'dan paparan mudah alih.',
      ];

      for (final guideline in guidelines) {
        expect(
          find.text(guideline),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage handles narrow mobile layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(320, 568),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignFormPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.text('Panduan Penggunaan Borang'),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Panduan Penggunaan Borang',
        ).hitTestable(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignSystemPage opens form components page',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openFormPage(tester);

      expect(
        find.byType(DesignFormPage),
        findsOneWidget,
      );

      expect(
        find.byType(FormPreview),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignFormPage returns to Design System',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openFormPage(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignFormPage),
        findsNothing,
      );

      expect(
        find.byType(DesignSystemPage),
        findsOneWidget,
      );

      expect(
        find.text('Kategori Komponen'),
        findsOneWidget,
      );

      expect(
        find.text('Komponen Borang'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Form navigation inherits Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      await openFormPage(tester);

      final context = tester.element(
        find.byType(DesignFormPage),
      );

      expect(
        Theme.of(context).brightness,
        Brightness.dark,
      );

      expect(
        find.text('Dark Mode'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
