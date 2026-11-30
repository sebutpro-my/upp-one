import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_loading_state.dart';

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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'AppLoadingState displays default loading state',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppLoadingState(),
        ),
      );

      expect(
        find.text('Memuatkan Maklumat'),
        findsOneWidget,
      );

      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
      );

      expect(
        find.byType(LinearProgressIndicator),
        findsNothing,
      );

      final indicator =
          tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );

      expect(indicator.value, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppLoadingState supports custom title and message',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppLoadingState(
            title: 'Memuatkan Rekod',
            message: 'Sila tunggu sebentar.',
            progress: 0.5,
          ),
        ),
      );

      expect(
        find.text('Memuatkan Rekod'),
        findsOneWidget,
      );

      expect(
        find.text('Sila tunggu sebentar.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppLoadingState displays circular progress',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppLoadingState(
            title: 'Memuatkan Rekod',
            progress: 0.65,
          ),
        ),
      );

      final indicator =
          tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );

      expect(indicator.value, 0.65);

      expect(
        find.text('65%'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppLoadingState displays linear progress',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppLoadingState(
            title: 'Memproses Dokumen',
            type: AppLoadingType.linear,
            progress: 0.75,
          ),
        ),
      );

      final indicator =
          tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );

      expect(indicator.value, 0.75);

      expect(
        find.text('75%'),
        findsOneWidget,
      );

      expect(
        find.byType(CircularProgressIndicator),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppLoadingState hides percentage when disabled',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppLoadingState(
            progress: 0.65,
            showPercentage: false,
          ),
        ),
      );

      expect(
        find.text('65%'),
        findsNothing,
      );

      final indicator =
          tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );

      expect(indicator.value, 0.65);
    },
  );

  testWidgets(
    'AppLoadingState supports indeterminate progress',
    (WidgetTester tester) async {
      for (final type in AppLoadingType.values) {
        await tester.pumpWidget(
          buildTestApp(
            AppLoadingState(
              type: type,
            ),
          ),
        );

        await tester.pump(
          const Duration(milliseconds: 100),
        );

        if (type == AppLoadingType.circular) {
          final indicator =
              tester.widget<CircularProgressIndicator>(
            find.byType(
              CircularProgressIndicator,
            ),
          );

          expect(indicator.value, isNull);
        } else {
          final indicator =
              tester.widget<LinearProgressIndicator>(
            find.byType(
              LinearProgressIndicator,
            ),
          );

          expect(indicator.value, isNull);
        }

        expect(
          find.textContaining('%'),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppLoadingState clamps out of range progress',
    (WidgetTester tester) async {
      final cases = <double, double>{
        -0.5: 0.0,
        1.5: 1.0,
      };

      for (final entry in cases.entries) {
        await tester.pumpWidget(
          buildTestApp(
            AppLoadingState(
              progress: entry.key,
            ),
          ),
        );

        final indicator =
            tester.widget<CircularProgressIndicator>(
          find.byType(
            CircularProgressIndicator,
          ),
        );

        expect(
          indicator.value,
          entry.value,
        );

        expect(
          find.text(
            '${(entry.value * 100).round()}%',
          ),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppLoadingState handles non-finite progress',
    (WidgetTester tester) async {
      final invalidValues = [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ];

      for (final value in invalidValues) {
        await tester.pumpWidget(
          buildTestApp(
            AppLoadingState(
              progress: value,
            ),
          ),
        );

        await tester.pump(
          const Duration(milliseconds: 100),
        );

        final indicator =
            tester.widget<CircularProgressIndicator>(
          find.byType(
            CircularProgressIndicator,
          ),
        );

        expect(indicator.value, isNull);

        expect(
          find.textContaining('%'),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppLoadingState supports compact circular mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Column(
            children: [
              AppLoadingState(
                key: Key('standard_loading'),
                progress: 0.5,
              ),
              AppLoadingState(
                key: Key('compact_loading'),
                progress: 0.5,
                compact: true,
              ),
            ],
          ),
        ),
      );

      final standardFinder = find.descendant(
        of: find.byKey(
          const Key('standard_loading'),
        ),
        matching: find.byType(
          CircularProgressIndicator,
        ),
      );

      final compactFinder = find.descendant(
        of: find.byKey(
          const Key('compact_loading'),
        ),
        matching: find.byType(
          CircularProgressIndicator,
        ),
      );

      expect(
        tester.getSize(standardFinder).width,
        52,
      );

      expect(
        tester.getSize(compactFinder).width,
        32,
      );

      final standard =
          tester.widget<CircularProgressIndicator>(
        standardFinder,
      );

      final compact =
          tester.widget<CircularProgressIndicator>(
        compactFinder,
      );

      expect(standard.strokeWidth, 4);
      expect(compact.strokeWidth, 3);
    },
  );

  testWidgets(
    'AppLoadingState supports compact linear mode',
    (WidgetTester tester) async {
      for (final compact in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            AppLoadingState(
              type: AppLoadingType.linear,
              progress: 0.5,
              compact: compact,
            ),
          ),
        );

        final indicator =
            tester.widget<LinearProgressIndicator>(
          find.byType(
            LinearProgressIndicator,
          ),
        );

        expect(
          indicator.minHeight,
          compact ? 5.0 : 8.0,
        );
      }
    },
  );

  testWidgets(
    'AppLoadingState uses correct theme colors',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        for (final type in AppLoadingType.values) {
          await tester.pumpWidget(
            buildTestApp(
              AppLoadingState(
                title: 'Memuatkan Rekod',
                message: 'Data simulasi.',
                progress: 0.5,
                type: type,
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          if (type == AppLoadingType.circular) {
            final indicator =
                tester.widget<CircularProgressIndicator>(
              find.byType(
                CircularProgressIndicator,
              ),
            );

            expect(
              indicator.color,
              AppColors.primary(isDark),
            );

            expect(
              indicator.backgroundColor,
              AppColors.secondarySurface(isDark),
            );
          } else {
            final indicator =
                tester.widget<LinearProgressIndicator>(
              find.byType(
                LinearProgressIndicator,
              ),
            );

            expect(
              indicator.color,
              AppColors.primary(isDark),
            );

            expect(
              indicator.backgroundColor,
              AppColors.secondarySurface(isDark),
            );
          }

          final message = tester.widget<Text>(
            find.text('Data simulasi.'),
          );

          final percentage = tester.widget<Text>(
            find.text('50%'),
          );

          expect(
            message.style?.color,
            AppColors.secondaryText(isDark),
          );

          expect(
            percentage.style?.color,
            AppColors.primary(isDark),
          );

          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'AppLoadingState supports accessibility labels',
    (WidgetTester tester) async {
      for (final type in AppLoadingType.values) {
        await tester.pumpWidget(
          buildTestApp(
            AppLoadingState(
              title: 'Memproses Dokumen',
              type: type,
              progress: 0.75,
            ),
          ),
        );

        if (type == AppLoadingType.circular) {
          final indicator =
              tester.widget<CircularProgressIndicator>(
            find.byType(
              CircularProgressIndicator,
            ),
          );

          expect(
            indicator.semanticsLabel,
            'Memproses Dokumen',
          );

          expect(
            indicator.semanticsValue,
            '75%',
          );
        } else {
          final indicator =
              tester.widget<LinearProgressIndicator>(
            find.byType(
              LinearProgressIndicator,
            ),
          );

          expect(
            indicator.semanticsLabel,
            'Memproses Dokumen',
          );

          expect(
            indicator.semanticsValue,
            '75%',
          );
        }
      }
    },
  );

  testWidgets(
    'AppLoadingState handles narrow layout',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Center(
            child: SizedBox(
              width: 280,
              child: AppLoadingState(
                title:
                    'Memproses Permohonan Baik Pulih',
                message:
                    'Sila tunggu sementara '
                    'maklumat permohonan '
                    'sedang diproses oleh sistem.',
                type: AppLoadingType.linear,
                progress: 0.85,
              ),
            ),
          ),
        ),
      );

      expect(
        find.text(
          'Memproses Permohonan Baik Pulih',
        ),
        findsOneWidget,
      );

      expect(
        find.text('85%'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
