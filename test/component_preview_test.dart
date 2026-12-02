import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/main.dart';
import 'package:upp_one/widgets/app_logo.dart';
import 'package:upp_one/widgets/app_button.dart';
import 'package:upp_one/widgets/app_card.dart';
import 'package:upp_one/widgets/app_stat_card.dart';
import 'package:upp_one/widgets/component_preview.dart';

void main() {
  testWidgets(
    'UPP ONE complete design component integration',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp(showDesignPreview: true));
      await tester.pumpAndSettle();

      expect(
        find.byType(ComponentPreview),
        findsOneWidget,
      );

      expect(
        find.byType(AppLogo, skipOffstage: false),
        findsNWidgets(3),
      );

      expect(
        find.byType(AppButton, skipOffstage: false),
        findsNWidgets(8),
      );

      expect(
        find.byType(AppCard, skipOffstage: false),
        findsNWidgets(10),
      );

      expect(
        find.byType(AppStatCard, skipOffstage: false),
        findsNWidgets(5),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE component integration survives theme changes',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp(showDesignPreview: true));
      await tester.pumpAndSettle();

      for (int i = 0; i < 4; i++) {
        await tester.tap(
          find.byKey(const Key('theme_toggle')),
        );

        await tester.pumpAndSettle();

        expect(
          find.byType(
            ComponentPreview,
            skipOffstage: false,
          ),
          findsOneWidget,
        );

        expect(
          find.byType(
            AppButton,
            skipOffstage: false,
          ),
          findsNWidgets(8),
        );

        expect(
          find.byType(
            AppStatCard,
            skipOffstage: false,
          ),
          findsNWidgets(5),
        );

        expect(tester.takeException(), isNull);
      }

      expect(find.text('LIGHT MODE'), findsOneWidget);
    },
  );

  testWidgets(
    'UPP ONE integrated button callback works',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp(showDesignPreview: true));
      await tester.pumpAndSettle();

      final saveButton = find.text(
        'Simpan Rekod',
        skipOffstage: false,
      );

      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();

      await tester.tap(saveButton);
      await tester.pump(
        const Duration(milliseconds: 300),
      );

      expect(
        find.text('Ujian simpan berjaya'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);

      await tester.pump(
        const Duration(seconds: 3),
      );

      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'UPP ONE components support mobile screen size',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);

      addTearDown(
        tester.view.resetPhysicalSize,
      );

      addTearDown(
        tester.view.resetDevicePixelRatio,
      );

      await tester.pumpWidget(const MyApp(showDesignPreview: true));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.text(
          'Komponen Statistik',
          skipOffstage: false,
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(
          AppStatCard,
          skipOffstage: false,
        ),
        findsNWidgets(5),
      );

      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byKey(const Key('theme_toggle')),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );
}
