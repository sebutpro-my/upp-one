import 'package:material_ui/material_ui.dart';

import '../../core/models/app_navigation_item.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../app_logo.dart';

class AppSidebar extends StatelessWidget {
  final List<AppNavigationItem> items;
  final AppDestination selected;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onLogout;

  const AppSidebar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onLogout,
  });

  IconData _icon(AppDestination destination) => switch (destination) {
    AppDestination.dashboard => Icons.dashboard_outlined,
    AppDestination.correspondence => Icons.mail_outline,
    AppDestination.documents => Icons.folder_outlined,
    AppDestination.tasks => Icons.assignment_outlined,
    AppDestination.projects => Icons.work_outline,
    AppDestination.finance => Icons.account_balance_wallet_outlined,
    AppDestination.activities => Icons.calendar_today_outlined,
    AppDestination.reports => Icons.bar_chart,
    AppDestination.staff => Icons.people_outline,
    AppDestination.profile => Icons.person_outline,
    AppDestination.settings => Icons.settings_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = Colors.white;
    final muted = Colors.white70;
    return Container(
      key: const Key('app_sidebar'),
      width: 264,
      color: isDark ? AppColors.background(true) : AppColors.navy,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const AppLogo(type: AppLogoType.monogram, height: 48),
                  const SizedBox(height: 8),
                  Text('UPP ONE', style: AppTypography.headingSmall(isDark).copyWith(color: foreground)),
                  Text('UPP JAINJ', style: AppTypography.caption(isDark).copyWith(color: muted)),
                ],
              ),
            ),
            const Divider(color: Colors.white24, height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ListTile(
                        key: ValueKey('nav_${item.destination.name}'),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        selected: item.available && selected == item.destination,
                        selectedTileColor: Colors.white.withValues(alpha: 0.15),
                        enabled: item.available,
                        leading: Icon(_icon(item.destination), color: item.available ? foreground : muted),
                        title: Text(item.label, style: AppTypography.bodySmall(isDark).copyWith(color: item.available ? foreground : muted)),
                        subtitle: item.available ? null : Text('Akan datang', style: AppTypography.caption(isDark).copyWith(color: muted)),
                        onTap: item.available ? () => onSelect(item.destination) : null,
                      ),
                    ),
                ],
              ),
            ),
            const Divider(color: Colors.white24, height: 1),
            ListTile(
              key: const Key('nav_logout'),
              leading: const Icon(Icons.logout, color: Colors.white),
              title: Text('Log Keluar', style: AppTypography.bodyMedium(isDark).copyWith(color: foreground)),
              onTap: onLogout,
            ),
          ],
        ),
      ),
    );
  }
}
