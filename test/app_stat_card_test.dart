import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/theme/app_colors.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/app_card.dart';
import 'package:upp_one/widgets/app_stat_card.dart';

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
        child: SizedBox(
          width: 240,
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'AppStatCard displays title value and subtitle',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppStatCard(
            title: 'Surat Masuk',
            value: '24',
            subtitle: '5 belum tindakan',
            icon: Icons.mail_outline,
          ),
        ),
      );

      expect(find.text('Surat Masuk'), findsOneWidget);
      expect(find.text('24'), findsOneWidget);
      expect(
        find.text('5 belum tindakan'),
        findsOneWidget,
      );
      expect(
        find.byIcon(Icons.mail_outline),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'AppStatCard supports optional subtitle',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppStatCard(
            title: 'Projek Aktif',
            value: '12',
            icon: Icons.construction,
          ),
        ),
      );

      expect(find.text('Projek Aktif'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      final card = tester.widget<AppStatCard>(
        find.byType(AppStatCard),
      );

      expect(card.subtitle, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppStatCard interactive executes callback',
    (WidgetTester tester) async {
      int tapCount = 0;

      await tester.pumpWidget(
        buildTestApp(
          AppStatCard(
            title: 'Surat Masuk',
            value: '24',
            icon: Icons.mail_outline,
            onTap: () => tapCount++,
          ),
        ),
      );

      expect(
        find.byIcon(Icons.chevron_right),
        findsOneWidget,
      );

      await tester.tap(find.text('Surat Masuk'));
      await tester.pumpAndSettle();

      expect(tapCount, 1);
    },
  );

  testWidgets(
    'AppStatCard static has no interactive surface',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppStatCard(
            title: 'Surat Keluar',
            value: '18',
            icon: Icons.send,
          ),
        ),
      );

      expect(
        find.byIcon(Icons.chevron_right),
        findsNothing,
      );

      expect(
        find.byType(InkWell),
        findsNothing,
      );
    },
  );

  testWidgets(
    'AppStatCard integrates reusable AppCard',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildTestApp(
          const AppStatCard(
            title: 'Aduan',
            value: '7',
            icon: Icons.warning_amber,
          ),
        ),
      );

      expect(find.byType(AppStatCard), findsOneWidget);
      expect(find.byType(AppCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AppStatCard adapts all tones to both themes',
    (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        final colors = <AppStatCardTone, Color>{
          AppStatCardTone.neutral:
              AppColors.primary(isDark),
          AppStatCardTone.success:
              AppColors.statusSuccess(isDark),
          AppStatCardTone.warning:
              AppColors.statusWarning(isDark),
          AppStatCardTone.danger:
              AppColors.statusError(isDark),
          AppStatCardTone.info:
              AppColors.statusInfo(isDark),
        };

        for (final entry in colors.entries) {
          await tester.pumpWidget(
            buildTestApp(
              AppStatCard(
                title: 'Statistik UPP',
                value: '10',
                subtitle: 'Status pengujian',
                icon: Icons.info_outline,
                tone: entry.key,
              ),
              isDark: isDark,
            ),
          );

          await tester.pumpAndSettle();

          final icon = tester.widget<Icon>(
            find.byIcon(Icons.info_outline),
          );

          final subtitle = tester.widget<Text>(
            find.text('Status pengujian'),
          );

          expect(icon.color, entry.value);
          expect(subtitle.style!.color, entry.value);
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
