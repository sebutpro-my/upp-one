import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_card.dart';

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
      body: Center(child: child),
    ),
  );
}

Finder cardMaterial() {
  return find.descendant(
    of: find.byType(AppCard),
    matching: find.byType(Material),
  );
}

void main() {
  testWidgets(
    'AppCard displays child content',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppCard(
            child: Text('Rekod Projek'),
          ),
        ),
      );

      expect(find.byType(AppCard), findsOneWidget);
      expect(find.text('Rekod Projek'), findsOneWidget);
    },
  );

  testWidgets(
    'AppCard interactive executes callback',
    (WidgetTester tester) async {
      int tapCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppCard(
            onTap: () => tapCount++,
            child: const Text('Kad Interaktif'),
          ),
        ),
      );

      expect(find.byType(InkWell), findsOneWidget);

      await tester.tap(find.text('Kad Interaktif'));
      await tester.pumpAndSettle();

      expect(tapCount, 1);
    },
  );

  testWidgets(
    'AppCard static has no interactive surface',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppCard(
            child: Text('Kad Maklumat'),
          ),
        ),
      );

      expect(find.text('Kad Maklumat'), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    },
  );

  testWidgets(
    'AppCard adapts surface and border to themes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            const AppCard(
              child: Text('Kad UPP ONE'),
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final material = tester.widget<Material>(
          cardMaterial(),
        );

        expect(
          material.color,
          AppColors.surface(isDark),
        );

        final shape =
            material.shape as RoundedRectangleBorder;

        expect(
          shape.side.color,
          AppColors.border(isDark),
        );

        expect(shape.side.width, 1);
      }
    },
  );

  testWidgets(
    'AppCard supports custom radius and padding',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppCard(
            borderRadius: 24,
            padding: EdgeInsets.all(12),
            child: Text('Kad Tersuai'),
          ),
        ),
      );

      final material = tester.widget<Material>(
        cardMaterial(),
      );

      final shape =
          material.shape as RoundedRectangleBorder;

      expect(
        shape.borderRadius,
        BorderRadius.circular(24),
      );

      final padding = tester.widget<Padding>(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Padding &&
                widget.child is Text,
          ),
        ),
      );

      expect(
        padding.padding,
        const EdgeInsets.all(12),
      );
    },
  );

  testWidgets(
    'AppCard supports hidden border',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppCard(
            showBorder: false,
            child: Text('Kad Tanpa Sempadan'),
          ),
        ),
      );

      final material = tester.widget<Material>(
        cardMaterial(),
      );

      final shape =
          material.shape as RoundedRectangleBorder;

      expect(shape.side, BorderSide.none);
    },
  );
}
