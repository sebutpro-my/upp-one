import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/main.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/status_preview.dart';
import 'package:upp_one/widgets/app_status_badge.dart';
import 'package:upp_one/widgets/app_priority_badge.dart';
import 'package:upp_one/widgets/app_alert.dart';
import 'package:upp_one/widgets/app_notification_card.dart';
import 'package:upp_one/widgets/app_empty_state.dart';
import 'package:upp_one/widgets/app_loading_state.dart';
import 'package:upp_one/widgets/app_error_state.dart';

Widget buildTestApp({
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: const Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: StatusPreview(),
        ),
      ),
    ),
  );
}

Finder notificationCard(String title) {
  return find.ancestor(
    of: find.text(title),
    matching: find.byType(AppNotificationCard),
  );
}

Finder alertCard(String title) {
  return find.ancestor(
    of: find.text(title),
    matching: find.byType(AppAlert),
  );
}

Finder unreadIndicator(Finder card) {
  return find.descendant(
    of: card,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label ==
              'Belum dibaca',
    ),
  );
}

Future<void> tapVisible(
  WidgetTester tester,
  Finder finder,
) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'StatusPreview displays all seven sections',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Pengujian Status dan Notifikasi',
        ),
        findsOneWidget,
      );

      const sections = [
        '01 — Status Rekod',
        '02 — Tahap Keutamaan',
        '03 — Makluman Sistem',
        '04 — Notifikasi',
        '05 — Keadaan Kosong',
        '06 — Paparan Loading',
        '07 — Paparan Ralat',
      ];

      for (final section in sections) {
        expect(
          find.text(section),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StatusPreview displays all components',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      expect(
        find.byType(AppStatusBadge),
        findsNWidgets(14),
      );

      expect(
        find.byType(AppPriorityBadge),
        findsNWidgets(6),
      );

      expect(
        find.byType(AppAlert),
        findsNWidgets(4),
      );

      expect(
        find.byType(AppNotificationCard),
        findsNWidgets(3),
      );

      expect(
        find.byType(AppEmptyState),
        findsNWidgets(2),
      );

      expect(
        find.byType(AppLoadingState),
        findsNWidgets(3),
      );

      expect(
        find.byType(AppErrorState),
        findsNWidgets(3),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StatusPreview dismisses information alert',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      final dismissButton = find.descendant(
        of: alertCard('Makluman Sistem'),
        matching: find.byTooltip(
          'Tutup makluman',
        ),
      );

      await tapVisible(
        tester,
        dismissButton,
      );

      expect(
        find.text('Makluman Sistem'),
        findsNothing,
      );

      expect(
        find.byType(AppAlert),
        findsNWidgets(3),
      );
    },
  );

  testWidgets(
    'StatusPreview executes alert action',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tapVisible(
        tester,
        find.text('Lihat Projek'),
      );

      expect(
        find.text(
          'Ujian tindakan makluman berjaya.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview executes alert retry action',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      final retryButton = find.descendant(
        of: alertCard('Ralat Penyimpanan'),
        matching: find.text('Cuba Semula'),
      );

      await tapVisible(
        tester,
        retryButton,
      );

      expect(
        find.text(
          'Ujian cuba semula makluman berjaya.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview displays initial read states',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Surat Baharu Diterima',
          ),
        ),
        findsOneWidget,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Aduan Kecemasan',
          ),
        ),
        findsOneWidget,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Dokumen Diluluskan',
          ),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'StatusPreview opens letter notification',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tapVisible(
        tester,
        find.text('Surat Baharu Diterima'),
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Surat Baharu Diterima',
          ),
        ),
        findsNothing,
      );

      expect(
        find.text(
          'Ujian buka notifikasi surat berjaya.',
        ),
        findsOneWidget,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Aduan Kecemasan',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview marks emergency as read',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      final card = notificationCard(
        'Aduan Kecemasan',
      );

      final readButton = find.descendant(
        of: card,
        matching: find.text(
          'Tandakan telah dibaca',
        ),
      );

      await tapVisible(
        tester,
        readButton,
      );

      expect(
        unreadIndicator(card),
        findsNothing,
      );

      expect(
        readButton,
        findsNothing,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Surat Baharu Diterima',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview executes empty state action',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tapVisible(
        tester,
        find.text('Daftar Projek'),
      );

      expect(
        find.text(
          'Ujian tindakan rekod kosong berjaya.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview displays loading examples',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('65%'),
        findsOneWidget,
      );

      expect(
        find.text('75%'),
        findsOneWidget,
      );

      expect(
        find.text('Sila Tunggu'),
        findsOneWidget,
      );

      expect(
        find.byType(CircularProgressIndicator),
        findsNWidgets(2),
      );

      expect(
        find.byType(LinearProgressIndicator),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StatusPreview executes error retry action',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      final retryButton = find.descendant(
        of: find.byType(AppErrorState),
        matching: find.text('Cuba Semula'),
      );

      await tapVisible(
        tester,
        retryButton,
      );

      expect(
        find.text('Ujian cuba semula berjaya.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview executes error back action',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      final backButton = find.descendant(
        of: find.byType(AppErrorState),
        matching: find.text('Kembali'),
      );

      await tapVisible(
        tester,
        backButton,
      );

      expect(
        find.text(
          'Ujian tindakan kembali berjaya.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview resets all preview states',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(),
      );

      await tapVisible(
        tester,
        find.descendant(
          of: alertCard('Makluman Sistem'),
          matching: find.byTooltip(
            'Tutup makluman',
          ),
        ),
      );

      await tapVisible(
        tester,
        find.text('Surat Baharu Diterima'),
      );

      await tapVisible(
        tester,
        find.descendant(
          of: notificationCard(
            'Aduan Kecemasan',
          ),
          matching: find.text(
            'Tandakan telah dibaca',
          ),
        ),
      );

      expect(
        find.text('Makluman Sistem'),
        findsNothing,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Surat Baharu Diterima',
          ),
        ),
        findsNothing,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Aduan Kecemasan',
          ),
        ),
        findsNothing,
      );

      await tapVisible(
        tester,
        find.text(
          'Tetapkan Semula Pengujian',
        ),
      );

      expect(
        find.text('Makluman Sistem'),
        findsOneWidget,
      );

      expect(
        find.byType(AppAlert),
        findsNWidgets(4),
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Surat Baharu Diterima',
          ),
        ),
        findsOneWidget,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Aduan Kecemasan',
          ),
        ),
        findsOneWidget,
      );

      expect(
        unreadIndicator(
          notificationCard(
            'Dokumen Diluluskan',
          ),
        ),
        findsNothing,
      );

      expect(
        find.text(
          'Paparan pengujian telah '
          'ditetapkan semula.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'StatusPreview adapts to both themes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildTestApp(
            isDark: isDark,
          ),
        );

        await tester.pumpAndSettle();

        final context = tester.element(
          find.byType(StatusPreview),
        );

        expect(
          Theme.of(context).brightness,
          isDark
              ? Brightness.dark
              : Brightness.light,
        );

        expect(
          find.byType(AppAlert),
          findsNWidgets(4),
        );

        expect(
          find.byType(AppNotificationCard),
          findsNWidgets(3),
        );

        expect(
          find.byType(AppErrorState),
          findsNWidgets(3),
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'StatusPreview handles mobile screen layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(390, 844),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      await tester.ensureVisible(
        find.text(
          'Tetapkan Semula Pengujian',
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Tetapkan Semula Pengujian',
        ).hitTestable(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'UPP ONE opens and closes status preview',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MyApp(showDesignPreview: true),
      );

      await tester.pumpAndSettle();

      final openButton = find.text(
        'Buka Pengujian Status',
      );

      expect(openButton, findsOneWidget);

      await tapVisible(
        tester,
        openButton,
      );

      expect(
        find.byType(StatusPreview),
        findsOneWidget,
      );

      expect(
        find.text('Pengujian Status'),
        findsOneWidget,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byType(StatusPreview),
        findsNothing,
      );

      expect(
        openButton,
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
