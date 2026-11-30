import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_button.dart';
import 'package:upp_one/widgets/app_empty_state.dart';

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
    'AppEmptyState displays title and message',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppEmptyState(
            title: 'Tiada Rekod Projek',
            message:
                'Belum terdapat projek didaftarkan.',
          ),
        ),
      );

      expect(
        find.text('Tiada Rekod Projek'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Belum terdapat projek didaftarkan.',
        ),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.inbox_outlined),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppEmptyState supports custom icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppEmptyState(
            title: 'Tiada Hasil Carian',
            message: 'Gunakan kata kunci lain.',
            icon: Icons.search,
          ),
        ),
      );

      expect(
        find.byIcon(Icons.search),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.inbox_outlined),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppEmptyState hides action by default',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppEmptyState(
            title: 'Tiada Rekod',
            message: 'Belum ada maklumat.',
          ),
        ),
      );

      expect(
        find.byType(AppButton),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppEmptyState action executes callback',
    (WidgetTester tester) async {
      int callbackCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppEmptyState(
            title: 'Tiada Rekod Projek',
            message:
                'Belum terdapat projek didaftarkan.',
            actionLabel: 'Daftar Projek',
            actionIcon: Icons.add,
            onAction: () {
              callbackCount++;
            },
          ),
        ),
      );

      expect(
        find.byType(AppButton),
        findsOneWidget,
      );

      expect(
        find.text('Daftar Projek'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.add),
        findsOneWidget,
      );

      await tester.tap(
        find.text('Daftar Projek'),
      );

      await tester.pumpAndSettle();

      expect(callbackCount, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppEmptyState hides action without callback',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppEmptyState(
            title: 'Tiada Rekod',
            message: 'Belum ada maklumat.',
            actionLabel: 'Tambah Rekod',
          ),
        ),
      );

      expect(
        find.byType(AppButton),
        findsNothing,
      );

      expect(
        find.text('Tambah Rekod'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppEmptyState hides action with empty label',
    (WidgetTester tester) async {
      for (final label in <String?>[
        null,
        '',
        '   ',
      ]) {
        await tester.pumpWidget(
          buildTestApp(
            AppEmptyState(
              title: 'Tiada Rekod',
              message: 'Belum ada maklumat.',
              actionLabel: label,
              onAction: () {},
            ),
          ),
        );

        expect(
          find.byType(AppButton),
          findsNothing,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppEmptyState supports compact mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Column(
            children: [
              AppEmptyState(
                key: Key('standard_empty_state'),
                title: 'Tiada Rekod',
                message: 'Data simulasi.',
              ),
              AppEmptyState(
                key: Key('compact_empty_state'),
                title: 'Tiada Rekod',
                message: 'Data simulasi.',
                compact: true,
              ),
            ],
          ),
        ),
      );

      final standardFinder = find.byKey(
        const Key('standard_empty_state'),
      );

      final compactFinder = find.byKey(
        const Key('compact_empty_state'),
      );

      final standardSize =
          tester.getSize(standardFinder);

      final compactSize =
          tester.getSize(compactFinder);

      expect(
        compactSize.height,
        lessThan(standardSize.height),
      );

      final standardIcon = tester.widget<Icon>(
        find.descendant(
          of: standardFinder,
          matching: find.byIcon(
            Icons.inbox_outlined,
          ),
        ),
      );

      final compactIcon = tester.widget<Icon>(
        find.descendant(
          of: compactFinder,
          matching: find.byIcon(
            Icons.inbox_outlined,
          ),
        ),
      );

      expect(standardIcon.size, 40);
      expect(compactIcon.size, 28);
    },
  );

  testWidgets(
    'AppEmptyState uses correct theme colors',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            const AppEmptyState(
              title: 'Tiada Rekod',
              message: 'Belum ada maklumat.',
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final icon = tester.widget<Icon>(
          find.byIcon(Icons.inbox_outlined),
        );

        final title = tester.widget<Text>(
          find.text('Tiada Rekod'),
        );

        final message = tester.widget<Text>(
          find.text('Belum ada maklumat.'),
        );

        expect(
          icon.color,
          AppColors.primary(isDark),
        );

        expect(
          title.style?.color,
          AppColors.primaryText(isDark),
        );

        expect(
          message.style?.color,
          AppColors.secondaryText(isDark),
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppEmptyState supports action without icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppEmptyState(
            title: 'Tiada Rekod',
            message: 'Belum ada maklumat.',
            actionLabel: 'Tambah Rekod',
            onAction: () {},
          ),
        ),
      );

      final button = tester.widget<AppButton>(
        find.byType(AppButton),
      );

      expect(
        button.label,
        'Tambah Rekod',
      );

      expect(button.icon, isNull);
      expect(button.fullWidth, isFalse);

      expect(
        find.text('Tambah Rekod'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppEmptyState handles narrow layout',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Center(
            child: SizedBox(
              width: 280,
              child: AppEmptyState(
                title:
                    'Tiada Rekod Permohonan Baik Pulih',
                message:
                    'Belum terdapat sebarang '
                    'permohonan baik pulih '
                    'yang didaftarkan '
                    'dalam sistem.',
                icon: Icons.folder_open,
                actionLabel: 'Daftar Permohonan',
                actionIcon: Icons.add,
                onAction: () {},
              ),
            ),
          ),
        ),
      );

      expect(
        find.text(
          'Tiada Rekod Permohonan Baik Pulih',
        ),
        findsOneWidget,
      );

      expect(
        find.text('Daftar Permohonan'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
