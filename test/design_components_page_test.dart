import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/design_components_page.dart';
import 'package:upp_one/pages/design_system_page.dart';
import 'package:upp_one/widgets/app_button.dart';
import 'package:upp_one/widgets/app_card.dart';
import 'package:upp_one/widgets/app_stat_card.dart';
import 'package:upp_one/widgets/component_preview.dart';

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

Future<void> openComponentsPage(
  WidgetTester tester,
) async {
  final category = find.text('Butang dan Kad');

  await tester.ensureVisible(category);
  await tester.pump();
  await tester.tap(category);
  await tester.pumpAndSettle();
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

void main() {
  testWidgets(
    'DesignComponentsPage displays page heading',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Butang dan Kad'),
        findsOneWidget,
      );

      expect(
        find.text('Butang dan Kad UPP ONE'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage reuses ComponentPreview',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      expect(
        find.byType(ComponentPreview),
        findsOneWidget,
      );

      expect(
        find.text('Komponen Antaramuka'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage displays six buttons',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      expect(
        find.byType(AppButton),
        findsNWidgets(6),
      );

      const labels = [
        'Simpan Rekod',
        'Kembali',
        'Padam Rekod',
        'Tambah Rekod',
        'Butang Tidak Aktif',
      ];

      for (final label in labels) {
        expect(
          find.text(label),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage displays button variants',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      final buttons = tester.widgetList<AppButton>(
        find.byType(AppButton),
      ).toList();

      final types = buttons
          .map((button) => button.type)
          .toSet();

      expect(
        types,
        containsAll([
          AppButtonType.primary,
          AppButtonType.secondary,
          AppButtonType.danger,
          AppButtonType.accent,
        ]),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage displays loading button',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      final buttons = tester.widgetList<AppButton>(
        find.byType(AppButton),
      );

      final loadingButtons = buttons.where(
        (button) => button.isLoading,
      );

      expect(loadingButtons.length, 1);

      expect(
        find.text('Sila tunggu...'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage displays disabled button',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      final buttons = tester.widgetList<AppButton>(
        find.byType(AppButton),
      );

      final disabledButton = buttons.firstWhere(
        (button) =>
            button.label == 'Butang Tidak Aktif',
      );

      expect(
        disabledButton.onPressed,
        isNull,
      );

      expect(
        disabledButton.isLoading,
        isFalse,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage displays reusable cards',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      expect(
        find.byType(AppCard),
        findsWidgets,
      );

      expect(
        find.text('Rekod Projek'),
        findsOneWidget,
      );

      expect(
        find.text('Kad Interaktif'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage displays five statistics',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      expect(
        find.byType(AppStatCard),
        findsNWidgets(5),
      );

      const statistics = {
        'Surat Masuk': '24',
        'Surat Keluar': '18',
        'Projek Aktif': '12',
        'Aduan': '7',
        'Kecemasan': '2',
      };

      for (final entry in statistics.entries) {
        expect(
          find.text(entry.key),
          findsOneWidget,
        );

        expect(
          find.text(entry.value),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage save button works',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      await tapVisible(
        tester,
        find.text('Simpan Rekod'),
      );

      expect(
        find.byType(SnackBar),
        findsOneWidget,
      );

      expect(
        find.text('Ujian simpan berjaya'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage interactive card works',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      await tapVisible(
        tester,
        find.text('Kad Interaktif'),
      );

      expect(
        find.byType(SnackBar),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage statistic action works',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      await tapVisible(
        tester,
        find.text('Surat Masuk'),
      );

      expect(
        find.byType(SnackBar),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage supports Light Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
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

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage supports Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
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

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage displays usage guidelines',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      expect(
        find.text(
          'Panduan Penggunaan Komponen',
        ),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.check_circle_outline),
        findsNWidgets(9),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage handles narrow layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(320, 568),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignComponentsPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.text(
          'Panduan Penggunaan Komponen',
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Panduan Penggunaan Komponen',
        ).hitTestable(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignSystemPage opens components page',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openComponentsPage(tester);

      expect(
        find.byType(DesignComponentsPage),
        findsOneWidget,
      );

      expect(
        find.byType(ComponentPreview),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignComponentsPage returns to Design System',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openComponentsPage(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignComponentsPage),
        findsNothing,
      );

      expect(
        find.byType(DesignSystemPage),
        findsOneWidget,
      );

      expect(
        find.text('Lihat komponen'),
        findsNWidgets(4),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Components navigation inherits Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      await openComponentsPage(tester);

      final context = tester.element(
        find.byType(DesignComponentsPage),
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
