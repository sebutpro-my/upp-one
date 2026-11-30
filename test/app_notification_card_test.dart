import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_notification_card.dart';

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

Finder unreadIndicator() {
  return find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        widget.properties.label == 'Belum dibaca',
  );
}

void main() {
  testWidgets(
    'AppNotificationCard displays notification content',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppNotificationCard(
            title: 'Surat Baharu Diterima',
            message: 'Anda telah ditetapkan sebagai PIC.',
            timeLabel: '5 minit lalu',
            type: AppNotificationType.letter,
          ),
        ),
      );

      expect(
        find.text('Surat Baharu Diterima'),
        findsOneWidget,
      );

      expect(
        find.text(
          'Anda telah ditetapkan sebagai PIC.',
        ),
        findsOneWidget,
      );

      expect(
        find.text('5 minit lalu'),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.mail_outline),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppNotificationCard supports all eight types',
    (WidgetTester tester) async {
      const icons = [
        Icons.notifications_outlined,
        Icons.mail_outline,
        Icons.folder_outlined,
        Icons.assignment_outlined,
        Icons.fact_check_outlined,
        Icons.warning_amber_rounded,
        Icons.error_outline,
        Icons.check_circle_outline,
      ];

      for (
        int i = 0;
        i < AppNotificationType.values.length;
        i++
      ) {
        await tester.pumpWidget(
          buildTestApp(
            AppNotificationCard(
              title: 'Notifikasi Ujian',
              message: 'Data simulasi.',
              timeLabel: 'Baru sahaja',
              type: AppNotificationType.values[i],
            ),
          ),
        );

        expect(
          find.byIcon(icons[i]),
          findsOneWidget,
        );

        expect(
          find.text('Notifikasi Ujian'),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'AppNotificationCard supports custom icon',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppNotificationCard(
            title: 'Notifikasi Ujian',
            message: 'Data simulasi.',
            timeLabel: 'Baru sahaja',
            type: AppNotificationType.letter,
            icon: Icons.star_outline,
          ),
        ),
      );

      expect(
        find.byIcon(Icons.star_outline),
        findsOneWidget,
      );

      expect(
        find.byIcon(Icons.mail_outline),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppNotificationCard displays unread indicator',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppNotificationCard(
            title: 'Surat Baharu',
            message: 'Data simulasi.',
            timeLabel: '5 minit lalu',
            isRead: false,
          ),
        ),
      );

      expect(
        unreadIndicator(),
        findsOneWidget,
      );

      final title = tester.widget<Text>(
        find.text('Surat Baharu'),
      );

      expect(
        title.style?.fontWeight,
        FontWeight.w700,
      );
    },
  );

  testWidgets(
    'AppNotificationCard displays read state',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppNotificationCard(
            title: 'Surat Dibaca',
            message: 'Data simulasi.',
            timeLabel: 'Semalam',
            isRead: true,
          ),
        ),
      );

      expect(
        unreadIndicator(),
        findsNothing,
      );

      final title = tester.widget<Text>(
        find.text('Surat Dibaca'),
      );

      expect(
        title.style?.fontWeight,
        FontWeight.w500,
      );
    },
  );

  testWidgets(
    'AppNotificationCard tap executes callback',
    (WidgetTester tester) async {
      int callbackCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppNotificationCard(
            title: 'Surat Baharu',
            message: 'Data simulasi.',
            timeLabel: '5 minit lalu',
            onTap: () {
              callbackCount++;
            },
          ),
        ),
      );

      await tester.tap(
        find.text('Surat Baharu'),
      );

      await tester.pumpAndSettle();

      expect(callbackCount, 1);
    },
  );

  testWidgets(
    'AppNotificationCard can be marked as read',
    (WidgetTester tester) async {
      bool isRead = false;
      int callbackCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          StatefulBuilder(
            builder: (context, setState) {
              return AppNotificationCard(
                title: 'Aduan Kecemasan',
                message: 'Data simulasi.',
                timeLabel: '1 jam lalu',
                isRead: isRead,
                type: AppNotificationType.emergency,
                onMarkAsRead: () {
                  setState(() {
                    isRead = true;
                    callbackCount++;
                  });
                },
              );
            },
          ),
        ),
      );

      expect(
        find.text('Tandakan telah dibaca'),
        findsOneWidget,
      );

      await tester.tap(
        find.text('Tandakan telah dibaca'),
      );

      await tester.pumpAndSettle();

      expect(isRead, isTrue);
      expect(callbackCount, 1);

      expect(
        unreadIndicator(),
        findsNothing,
      );

      expect(
        find.text('Tandakan telah dibaca'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppNotificationCard hides read action without callback',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppNotificationCard(
            title: 'Notifikasi Ujian',
            message: 'Data simulasi.',
            timeLabel: 'Baru sahaja',
            isRead: false,
          ),
        ),
      );

      expect(
        find.text('Tandakan telah dibaca'),
        findsNothing,
      );

      expect(
        unreadIndicator(),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppNotificationCard hides action when already read',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          AppNotificationCard(
            title: 'Notifikasi Dibaca',
            message: 'Data simulasi.',
            timeLabel: 'Semalam',
            isRead: true,
            onMarkAsRead: () {},
          ),
        ),
      );

      expect(
        find.text('Tandakan telah dibaca'),
        findsNothing,
      );

      expect(
        unreadIndicator(),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppNotificationCard separates tap and read callbacks',
    (WidgetTester tester) async {
      int tapCount = 0;
      int readCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppNotificationCard(
            title: 'Surat Baharu',
            message: 'Data simulasi.',
            timeLabel: '5 minit lalu',
            onTap: () {
              tapCount++;
            },
            onMarkAsRead: () {
              readCount++;
            },
          ),
        ),
      );

      await tester.tap(
        find.text('Tandakan telah dibaca'),
      );

      await tester.pumpAndSettle();

      expect(readCount, 1);
      expect(tapCount, 0);

      await tester.tap(
        find.text('Surat Baharu'),
      );

      await tester.pumpAndSettle();

      expect(readCount, 1);
      expect(tapCount, 1);
    },
  );

  testWidgets(
    'AppNotificationCard uses correct notification colors',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        final colors = <AppNotificationType, Color>{
          AppNotificationType.general:
              AppColors.primary(isDark),
          AppNotificationType.letter:
              AppColors.statusInfo(isDark),
          AppNotificationType.project:
              AppColors.statusInfo(isDark),
          AppNotificationType.task:
              AppColors.statusInfo(isDark),
          AppNotificationType.approval:
              AppColors.statusSuccess(isDark),
          AppNotificationType.warning:
              AppColors.statusWarning(isDark),
          AppNotificationType.emergency:
              AppColors.statusError(isDark),
          AppNotificationType.success:
              AppColors.statusSuccess(isDark),
        };

        for (final entry in colors.entries) {
          await tester.pumpWidget(
            buildTestApp(
              AppNotificationCard(
                title: 'Notifikasi Ujian',
                message: 'Data simulasi.',
                timeLabel: 'Baru sahaja',
                type: entry.key,
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          final icon = tester.widget<Icon>(
            find.descendant(
              of: find.byType(AppNotificationCard),
              matching: find.byType(Icon),
            ),
          );

          expect(icon.color, entry.value);

          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'AppNotificationCard uses correct read background colors',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        for (final isRead in [false, true]) {
          await tester.pumpWidget(
            buildTestApp(
              AppNotificationCard(
                title: 'Notifikasi Ujian',
                message: 'Data simulasi.',
                timeLabel: 'Baru sahaja',
                isRead: isRead,
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          final material = tester.widget<Material>(
            find.descendant(
              of: find.byType(AppNotificationCard),
              matching: find.byType(Material),
            ).first,
          );

          expect(
            material.color,
            isRead
                ? AppColors.surface(isDark)
                : AppColors.secondarySurface(isDark),
          );

          final title = tester.widget<Text>(
            find.text('Notifikasi Ujian'),
          );

          expect(
            title.style?.color,
            AppColors.primaryText(isDark),
          );

          expect(tester.takeException(), isNull);
        }
      }
    },
  );

  testWidgets(
    'AppNotificationCard handles narrow layout',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          Center(
            child: SizedBox(
              width: 280,
              child: AppNotificationCard(
                title: 'Peringatan Tempoh Kontrak',
                message:
                    'Projek di bawah seliaan anda '
                    'akan mencapai tarikh siap '
                    'kontrak dalam masa terdekat.',
                timeLabel: '30 minit lalu',
                type: AppNotificationType.warning,
                onTap: () {},
                onMarkAsRead: () {},
              ),
            ),
          ),
        ),
      );

      expect(
        find.text('Peringatan Tempoh Kontrak'),
        findsOneWidget,
      );

      expect(
        find.text('Tandakan telah dibaca'),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
    },
  );
}
