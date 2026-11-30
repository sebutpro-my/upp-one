import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_button.dart';
import 'package:upp_one/widgets/app_error_state.dart';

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
    'AppErrorState displays default error',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppErrorState(),
        ),
      );

      expect(
        find.text('Ralat Berlaku'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Sesuatu yang tidak dijangka berlaku. '
          'Sila cuba semula.',
        ),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.error_outline),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppErrorState supports all six error types',
    (WidgetTester tester) async {
      const titles = [
        'Ralat Berlaku',
        'Sambungan Terputus',
        'Ralat Pelayan',
        'Akses Tidak Dibenarkan',
        'Rekod Tidak Dijumpai',
        'Masa Sambungan Tamat',
      ];

      const icons = [
        Icons.error_outline,
        Icons.wifi_off,
        Icons.dns_outlined,
        Icons.lock_outline,
        Icons.search_off,
        Icons.access_time,
      ];

      for (
        int i = 0;
        i < AppErrorType.values.length;
        i++
      ) {
        await tester.pumpWidget(
          buildTestApp(
            AppErrorState(
              type: AppErrorType.values[i],
            ),
          ),
        );

        expect(
          find.text(titles[i]),
          findsOneWidget,
        );

        expect(
          find.byIcon(icons[i]),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppErrorState displays default error messages',
    (WidgetTester tester) async {
      const messages = [
        'Sesuatu yang tidak dijangka berlaku. '
            'Sila cuba semula.',

        'Maklumat tidak dapat dimuatkan. '
            'Sila semak sambungan internet anda '
            'dan cuba semula.',

        'Pelayan tidak dapat memproses '
            'permintaan anda buat masa ini. '
            'Sila cuba semula kemudian.',

        'Anda tidak mempunyai kebenaran '
            'untuk mengakses maklumat ini. '
            'Sila hubungi pentadbir sistem.',

        'Rekod yang dicari tidak dapat '
            'dijumpai atau mungkin telah dipadam.',

        'Permintaan mengambil masa '
            'terlalu lama. Sila cuba semula.',
      ];

      for (
        int i = 0;
        i < AppErrorType.values.length;
        i++
      ) {
        await tester.pumpWidget(
          buildTestApp(
            AppErrorState(
              type: AppErrorType.values[i],
            ),
          ),
        );

        expect(
          find.text(messages[i]),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets(
    'AppErrorState supports custom title and message',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppErrorState(
            type: AppErrorType.network,
            title: 'Gagal Memuatkan Surat',
            message:
                'Sila semak sambungan internet.',
          ),
        ),
      );

      expect(
        find.text('Gagal Memuatkan Surat'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Sila semak sambungan internet.',
        ),
        findsOneWidget,
      );

      expect(
        find.text('Sambungan Terputus'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppErrorState supports custom icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppErrorState(
            type: AppErrorType.network,
            icon: Icons.cloud_off,
          ),
        ),
      );

      expect(
        find.byIcon(Icons.cloud_off),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.wifi_off),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppErrorState hides actions by default',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppErrorState(),
        ),
      );

      expect(
        find.byType(AppButton),
        findsNothing,
      );

      expect(
        find.byType(TextButton),
        findsNothing,
      );

      expect(
        find.text('Cuba Semula'),
        findsNothing,
      );

      expect(
        find.text('Kembali'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppErrorState retry executes callback',
    (WidgetTester tester) async {
      int retryCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppErrorState(
            type: AppErrorType.network,
            onRetry: () {
              retryCount++;
            },
          ),
        ),
      );

      expect(
        find.text('Cuba Semula'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.refresh),
        findsOneWidget,
      );

      await tester.tap(
        find.text('Cuba Semula'),
      );

      await tester.pumpAndSettle();

      expect(retryCount, 1);

      expect(
        find.text('Kembali'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppErrorState back executes callback',
    (WidgetTester tester) async {
      int backCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppErrorState(
            onBack: () {
              backCount++;
            },
          ),
        ),
      );

      expect(
        find.text('Kembali'),
        findsOneWidget,
      );

      await tester.tap(
        find.text('Kembali'),
      );

      await tester.pumpAndSettle();

      expect(backCount, 1);

      expect(
        find.text('Cuba Semula'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppErrorState separates retry and back callbacks',
    (WidgetTester tester) async {
      int retryCount = 0;
      int backCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppErrorState(
            type: AppErrorType.server,
            onRetry: () {
              retryCount++;
            },
            onBack: () {
              backCount++;
            },
          ),
        ),
      );

      await tester.tap(
        find.text('Cuba Semula'),
      );

      await tester.pumpAndSettle();

      expect(retryCount, 1);
      expect(backCount, 0);

      await tester.tap(
        find.text('Kembali'),
      );

      await tester.pumpAndSettle();

      expect(retryCount, 1);
      expect(backCount, 1);
    },
  );

  testWidgets(
    'AppErrorState supports custom action labels',
    (WidgetTester tester) async {
      int retryCount = 0;
      int backCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppErrorState(
            retryLabel: 'Muat Semula',
            backLabel: 'Ke Dashboard',
            onRetry: () {
              retryCount++;
            },
            onBack: () {
              backCount++;
            },
          ),
        ),
      );

      expect(
        find.text('Muat Semula'),
        findsOneWidget,
      );

      expect(
        find.text('Ke Dashboard'),
        findsOneWidget,
      );

      expect(
        find.text('Cuba Semula'),
        findsNothing,
      );

      expect(
        find.text('Kembali'),
        findsNothing,
      );

      await tester.tap(
        find.text('Muat Semula'),
      );

      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Ke Dashboard'),
      );

      await tester.pumpAndSettle();

      expect(retryCount, 1);
      expect(backCount, 1);
    },
  );

  testWidgets(
    'AppErrorState supports compact mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const Column(
            children: [
              AppErrorState(
                key: Key('standard_error'),
                type: AppErrorType.network,
              ),
              AppErrorState(
                key: Key('compact_error'),
                type: AppErrorType.network,
                compact: true,
              ),
            ],
          ),
        ),
      );

      final standardFinder = find.byKey(
        const Key('standard_error'),
      );

      final compactFinder = find.byKey(
        const Key('compact_error'),
      );

      expect(
        tester.getSize(compactFinder).height,
        lessThan(
          tester.getSize(standardFinder).height,
        ),
      );

      final standardIcon = tester.widget<Icon>(
        find.descendant(
          of: standardFinder,
          matching: find.byIcon(Icons.wifi_off),
        ),
      );

      final compactIcon = tester.widget<Icon>(
        find.descendant(
          of: compactFinder,
          matching: find.byIcon(Icons.wifi_off),
        ),
      );

      expect(standardIcon.size, 40);
      expect(compactIcon.size, 28);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppErrorState uses correct theme colors',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            AppErrorState(
              type: AppErrorType.network,
              title: 'Ralat Ujian',
              message: 'Data simulasi.',
              onBack: () {},
            ),
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final icon = tester.widget<Icon>(
          find.byIcon(Icons.wifi_off),
        );

        final title = tester.widget<Text>(
          find.text('Ralat Ujian'),
        );

        final message = tester.widget<Text>(
          find.text('Data simulasi.'),
        );

        final backLabel = tester.widget<Text>(
          find.text('Kembali'),
        );

        expect(
          icon.color,
          AppColors.statusError(isDark),
        );

        expect(
          title.style?.color,
          AppColors.primaryText(isDark),
        );

        expect(
          message.style?.color,
          AppColors.secondaryText(isDark),
        );

        expect(
          backLabel.style?.color,
          AppColors.primary(isDark),
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppErrorState handles narrow layout',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Center(
            child: SizedBox(
              width: 280,
              child: AppErrorState(
                type: AppErrorType.timeout,
                title:
                    'Gagal Memuatkan Rekod Projek',
                message:
                    'Permintaan mengambil masa '
                    'terlalu lama. Sila semak '
                    'sambungan internet anda '
                    'dan cuba semula.',
                onRetry: () {},
                onBack: () {},
              ),
            ),
          ),
        ),
      );

      expect(
        find.text(
          'Gagal Memuatkan Rekod Projek',
        ),
        findsOneWidget,
      );

      expect(
        find.text('Cuba Semula'),
        findsOneWidget,
      );

      expect(
        find.text('Kembali'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
