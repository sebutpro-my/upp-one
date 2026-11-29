import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_button.dart';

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

void main() {
  testWidgets(
    'AppButton displays label and icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppButton(
            label: 'Simpan',
            icon: Icons.save,
            onPressed: () {},
          ),
        ),
      );

      expect(find.text('Simpan'), findsOneWidget);
      expect(find.byIcon(Icons.save), findsOneWidget);
      expect(find.byType(ElevatedButton), findsOneWidget);
    },
  );

  testWidgets(
    'AppButton executes callback',
    (WidgetTester tester) async {
      int tapCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppButton(
            label: 'Simpan',
            onPressed: () => tapCount++,
          ),
        ),
      );

      await tester.tap(find.text('Simpan'));
      await tester.pump();

      expect(tapCount, 1);
    },
  );

  testWidgets(
    'AppButton secondary uses outlined button',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppButton(
            label: 'Kembali',
            type: AppButtonType.secondary,
            onPressed: () {},
          ),
        ),
      );

      expect(find.byType(OutlinedButton), findsOneWidget);
    },
  );

  testWidgets(
    'AppButton disabled prevents interaction',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppButton(
            label: 'Tidak Aktif',
            onPressed: null,
          ),
        ),
      );

      final button = tester.widget<ElevatedButton>(
        find.byType(ElevatedButton),
      );

      expect(button.onPressed, isNull);
    },
  );

  testWidgets(
    'AppButton loading prevents repeated action',
    (WidgetTester tester) async {
      int tapCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppButton(
            label: 'Memproses',
            isLoading: true,
            onPressed: () => tapCount++,
          ),
        ),
      );

      expect(
        find.byType(CircularProgressIndicator),
        findsOneWidget,
      );

      expect(
        find.text('Sila tunggu...'),
        findsOneWidget,
      );

      final button = tester.widget<ElevatedButton>(
        find.byType(ElevatedButton),
      );

      expect(button.onPressed, isNull);

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();

      expect(tapCount, 0);

      await tester.pumpWidget(
        const SizedBox.shrink(),
      );
    },
  );

  testWidgets(
    'AppButton primary adapts to both themes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            AppButton(
              label: 'Simpan',
              onPressed: () {},
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );

        expect(
          button.style!.backgroundColor!.resolve({}),
          AppColors.primary(isDark),
        );
      }
    },
  );
}
