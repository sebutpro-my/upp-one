import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/core/theme/app_typography.dart';
import 'package:upp_one/pages/design_typography_page.dart';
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

Map<String, TextStyle> expectedStyles(
  bool isDark,
) {
  return {
    'Display':
        AppTypography.display(isDark),
    'Heading Large':
        AppTypography.headingLarge(isDark),
    'Heading Medium':
        AppTypography.headingMedium(isDark),
    'Heading Small':
        AppTypography.headingSmall(isDark),
    'Body Large':
        AppTypography.bodyLarge(isDark),
    'Body Medium':
        AppTypography.bodyMedium(isDark),
    'Body Small':
        AppTypography.bodySmall(isDark),
    'Label':
        AppTypography.label(isDark),
    'Button':
    AppTypography.button(isDark).copyWith(
      color: AppColors.primaryText(isDark),
    ),
    'Caption':
        AppTypography.caption(isDark),
  };
}

Future<void> openTypographyPage(
  WidgetTester tester,
) async {
  final typographyCard = find.text('Tipografi');

  await tester.ensureVisible(typographyCard);
  await tester.pump();
  await tester.tap(typographyCard);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'DesignTypographyPage displays page heading',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Tipografi'),
        findsOneWidget,
      );

      expect(
        find.text('Tipografi UPP ONE'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignTypographyPage displays four sections',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      const sections = [
        '01 — Keluarga Font',
        '02 — Gaya Tajuk',
        '03 — Gaya Kandungan',
        '04 — Gaya Sokongan',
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
    'DesignTypographyPage displays font families',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      expect(
        find.text('Plus Jakarta Sans'),
        findsWidgets,
      );

      expect(
        find.text('Inter'),
        findsWidgets,
      );

      expect(
        find.text('Font utama tajuk'),
        findsOneWidget,
      );

      expect(
        find.text('Font utama kandungan'),
        findsOneWidget,
      );

      expect(
        find.text('Aa Bb Cc'),
        findsNWidgets(2),
      );
    },
  );

  testWidgets(
    'DesignTypographyPage displays character samples',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      expect(
        find.text('ABCDEFGHIJKLMNOPQRSTUVWXYZ'),
        findsNWidgets(2),
      );

      expect(
        find.text('abcdefghijklmnopqrstuvwxyz'),
        findsNWidgets(2),
      );

      expect(
        find.text('0123456789'),
        findsNWidgets(2),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignTypographyPage displays all ten text styles',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      for (
        final name in expectedStyles(false).keys
      ) {
        expect(
          find.text(name),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignTypographyPage uses centralized text styles',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            const DesignTypographyPage(),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final styles = expectedStyles(isDark);

        for (final entry in styles.entries) {
          final sample = tester.widget<Text>(
            find.text(entry.key),
          );

          expect(
            sample.style?.fontFamily,
            entry.value.fontFamily,
          );

          expect(
            sample.style?.fontSize,
            entry.value.fontSize,
          );

          expect(
            sample.style?.fontWeight,
            entry.value.fontWeight,
          );

          expect(
            sample.style?.color,
            entry.value.color,
          );
        }

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'DesignTypographyPage displays font metadata',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      final styles = expectedStyles(false);

      for (final style in styles.values) {
        final size = style.fontSize ?? 14;

        final weight =
            style.fontWeight ??
                FontWeight.w400;

        expect(
          find.text(
            '${size.toStringAsFixed(0)} px',
          ),
          findsWidgets,
        );

        expect(
          find.text(
            'Weight ${weight.value}',
          ),
          findsWidgets,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignTypographyPage uses correct sample fonts',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      final samples = tester.widgetList<Text>(
        find.text('Aa Bb Cc'),
      ).toList();

      expect(samples.length, 2);

      expect(
        samples[0].style?.fontFamily,
        AppTypography.headingFont,
      );

      expect(
        samples[1].style?.fontFamily,
        AppTypography.bodyFont,
      );

      expect(
        samples[0].style?.fontWeight,
        FontWeight.w700,
      );

      expect(
        samples[1].style?.fontWeight,
        FontWeight.w400,
      );

      expect(samples[0].style?.fontSize, 36);
      expect(samples[1].style?.fontSize, 36);
    },
  );

  testWidgets(
    'DesignTypographyPage supports Light Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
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
    'DesignTypographyPage supports Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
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
    'DesignTypographyPage uses correct sample colors',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            const DesignTypographyPage(),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final samples = tester.widgetList<Text>(
          find.text('Aa Bb Cc'),
        );

        for (final sample in samples) {
          expect(
            sample.style?.color,
            AppColors.primary(isDark),
          );
        }

        final numberSamples =
            tester.widgetList<Text>(
          find.text('0123456789'),
        );

        for (final sample in numberSamples) {
          expect(
            sample.style?.color,
            AppColors.primaryText(isDark),
          );
        }

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'DesignTypographyPage displays usage guidelines',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      expect(
        find.text(
          'Panduan Penggunaan Tipografi',
        ),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.check_circle_outline),
        findsNWidgets(6),
      );

      expect(
        find.text(
          'Gunakan AppTypography sebagai '
          'sumber utama gaya tulisan.',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignTypographyPage handles narrow layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(320, 568),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignTypographyPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.text(
          'Panduan Penggunaan Tipografi',
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Panduan Penggunaan Tipografi',
        ).hitTestable(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignSystemPage opens typography page',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openTypographyPage(tester);

      expect(
        find.byType(DesignTypographyPage),
        findsOneWidget,
      );

      expect(
        find.text('Tipografi UPP ONE'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignTypographyPage returns to Design System',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openTypographyPage(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignTypographyPage),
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
    'Typography navigation inherits Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      await openTypographyPage(tester);

      final context = tester.element(
        find.byType(DesignTypographyPage),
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
