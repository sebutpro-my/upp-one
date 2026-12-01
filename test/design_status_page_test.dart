import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/design_status_page.dart';
import 'package:upp_one/pages/design_system_page.dart';
import 'package:upp_one/widgets/status_preview.dart';
import 'package:upp_one/widgets/app_status_badge.dart';
import 'package:upp_one/widgets/app_priority_badge.dart';
import 'package:upp_one/widgets/app_alert.dart';
import 'package:upp_one/widgets/app_notification_card.dart';
import 'package:upp_one/widgets/app_empty_state.dart';
import 'package:upp_one/widgets/app_loading_state.dart';
import 'package:upp_one/widgets/app_error_state.dart';

Widget buildTestApp(
  Widget page, {
  bool isDark = false,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: isDark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: page,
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

Future<void> openStatusPage(
  WidgetTester tester,
) async {
  await tapVisible(
    tester,
    find.text('Status dan Notifikasi'),
  );
}

void main() {
  testWidgets(
    'DesignStatusPage displays page heading',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Status dan Notifikasi'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Status dan Notifikasi UPP ONE',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage reuses StatusPreview',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      expect(
        find.byType(StatusPreview),
        findsOneWidget,
      );

      expect(
        find.text(
          'Pengujian Status dan Notifikasi',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays seven sections',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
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
    'DesignStatusPage displays record status badges',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      final badges =
          tester.widgetList<AppStatusBadge>(
        find.byType(AppStatusBadge),
      );

      final labels = badges
          .map((badge) => badge.label)
          .toSet();

      expect(
        labels,
        containsAll([
          'Draf',
          'Dalam Proses',
          'Menunggu Kelulusan',
          'Selesai',
          'Ditolak',
          'Baharu',
          'Diluluskan',
          'Dalam Tindakan',
        ]),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays priority levels',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      final badges =
          tester.widgetList<AppPriorityBadge>(
        find.byType(AppPriorityBadge),
      );

      final priorities = badges
          .map((badge) => badge.priority)
          .toSet();

      expect(
        priorities,
        containsAll([
          AppPriorityLevel.low,
          AppPriorityLevel.medium,
          AppPriorityLevel.high,
          AppPriorityLevel.critical,
        ]),
      );

      expect(
        find.byType(AppPriorityBadge),
        findsNWidgets(6),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays four alert types',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      final alerts =
          tester.widgetList<AppAlert>(
        find.byType(AppAlert),
      );

      final types = alerts
          .map((alert) => alert.type)
          .toSet();

      expect(
        types,
        containsAll([
          AppAlertType.info,
          AppAlertType.success,
          AppAlertType.warning,
          AppAlertType.error,
        ]),
      );

      expect(
        find.byType(AppAlert),
        findsNWidgets(4),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays notification cards',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      expect(
        find.byType(AppNotificationCard),
        findsNWidgets(3),
      );

      final cards =
          tester.widgetList<AppNotificationCard>(
        find.byType(AppNotificationCard),
      ).toList();

      expect(
        cards.where((card) => !card.isRead).length,
        2,
      );

      expect(
        cards.where((card) => card.isRead).length,
        1,
      );

      expect(
        find.text('Surat Baharu Diterima'),
        findsOneWidget,
      );

      expect(
        find.text('Aduan Kecemasan'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays empty states',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      expect(
        find.byType(AppEmptyState),
        findsNWidgets(2),
      );

      expect(
        find.text('Tiada Rekod Projek'),
        findsOneWidget,
      );

      expect(
        find.text('Tiada Hasil Carian'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays loading states',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      final loadingStates =
          tester.widgetList<AppLoadingState>(
        find.byType(AppLoadingState),
      ).toList();

      expect(loadingStates.length, 3);

      expect(
        loadingStates
            .map((state) => state.progress),
        containsAll([
          0.65,
          0.75,
          null,
        ]),
      );

      expect(
        find.text('Memuatkan Rekod'),
        findsOneWidget,
      );

      expect(
        find.text('Memproses Dokumen'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays error states',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      final errorStates =
          tester.widgetList<AppErrorState>(
        find.byType(AppErrorState),
      ).toList();

      expect(errorStates.length, 3);

      expect(
        errorStates
            .map((state) => state.type),
        containsAll([
          AppErrorType.network,
          AppErrorType.permission,
          AppErrorType.notFound,
        ]),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage dismisses system alert',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      final closeButton = find.byTooltip(
        'Tutup makluman',
      );

      await tapVisible(
        tester,
        closeButton,
      );

      expect(
        find.text('Makluman Sistem'),
        findsNothing,
      );

      expect(
        find.byType(AppAlert),
        findsNWidgets(3),
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage marks notification as read',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      final notification =
          find.byWidgetPredicate(
        (widget) =>
            widget is AppNotificationCard &&
            widget.title ==
                'Surat Baharu Diterima',
      );

      final markAsRead = find.descendant(
        of: notification,
        matching: find.text(
          'Tandakan telah dibaca',
        ),
      );

      await tapVisible(
        tester,
        markAsRead,
      );

      final card =
          tester.widget<AppNotificationCard>(
        notification,
      );

      expect(card.isRead, isTrue);

      expect(markAsRead, findsNothing);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage resets preview state',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      await tapVisible(
        tester,
        find.byTooltip('Tutup makluman'),
      );

      expect(
        find.byType(AppAlert),
        findsNWidgets(3),
      );

      await tapVisible(
        tester,
        find.text(
          'Tetapkan Semula Pengujian',
        ),
      );

      expect(
        find.byType(AppAlert),
        findsNWidgets(4),
      );

      expect(
        find.text('Makluman Sistem'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Paparan pengujian telah ditetapkan semula.',
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage supports Light Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Tema Aktif'),
        findsOneWidget,
      );

      expect(
        find.text('Light Mode'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.light_mode_outlined),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage supports Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Dark Mode'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.dark_mode_outlined),
        findsOneWidget,
      );

      expect(
        find.text('Light Mode'),
        findsNothing,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage displays usage guidelines',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      expect(
        find.text(
          'Panduan Penggunaan Status dan Notifikasi',
        ),
        findsOneWidget,
      );

      const componentNames = [
        'AppStatusBadge',
        'AppPriorityBadge',
        'AppAlert',
        'AppNotificationCard',
        'AppEmptyState',
        'AppLoadingState',
        'AppErrorState',
      ];

      for (final name in componentNames) {
        expect(
          find.textContaining(
            'Gunakan $name',
          ),
          findsOneWidget,
        );
      }

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage handles narrow mobile layout',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(
        const Size(320, 568),
      );

      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        buildTestApp(
          const DesignStatusPage(),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final guidelines = find.text(
        'Panduan Penggunaan Status dan Notifikasi',
      );

      await tester.ensureVisible(guidelines);
      await tester.pumpAndSettle();

      expect(
        guidelines.hitTestable(),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignSystemPage opens status page',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openStatusPage(tester);

      expect(
        find.byType(DesignStatusPage),
        findsOneWidget,
      );

      expect(
        find.byType(StatusPreview),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DesignStatusPage returns to Design System',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
        ),
      );

      await tester.pumpAndSettle();

      await openStatusPage(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(
        find.byType(DesignStatusPage),
        findsNothing,
      );

      expect(
        find.byType(DesignSystemPage),
        findsOneWidget,
      );

      expect(
        find.text('Kategori Komponen'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Status navigation inherits Dark Mode',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const DesignSystemPage(),
          isDark: true,
        ),
      );

      await tester.pumpAndSettle();

      await openStatusPage(tester);

      final context = tester.element(
        find.byType(DesignStatusPage),
      );

      expect(
        Theme.of(context).brightness,
        Brightness.dark,
      );

      expect(
        find.text('Dark Mode'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
