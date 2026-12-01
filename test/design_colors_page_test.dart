import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/design_colors_page.dart';
import 'package:upp_one/pages/design_system_page.dart';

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

String colorToHex(Color color) {
  return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
}

void main() {
  testWidgets(
    'DesignColorsPage displays page heading',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Sistem Warna'),
        findsOneWidget,
      );

      expect(
        find.text('Sistem Warna UPP ONE'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignColorsPage displays four sections',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      const sections = [
        '01 — Warna Identiti',
        '02 — Warna Permukaan',
        '03 — Warna Teks dan Utama',
        '04 — Warna Status',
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
    'DesignColorsPage displays all 14 color swatches',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      const names = [
        'Navy',
        'Gold',
        'Background',
        'Surface',
        'Secondary Surface',
        'Border',
        'Primary Text',
        'Secondary Text',
        'Primary',
        'On Primary',
        'Success',
        'Warning',
        'Error',
        'Info',
      ];

      for (final name in names) {
        expect(
          find.text(name),
          findsOneWidget,
        );

        expect(
          find.byTooltip(
            'Salin kod warna $name',
          ),
          findsOneWidget,
        );
      }

      expect(
        find.byIcon(Icons.copy_outlined),
        findsNWidgets(14),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignColorsPage displays official identity colors',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      expect(
        find.text('Navy'),
        findsOneWidget,
      );

      expect(
        find.text('Gold'),
        findsOneWidget,
      );

      expect(
        find.text(
          colorToHex(AppColors.navy),
        ),
        findsWidgets,
      );

      expect(
        find.text(
          colorToHex(AppColors.gold),
        ),
        findsWidgets,
      );

      expect(
        AppColors.navy,
        const Color(0xFF102B46),
      );

      expect(
        AppColors.gold,
        const Color(0xFFD4B577),
      );
    },
  );

  testWidgets(
    'DesignColorsPage supports Light Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      await tester.pumpAndSettle();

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
    'DesignColorsPage supports Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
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
    'DesignColorsPage displays correct theme palette',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            const DesignColorsPage(),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final colors = [
          AppColors.navy,
          AppColors.gold,
          AppColors.background(isDark),
          AppColors.surface(isDark),
          AppColors.secondarySurface(isDark),
          AppColors.border(isDark),
          AppColors.primaryText(isDark),
          AppColors.secondaryText(isDark),
          AppColors.primary(isDark),
          AppColors.onPrimary(isDark),
          AppColors.statusSuccess(isDark),
          AppColors.statusWarning(isDark),
          AppColors.statusError(isDark),
          AppColors.statusInfo(isDark),
        ];

        for (final color in colors) {
          expect(
            find.text(colorToHex(color)),
            findsWidgets,
          );
        }

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'DesignColorsPage displays usage guidelines',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      expect(
        find.text('Panduan Penggunaan Warna'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.check_circle_outline),
        findsNWidgets(5),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignColorsPage copies HEX color successfully',
    (WidgetTester tester) async {
      String? copiedText;

      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            final arguments =
                call.arguments as Map;

            copiedText =
                arguments['text'] as String?;
          }

          return null;
        },
      );

      addTearDown(() {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      final copyButton = find.byTooltip(
        'Salin kod warna Navy',
      );

      await tester.ensureVisible(copyButton);
      await tester.pump();
      await tester.tap(copyButton);
      await tester.pumpAndSettle();

      expect(copiedText, '#102B46');

      expect(
        find.text(
          'Kod warna #102B46 telah disalin.',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignColorsPage handles clipboard failure',
    (WidgetTester tester) async {
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            throw PlatformException(
              code: 'clipboard_error',
              message: 'Simulated failure',
            );
          }

          return null;
        },
      );

      addTearDown(() {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      final copyButton = find.byTooltip(
        'Salin kod warna Navy',
      );

      await tester.ensureVisible(copyButton);
      await tester.pump();
      await tester.tap(copyButton);
      await tester.pumpAndSettle();

      expect(
        find.text('Kod warna gagal disalin.'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignColorsPage handles narrow mobile layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(320, 568),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignColorsPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.text('Panduan Penggunaan Warna'),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Panduan Penggunaan Warna',
        ).hitTestable(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignSystemPage opens color palette page',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      final colorCard = find.text('Sistem Warna');

      await tester.ensureVisible(colorCard);
      await tester.pump();
      await tester.tap(colorCard);
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignColorsPage),
        findsOneWidget,
      );

      expect(
        find.text('Sistem Warna UPP ONE'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignColorsPage returns to Design System',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      final colorCard = find.text('Sistem Warna');

      await tester.ensureVisible(colorCard);
      await tester.pump();
      await tester.tap(colorCard);
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignColorsPage),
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

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Color palette navigation inherits Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      final colorCard = find.text('Sistem Warna');

      await tester.ensureVisible(colorCard);
      await tester.pump();
      await tester.tap(colorCard);
      await tester.pumpAndSettle();

      final context = tester.element(
        find.byType(DesignColorsPage),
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
