import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_status_badge.dart';
import 'package:upp_one/widgets/app_priority_badge.dart';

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
      body: Center(
        child: child,
      ),
    ),
  );
}

void main() {
  group('UPP ONE AppStatusBadge', () {
    testWidgets(
      'AppStatusBadge displays label',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppStatusBadge(
              label: 'Draf',
            ),
          ),
        );

        expect(
          find.text('Draf'),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.circle_outlined),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AppStatusBadge supports all five tones',
      (WidgetTester tester) async {
        const tones = [
          AppStatusBadgeTone.neutral,
          AppStatusBadgeTone.info,
          AppStatusBadgeTone.warning,
          AppStatusBadgeTone.success,
          AppStatusBadgeTone.danger,
        ];

        const icons = [
          Icons.circle_outlined,
          Icons.schedule,
          Icons.warning_amber_rounded,
          Icons.check_circle_outline,
          Icons.error_outline,
        ];

        for (int i = 0; i < tones.length; i++) {
          await tester.pumpWidget(
            buildTestApp(
              AppStatusBadge(
                label: 'Status Ujian',
                tone: tones[i],
              ),
            ),
          );

          expect(
            find.byIcon(icons[i]),
            findsOneWidget,
          );

          expect(
            find.text('Status Ujian'),
            findsOneWidget,
          );

          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'AppStatusBadge supports custom icon',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppStatusBadge(
              label: 'Dalam Tindakan',
              tone: AppStatusBadgeTone.info,
              icon: Icons.assignment_outlined,
            ),
          ),
        );

        expect(
          find.byIcon(Icons.assignment_outlined),
          findsOneWidget,
        );

        expect(
          find.byIcon(Icons.schedule),
          findsNothing,
        );
      },
    );

    testWidgets(
      'AppStatusBadge supports hiding icon',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppStatusBadge(
              label: 'Diluluskan',
              tone: AppStatusBadgeTone.success,
              showIcon: false,
            ),
          ),
        );

        expect(
          find.text('Diluluskan'),
          findsOneWidget,
        );

        expect(
          find.byType(Icon),
          findsNothing,
        );
      },
    );

    testWidgets(
      'AppStatusBadge supports compact mode',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppStatusBadge(
                  key: Key('standard_badge'),
                  label: 'Selesai',
                  tone: AppStatusBadgeTone.success,
                ),
                AppStatusBadge(
                  key: Key('compact_badge'),
                  label: 'Selesai',
                  tone: AppStatusBadgeTone.success,
                  compact: true,
                ),
              ],
            ),
          ),
        );

        final standardSize = tester.getSize(
          find.byKey(
            const Key('standard_badge'),
          ),
        );

        final compactSize = tester.getSize(
          find.byKey(
            const Key('compact_badge'),
          ),
        );

        expect(
          compactSize.height,
          lessThan(standardSize.height),
        );

        expect(
          compactSize.width,
          lessThan(standardSize.width),
        );
      },
    );

    testWidgets(
      'AppStatusBadge uses correct theme colors',
      (WidgetTester tester) async {
        for (final isDark in [false, true]) {
          final colors = <AppStatusBadgeTone, Color>{
            AppStatusBadgeTone.neutral:
                AppColors.secondaryText(isDark),
            AppStatusBadgeTone.info:
                AppColors.statusInfo(isDark),
            AppStatusBadgeTone.warning:
                AppColors.statusWarning(isDark),
            AppStatusBadgeTone.success:
                AppColors.statusSuccess(isDark),
            AppStatusBadgeTone.danger:
                AppColors.statusError(isDark),
          };

          for (final entry in colors.entries) {
            await tester.pumpWidget(
              buildTestApp(
                AppStatusBadge(
                  label: 'Status Ujian',
                  tone: entry.key,
                ),
                isDark: isDark,
              ),
            );

            await tester.pumpAndSettle();

            final label = tester.widget<Text>(
              find.text('Status Ujian'),
            );

            final icon = tester.widget<Icon>(
              find.byType(Icon),
            );

            expect(
              label.style?.color,
              entry.value,
            );

            expect(
              icon.color,
              entry.value,
            );

            expect(
              tester.takeException(),
              isNull,
            );
          }
        }
      },
    );

    testWidgets(
      'AppStatusBadge supports accessibility label',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppStatusBadge(
              label: 'Selesai',
              tone: AppStatusBadgeTone.success,
            ),
          ),
        );

        final semantics = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label ==
                  'Status: Selesai',
        );

        expect(semantics, findsOneWidget);
      },
    );

    testWidgets(
      'AppStatusBadge handles narrow layout',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const SizedBox(
              width: 140,
              child: AppStatusBadge(
                label:
                    'Menunggu Kelulusan Pengurusan',
                tone: AppStatusBadgeTone.warning,
              ),
            ),
          ),
        );

        expect(
          find.text(
            'Menunggu Kelulusan Pengurusan',
          ),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('UPP ONE AppPriorityBadge', () {
    testWidgets(
      'AppPriorityBadge supports all four levels',
      (WidgetTester tester) async {
        const labels = [
          'Rendah',
          'Sederhana',
          'Tinggi',
          'Kritikal',
        ];

        for (
          int i = 0;
          i < AppPriorityLevel.values.length;
          i++
        ) {
          await tester.pumpWidget(
            buildTestApp(
              AppPriorityBadge(
                priority:
                    AppPriorityLevel.values[i],
              ),
            ),
          );

          expect(
            find.text(labels[i]),
            findsOneWidget,
          );

          expect(
            find.byType(AppStatusBadge),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'AppPriorityBadge maps tones and icons',
      (WidgetTester tester) async {
        const tones = [
          AppStatusBadgeTone.neutral,
          AppStatusBadgeTone.info,
          AppStatusBadgeTone.warning,
          AppStatusBadgeTone.danger,
        ];

        const icons = [
          Icons.arrow_downward,
          Icons.remove,
          Icons.arrow_upward,
          Icons.warning_amber_rounded,
        ];

        for (
          int i = 0;
          i < AppPriorityLevel.values.length;
          i++
        ) {
          await tester.pumpWidget(
            buildTestApp(
              AppPriorityBadge(
                priority:
                    AppPriorityLevel.values[i],
              ),
            ),
          );

          final badge =
              tester.widget<AppStatusBadge>(
            find.byType(AppStatusBadge),
          );

          expect(badge.tone, tones[i]);

          expect(
            find.byIcon(icons[i]),
            findsOneWidget,
          );
        }
      },
    );

    testWidgets(
      'AppPriorityBadge supports custom label',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppPriorityBadge(
              priority: AppPriorityLevel.critical,
              label: 'Segera',
            ),
          ),
        );

        expect(
          find.text('Segera'),
          findsOneWidget,
        );

        expect(
          find.text('Kritikal'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'AppPriorityBadge supports hiding icon',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppPriorityBadge(
              priority: AppPriorityLevel.high,
              showIcon: false,
            ),
          ),
        );

        expect(
          find.text('Tinggi'),
          findsOneWidget,
        );

        expect(
          find.byType(Icon),
          findsNothing,
        );
      },
    );

    testWidgets(
      'AppPriorityBadge supports compact mode',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppPriorityBadge(
              priority: AppPriorityLevel.high,
              compact: true,
            ),
          ),
        );

        final badge =
            tester.widget<AppStatusBadge>(
          find.byType(AppStatusBadge),
        );

        expect(badge.compact, isTrue);

        final label = tester.widget<Text>(
          find.text('Tinggi'),
        );

        expect(label.style?.fontSize, 11);
      },
    );

    testWidgets(
      'AppPriorityBadge adapts to both themes',
      (WidgetTester tester) async {
        for (final isDark in [false, true]) {
          await tester.pumpWidget(
            buildTestApp(
              const AppPriorityBadge(
                priority: AppPriorityLevel.critical,
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          final label = tester.widget<Text>(
            find.text('Kritikal'),
          );

          final icon = tester.widget<Icon>(
            find.byType(Icon),
          );

          expect(
            label.style?.color,
            AppColors.statusError(isDark),
          );

          expect(
            icon.color,
            AppColors.statusError(isDark),
          );

          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'AppPriorityBadge supports accessibility label',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildTestApp(
            const AppPriorityBadge(
              priority: AppPriorityLevel.critical,
            ),
          ),
        );

        final semantics = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label ==
                  'Keutamaan: Kritikal',
        );

        expect(semantics, findsOneWidget);
      },
    );
  });
}
