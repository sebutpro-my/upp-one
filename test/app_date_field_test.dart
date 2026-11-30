import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/core/utils/app_validators.dart';
import 'package:upp_one/widgets/app_date_field.dart';
import 'package:upp_one/widgets/app_text_field.dart';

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
  test('AppDateField formats date correctly', () {
    expect(
      AppDateField.formatDate(
        DateTime(2026, 1, 5),
      ),
      '05/01/2026',
    );

    expect(
      AppDateField.formatDate(
        DateTime(2026, 11, 30),
      ),
      '30/11/2026',
    );

    expect(
      AppDateField.formatDate(
        DateTime(2028, 2, 29),
      ),
      '29/02/2028',
    );
  });

  testWidgets(
    'AppDateField displays initial date',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: DateTime(2026, 11, 30),
            onChanged: (_) {},
          ),
        ),
      );

      expect(
        find.text('30/11/2026'),
        findsOneWidget,
      );

      expect(
        find.byType(AppTextField),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.calendar_today),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppDateField opens date picker',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: DateTime(2026, 11, 30),
            onChanged: (_) {},
          ),
        ),
      );

      await tester.tap(
        find.byType(TextFormField),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(DatePickerDialog),
        findsOneWidget,
      );

      expect(
        find.text('Pilih Tarikh'),
        findsOneWidget,
      );

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(
        find.byType(DatePickerDialog),
        findsNothing,
      );

      expect(
        find.text('30/11/2026'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppDateField confirms selected date',
    (WidgetTester tester) async {
      DateTime? selectedDate;

      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: DateTime(2026, 11, 30),
            onChanged: (value) {
              selectedDate = value;
            },
          ),
        ),
      );

      await tester.tap(
        find.byType(TextFormField),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(
        selectedDate,
        DateTime(2026, 11, 30),
      );

      expect(
        find.text('30/11/2026'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppDateField clears selected date',
    (WidgetTester tester) async {
      DateTime? selectedDate =
          DateTime(2026, 11, 30);

      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: selectedDate,
            onChanged: (value) {
              selectedDate = value;
            },
          ),
        ),
      );

      await tester.tap(
        find.byTooltip('Kosongkan tarikh'),
      );

      await tester.pumpAndSettle();

      expect(selectedDate, isNull);

      expect(
        find.text('30/11/2026'),
        findsNothing,
      );

      expect(
        find.byTooltip('Kosongkan tarikh'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppDateField supports disabled state',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: DateTime(2026, 11, 30),
            enabled: false,
            onChanged: (_) {},
          ),
        ),
      );

      final field = tester.widget<TextField>(
        find.byType(TextField),
      );

      expect(field.enabled, isFalse);

      expect(
        find.byTooltip('Kosongkan tarikh'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppDateField supports read only input',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            onChanged: (_) {},
          ),
        ),
      );

      final editable =
          tester.widget<EditableText>(
        find.byType(EditableText),
      );

      expect(editable.readOnly, isTrue);
    },
  );

  testWidgets(
    'AppDateField validates required date',
    (WidgetTester tester) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: AppDateField(
              label: 'Tarikh Terima',
              isRequired: true,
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
        find.text('Tarikh Terima wajib diisi.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppDateField supports custom date validation',
    (WidgetTester tester) async {
      final formKey = GlobalKey<FormState>();

      await tester.pumpWidget(
        buildTestApp(
          Form(
            key: formKey,
            child: AppDateField(
              label: 'Tarikh Terima',
              value: DateTime(2027, 1, 1),
              onChanged: (_) {},
              validator: (value) {
                return AppValidators.dateRange(
                  value,
                  lastDate: DateTime(2026, 12, 31),
                );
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
        find.text(
          'Tarikh melebihi tarikh yang dibenarkan.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppDateField respects date picker limits',
    (WidgetTester tester) async {
      final firstDate = DateTime(2026, 1, 1);
      final lastDate = DateTime(2026, 12, 31);

      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: DateTime(2027, 1, 1),
            firstDate: firstDate,
            lastDate: lastDate,
            onChanged: (_) {},
          ),
        ),
      );

      await tester.tap(
        find.byType(TextFormField),
      );

      await tester.pumpAndSettle();

      final dialog =
          tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );

      expect(dialog.firstDate, firstDate);
      expect(dialog.lastDate, lastDate);
      expect(dialog.initialDate, lastDate);

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppDateField supports disabling clear action',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: DateTime(2026, 11, 30),
            allowClear: false,
            onChanged: (_) {},
          ),
        ),
      );

      expect(
        find.text('30/11/2026'),
        findsOneWidget,
      );

      expect(
        find.byTooltip('Kosongkan tarikh'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppDateField survives theme and value changes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            AppDateField(
              label: 'Tarikh Terima',
              value: DateTime(2026, 11, 30),
              onChanged: (_) {},
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        expect(
          find.text('30/11/2026'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }

      await tester.pumpWidget(
        buildTestApp(
          AppDateField(
            label: 'Tarikh Terima',
            value: DateTime(2026, 12, 1),
            onChanged: (_) {},
          ),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('01/12/2026'),
        findsOneWidget,
      );

      expect(
        find.text('30/11/2026'),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
