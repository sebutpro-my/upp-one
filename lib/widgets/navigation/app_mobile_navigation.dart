import 'package:material_ui/material_ui.dart';

import '../../core/models/app_navigation_item.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

class AppMobileNavigation extends StatelessWidget {
  final List<AppNavigationItem> items;
  final AppDestination selected;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onOpenMenu;

  const AppMobileNavigation({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onOpenMenu,
  });

  Widget _button({
    required bool isDark,
    required String id,
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback? onTap,
  }) {
    final color = active
        ? AppColors.primary(isDark)
        : AppColors.secondaryText(isDark);
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        enabled: onTap != null,
        child: Tooltip(
          message: onTap == null ? '$label - Akan datang' : label,
          child: InkWell(
            key: ValueKey('mobile_nav_$id'),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 24, color: color),
                  const SizedBox(height: 4),
                  Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTypography.caption(isDark).copyWith(
                      color: color,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  if (onTap == null)
                    Text('Akan datang',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.caption(isDark).copyWith(color: color),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const shortcuts = [
      (AppDestination.dashboard, 'Utama', Icons.dashboard_outlined),
      (AppDestination.correspondence, 'Surat', Icons.mail_outline),
      (AppDestination.tasks, 'Tugasan', Icons.assignment_outlined),
    ];
    final buttons = <Widget>[];
    for (final shortcut in shortcuts) {
      for (final item in items) {
        if (item.destination != shortcut.$1) continue;
        buttons.add(_button(
          isDark: isDark,
          id: item.destination.name,
          label: shortcut.$2,
          icon: shortcut.$3,
          active: item.available && selected == item.destination,
          onTap: item.available ? () => onSelect(item.destination) : null,
        ));
        break;
      }
    }
    buttons.add(_button(
      isDark: isDark,
      id: 'menu',
      label: 'Menu',
      icon: Icons.menu,
      active: false,
      onTap: onOpenMenu,
    ));
    return Material(
      key: const Key('app_mobile_navigation'),
      color: AppColors.surface(isDark),
      child: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.border(isDark))),
          ),
          child: Row(children: buttons),
        ),
      ),
    );
  }
}
