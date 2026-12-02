import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/main.dart';
import 'package:upp_one/pages/design_system_page.dart';
import 'package:upp_one/pages/design_identity_page.dart';
import 'package:upp_one/pages/design_colors_page.dart';
import 'package:upp_one/pages/design_typography_page.dart';
import 'package:upp_one/pages/design_components_page.dart';
import 'package:upp_one/pages/design_form_page.dart';
import 'package:upp_one/pages/design_status_page.dart';
import 'package:upp_one/widgets/component_preview.dart';
import 'package:upp_one/widgets/form_preview.dart';

Widget buildTestApp({
  bool isDark = false,
  VoidCallback? onToggleTheme,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: LogoPreviewPage(
      isDarkMode: isDark,
      onToggleTheme: onToggleTheme ?? () {},
    ),
  );
}

Finder designSystemButton() {
  return find.byKey(
    const Key('open_design_system'),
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

Future<void> openDesignSystem(
  WidgetTester tester,
) async {
  await tapVisible(
    tester,
    designSystemButton(),
  );
}

Future<void> openCategory(
  WidgetTester tester,
  String category,
) async {
  await tapVisible(
    tester,
    find.text(category),
  );
}

Future<void> returnToPreviousPage(
  WidgetTester tester,
) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

final Map<String, Type> categoryPages = {
  'Identiti Visual': DesignIdentityPage,
  'Sistem Warna': DesignColorsPage,
  'Tipografi': DesignTypographyPage,
  'Butang dan Kad': DesignComponentsPage,
  'Komponen Borang': DesignFormPage,
  'Status dan Notifikasi': DesignStatusPage,
};

void main() {
  testWidgets(
    'Main page displays Design System access card',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      expect(
  find.descendant(
    of: find.ancestor(
      of: designSystemButton(),
      matching: find.byType(Card),
    ),
    matching: find.text('UPP ONE Design System'),
  ),
  findsOneWidget,
);

      expect(
        designSystemButton(),
        findsOneWidget,
      );

      expect(
        find.text('Buka Design System'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Main page opens Design System',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      await openDesignSystem(tester);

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
    'Design System displays all six active categories',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      await openDesignSystem(tester);

      for (final category in categoryPages.keys) {
        expect(
          find.text(category),
          findsOneWidget,
        );
      }

      expect(
        find.text('Lihat komponen'),
        findsNWidgets(6),
      );

      expect(
        find.text('Dalam integrasi'),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  for (final entry in categoryPages.entries) {
    testWidgets(
      'Main navigation opens ${entry.key}',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(),
        );

        await tester.pumpAndSettle();

        await openDesignSystem(tester);

        await openCategory(
          tester,
          entry.key,
        );

        expect(
          find.byType(entry.value),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);

        await returnToPreviousPage(tester);

        expect(
          find.byType(DesignSystemPage),
          findsOneWidget,
        );

        expect(
          find.byType(entry.value),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Design System returns to main page',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      await openDesignSystem(tester);

      await returnToPreviousPage(tester);

      expect(
        find.byType(LogoPreviewPage),
        findsOneWidget,
      );

      expect(
        find.byType(DesignSystemPage),
        findsNothing,
      );

      expect(
        designSystemButton(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Design System inherits Light Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      await openDesignSystem(tester);

      final context = tester.element(
        find.byType(DesignSystemPage),
      );

      expect(
        Theme.of(context).brightness,
        Brightness.light,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Design System inherits Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      await openDesignSystem(tester);

      final context = tester.element(
        find.byType(DesignSystemPage),
      );

      expect(
        Theme.of(context).brightness,
        Brightness.dark,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'All six categories inherit Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      await openDesignSystem(tester);

      for (final entry in categoryPages.entries) {
        await openCategory(
          tester,
          entry.key,
        );

        final context = tester.element(
          find.byType(entry.value),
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

        await returnToPreviousPage(tester);
      }

      expect(
        find.byType(DesignSystemPage),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Main navigation preserves existing previews',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(ComponentPreview),
        findsOneWidget,
      );

      expect(
        find.byType(FormPreview),
        findsOneWidget,
      );

      await openDesignSystem(tester);

      await returnToPreviousPage(tester);

      expect(
        find.byType(ComponentPreview),
        findsOneWidget,
      );

      expect(
        find.byType(FormPreview),
        findsOneWidget,
      );

      expect(
        find.text('Buka Pengujian Status'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Main navigation handles mobile layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(390, 844),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await openDesignSystem(tester);

      expect(
        find.byType(DesignSystemPage),
        findsOneWidget,
      );

      await openCategory(
        tester,
        'Identiti Visual',
      );

      expect(
        find.byType(DesignIdentityPage),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);

      await returnToPreviousPage(tester);
      await returnToPreviousPage(tester);

      expect(
        find.byType(LogoPreviewPage),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Main navigation can be opened repeatedly',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      for (int i = 0; i < 3; i++) {
        await openDesignSystem(tester);

        expect(
          find.byType(DesignSystemPage),
          findsOneWidget,
        );

        await returnToPreviousPage(tester);

        expect(
          find.byType(LogoPreviewPage),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );
}
