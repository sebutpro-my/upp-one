import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_dropdown.dart';

const districtItems = <DropdownMenuItem<String>>[
  DropdownMenuItem(
    value: 'Johor Bahru',
    child: Text('Johor Bahru'),
  ),
  DropdownMenuItem(
    value: 'Batu Pahat',
    child: Text('Batu Pahat'),
  ),
  DropdownMenuItem(
    value: 'Muar',
    child: Text('Muar'),
  ),
];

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
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: child,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'AppDropdown displays label hint and icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDropdown<String>(
            label: 'Daerah',
            hint: 'Pilih daerah',
            prefixIcon: Icons.location_on_outlined,
            items: districtItems,
            onChanged: (_) {},
          ),
        ),
      );

      expect(find.text('Daerah'), findsOneWidget);

      expect(
        find.text('Pilih daerah'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.location_on_outlined),
        findsOneWidget,
      );

      expect(
        find.byType(DropdownButtonFormField<String>),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppDropdown supports initial value',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDropdown<String>(
            label: 'Daerah',
            initialValue: 'Batu Pahat',
            items: districtItems,
            onChanged: (_) {},
          ),
        ),
      );

      final dropdown =
          tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );

      expect(dropdown.value, 'Batu Pahat');
    },
  );

  testWidgets(
    'AppDropdown selection executes callback',
    (WidgetTester tester) async {
      String? selectedDistrict;

      await tester.pumpWidget(
        buildTestApp(
          AppDropdown<String>(
            label: 'Daerah',
            hint: 'Pilih daerah',
            items: districtItems,
            onChanged: (value) {
              selectedDistrict = value;
            },
          ),
        ),
      );

      await tester.tap(
        find.byType(DropdownButton<String>),
      );

      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Muar').last,
      );

      await tester.pumpAndSettle();

      expect(selectedDistrict, 'Muar');

      final dropdown =
          tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );

      expect(dropdown.value, 'Muar');
    },
  );

  testWidgets(
    'AppDropdown validates required selection',
    (WidgetTester tester) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: AppDropdown<String>(
              label: 'Daerah',
              hint: 'Pilih daerah',
              isRequired: true,
              items: districtItems,
              onChanged: (_) {},
            ),
          ),
        ),
      );

      expect(
        formKey.currentState!.validate(),
        isFalse,
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Daerah wajib dipilih.'),
        findsOneWidget,
      );

      await tester.tap(
        find.byType(DropdownButton<String>),
      );

      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Johor Bahru').last,
      );

      await tester.pumpAndSettle();

      expect(
        formKey.currentState!.validate(),
        isTrue,
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Daerah wajib dipilih.'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppDropdown supports custom validation',
    (WidgetTester tester) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: AppDropdown<String>(
              label: 'Daerah',
              initialValue: 'Muar',
              items: districtItems,
              onChanged: (_) {},
              validator: (value) {
                if (value == 'Muar') {
                  return 'Pilihan tidak dibenarkan.';
                }

                return null;
              },
            ),
          ),
        ),
      );

      expect(
        formKey.currentState!.validate(),
        isFalse,
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Pilihan tidak dibenarkan.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppDropdown supports disabled state',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDropdown<String>(
            label: 'Daerah',
            enabled: false,
            items: districtItems,
            onChanged: (_) {},
          ),
        ),
      );

      final dropdown =
          tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );

      expect(dropdown.onChanged, isNull);
    },
  );

  testWidgets(
    'AppDropdown disables empty item list',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDropdown<String>(
            label: 'Sekolah',
            hint: 'Tiada pilihan',
            items: const [],
            onChanged: (_) {},
          ),
        ),
      );

      final dropdown =
          tester.widget<DropdownButton<String>>(
        find.byType(DropdownButton<String>),
      );

      expect(dropdown.onChanged, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppDropdown supports integer values',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDropdown<int>(
            label: 'ID Sekolah',
            initialValue: 2,
            items: const [
              DropdownMenuItem(
                value: 1,
                child: Text('Sekolah A'),
              ),
              DropdownMenuItem(
                value: 2,
                child: Text('Sekolah B'),
              ),
            ],
            onChanged: (_) {},
          ),
        ),
      );

      final dropdown =
          tester.widget<DropdownButton<int>>(
        find.byType(DropdownButton<int>),
      );

      expect(dropdown.value, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppDropdown adapts to both themes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            AppDropdown<String>(
              label: 'Daerah',
              items: districtItems,
              onChanged: (_) {},
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final dropdown =
            tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>),
        );

        expect(
          dropdown.dropdownColor,
          AppColors.surface(isDark),
        );

        final decorator =
            tester.widget<InputDecorator>(
          find.descendant(
            of: find.byType(
              DropdownButtonFormField<String>,
            ),
            matching: find.byType(InputDecorator),
          ),
        );

        expect(
          decorator.decoration.fillColor,
          AppColors.surface(isDark),
        );

        final border =
            decorator.decoration.focusedBorder
                as OutlineInputBorder;

        expect(
          border.borderSide.color,
          AppColors.primary(isDark),
        );

        expect(tester.takeException(), isNull);
      }
    },
  );
}
