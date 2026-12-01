import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/design_system_page.dart';
import 'package:upp_one/pages/design_identity_page.dart';
import 'package:upp_one/widgets/app_logo.dart';
import 'package:upp_one/widgets/app_card.dart';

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

void main() {
  testWidgets(
    'DesignIdentityPage displays page heading',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Identiti Visual'),
        findsOneWidget,
      );

      expect(
        find.text('Identiti Visual UPP ONE'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignIdentityPage displays all three logos',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(AppLogo),
        findsNWidgets(3),
      );

      expect(
        find.text('01 — Logo Utama'),
        findsOneWidget,
      );

      expect(
        find.text('02 — Logo Horizontal'),
        findsOneWidget,
      );

      expect(
        find.text('03 — Logo Monogram'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignIdentityPage uses correct logo types',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
        ),
      );

      final logos = tester.widgetList<AppLogo>(
        find.byType(AppLogo),
      ).toList();

      expect(
        logos.map((logo) => logo.type).toList(),
        [
          AppLogoType.primary,
          AppLogoType.horizontal,
          AppLogoType.monogram,
        ],
      );
    },
  );

  testWidgets(
    'DesignIdentityPage uses correct logo heights',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
        ),
      );

      final logos = tester.widgetList<AppLogo>(
        find.byType(AppLogo),
      ).toList();

      expect(logos[0].height, 240);
      expect(logos[1].height, 100);
      expect(logos[2].height, 100);
    },
  );

  testWidgets(
    'DesignIdentityPage displays usage guidelines',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
        ),
      );

      expect(
        find.text('Panduan Penggunaan Logo'),
        findsOneWidget,
      );

      expect(
        find.text('Cadangan Penggunaan'),
        findsNWidgets(3),
      );

      expect(
        find.text(
          'Gunakan aset logo rasmi UPP ONE.',
        ),
        findsOneWidget,
      );

      expect(
        find.text(
          'Kekalkan nisbah asal logo.',
        ),
        findsOneWidget,
      );

      expect(
        find.text(
          'Jangan ubah warna rasmi logo.',
        ),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.check_circle_outline),
        findsNWidgets(5),
      );
    },
  );

  testWidgets(
    'DesignIdentityPage supports Light Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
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
    'DesignIdentityPage supports Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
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

      expect(
        find.byType(AppLogo),
        findsNWidgets(3),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignIdentityPage displays correct theme assets',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            const DesignIdentityPage(),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        for (final type in AppLogoType.values) {
          final logoFinder = find.byWidgetPredicate(
            (widget) =>
                widget is AppLogo &&
                widget.type == type,
          );

          final imageFinder = find.descendant(
            of: logoFinder,
            matching: find.byType(Image),
          );

          expect(imageFinder, findsOneWidget);

          final image = tester.widget<Image>(
            imageFinder,
          );

          final provider =
              image.image as AssetImage;

          expect(
            provider.assetName,
            AppLogo.assetFor(type, isDark),
          );
        }

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'DesignSystemPage displays six categories',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      const categories = [
        'Identiti Visual',
        'Sistem Warna',
        'Tipografi',
        'Butang dan Kad',
        'Komponen Borang',
        'Status dan Notifikasi',
      ];

      for (final category in categories) {
        expect(
          find.text(category),
          findsOneWidget,
        );
      }

      expect(
        find.byType(AppCard),
        findsNWidgets(6),
      );

      expect(
        find.text('Lihat komponen'),
        findsNWidgets(6),
      );

      expect(
        find.text('Dalam integrasi'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'DesignSystemPage opens identity page',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      final identityCard = find.text(
        'Identiti Visual',
      );

      await tester.ensureVisible(identityCard);
      await tester.pump();
      await tester.tap(identityCard);
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignIdentityPage),
        findsOneWidget,
      );

      expect(
        find.byType(AppLogo),
        findsNWidgets(3),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignIdentityPage returns to Design System',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      final identityCard = find.text(
        'Identiti Visual',
      );

      await tester.ensureVisible(identityCard);
      await tester.pump();
      await tester.tap(identityCard);
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignIdentityPage),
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
    'Identity navigation inherits Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      final identityCard = find.text(
        'Identiti Visual',
      );

      await tester.ensureVisible(identityCard);
      await tester.pump();
      await tester.tap(identityCard);
      await tester.pumpAndSettle();

      final context = tester.element(
        find.byType(DesignIdentityPage),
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

  testWidgets(
  'DesignSystemPage has all categories active',
  (WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestApp(
        const DesignSystemPage(),
      ),
    );

    await tester.pumpAndSettle();

    expect(
      find.text('Lihat komponen'),
      findsNWidgets(6),
    );

    expect(
      find.text('Dalam integrasi'),
      findsNothing,
    );

    expect(
      find.byIcon(Icons.chevron_right),
      findsNWidgets(6),
    );

    expect(
      find.byIcon(Icons.schedule_outlined),
      findsNothing,
    );

    expect(tester.takeException(), isNull);
  },
);
      await tester.pumpAndSettle();

      final inactiveCard = find.text(
        'Status dan Notifikasi',
      );

      await tester.ensureVisible(inactiveCard);
      await tester.pump();
      await tester.tap(inactiveCard);
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignSystemPage),
        findsOneWidget,
      );

      expect(
        find.byType(DesignIdentityPage),
        findsNothing,
      );

      expect(
        find.text('Dalam integrasi'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignIdentityPage handles mobile layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(390, 844),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignIdentityPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.text('Panduan Penggunaan Logo'),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Panduan Penggunaan Logo',
        ).hitTestable(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignSystemPage handles narrow layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(320, 568),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      final identityPosition =
          tester.getTopLeft(
        find.text('Identiti Visual'),
      );

      final colorPosition =
          tester.getTopLeft(
        find.text('Sistem Warna'),
      );

      expect(
        identityPosition.dx,
        closeTo(colorPosition.dx, 1),
      );

      expect(
        colorPosition.dy,
        greaterThan(identityPosition.dy),
      );

      expect(tester.takeException(), isNull);
    },
  );
}
