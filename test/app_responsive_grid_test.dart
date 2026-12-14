
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/widgets/app_responsive_grid.dart';

Future<void> pumpGrid(
  WidgetTester tester, {
  required double width,
  int itemCount = 8,
}) async {
  await tester.view.resetPhysicalSize();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(2000, 1600);

  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: AppResponsiveGrid(
              children: [
                for (int i = 0; i < itemCount; i++)
                  SizedBox(
                    key: ValueKey('grid_item_$i'),
                    height: 80,
                    child: Text('Item $i'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  await tester.pumpAndSettle();
}

int firstRowCount(
  WidgetTester tester,
  int itemCount,
) {
  if (itemCount == 0) return 0;

  final firstY = tester
      .getTopLeft(
        find.byKey(const ValueKey('grid_item_0')),
      )
      .dy;

  int count = 0;

  for (int i = 0; i < itemCount; i++) {
    final position = tester.getTopLeft(
      find.byKey(ValueKey('grid_item_$i')),
    );

    if ((position.dy - firstY).abs() < 0.1) {
      count++;
    }
  }

  return count;
}

void main() {
  group('Responsive Grid Columns', () {
    const cases = <double, int>{
      320: 1,
      390: 1,
      599: 1,
      600: 2,
      768: 2,
      899: 2,
      900: 3,
      1024: 3,
      1199: 3,
      1200: 4,
      1440: 4,
      1600: 4,
    };

    for (final entry in cases.entries) {
      testWidgets(
        'Width ${entry.key}: ${entry.value} columns',
        (tester) async {
          await pumpGrid(
            tester,
            width: entry.key,
          );

          expect(
            firstRowCount(tester, 8),
            entry.value,
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Responsive Grid Behaviour', () {
    testWidgets(
      'Empty grid renders safely',
      (tester) async {
        await pumpGrid(
          tester,
          width: 390,
          itemCount: 0,
        );

        expect(find.byType(Wrap), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Single card renders correctly',
      (tester) async {
        await pumpGrid(
          tester,
          width: 390,
          itemCount: 1,
        );

        expect(
          find.byKey(const ValueKey('grid_item_0')),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'All cards remain available',
      (tester) async {
        await pumpGrid(
          tester,
          width: 768,
          itemCount: 6,
        );

        for (int i = 0; i < 6; i++) {
          expect(
            find.byKey(ValueKey('grid_item_$i')),
            findsOneWidget,
          );
        }

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Card width respects available space',
      (tester) async {
        await pumpGrid(
          tester,
          width: 390,
        );

        final size = tester.getSize(
          find.byKey(const ValueKey('grid_item_0')),
        );

        expect(size.width, closeTo(390, 0.1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Desktop cards have equal widths',
      (tester) async {
        await pumpGrid(
          tester,
          width: 1440,
        );

        final firstWidth = tester
            .getSize(
              find.byKey(
                const ValueKey('grid_item_0'),
              ),
            )
            .width;

        for (int i = 1; i < 8; i++) {
          final width = tester
              .getSize(
                find.byKey(
                  ValueKey('grid_item_$i'),
                ),
              )
              .width;

          expect(width, closeTo(firstWidth, 0.1));
        }

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Zero width renders safely',
      (tester) async {
        await pumpGrid(
          tester,
          width: 0,
        );

        expect(find.byType(Wrap), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
