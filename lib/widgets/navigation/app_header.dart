import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

enum _UserMenuAction { profile, logout }

class AppHeader extends StatelessWidget {
  final String pageTitle;
  final String displayName;
  final String? roleLabel;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onOpenProfile;
  final VoidCallback onLogout;
  final bool showSettings;

  const AppHeader({
    super.key,
    required this.pageTitle,
    required this.displayName,
    required this.onLogout,
    this.roleLabel,
    this.onOpenMenu,
    this.onToggleTheme,
    this.onOpenProfile,
    this.showSettings = false,
  });

  String get _initials {
    final parts = displayName.trim().split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return 'UP';
    final first = String.fromCharCode(parts.first.runes.first);
    if (parts.length == 1) return first.toUpperCase();
    return (first + String.fromCharCode(parts.last.runes.first))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('application_shell_header'),
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.navy,
        border: Border(bottom: BorderSide(color: AppColors.border(isDark))),
      ),
      child: Row(
        children: [
          if (onOpenMenu != null)
            IconButton(
              key: const Key('shell_open_menu'),
              tooltip: 'Buka menu',
              onPressed: onOpenMenu,
              icon: const Icon(Icons.menu, color: Colors.white),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('UPP ONE', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppTypography.headingSmall(isDark)
                      .copyWith(color: Colors.white)),
                Text(pageTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall(isDark)
                      .copyWith(color: Colors.white70)),
              ],
            ),
          ),
          if (onToggleTheme != null)
            IconButton(
              key: const Key('shell_theme_toggle'),
              tooltip: isDark ? 'Tukar kepada Light Mode' : 'Tukar kepada Dark Mode',
              onPressed: onToggleTheme,
              icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  color: AppColors.gold),
            ),
          PopupMenuButton<_UserMenuAction>(
            key: const Key('shell_user_menu'),
            tooltip: 'Menu pengguna',
            onSelected: (action) {
              switch (action) {
                case _UserMenuAction.profile:
                  onOpenProfile?.call();
                  break;
                case _UserMenuAction.logout:
                  onLogout();
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<_UserMenuAction>(
                enabled: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: AppTypography.label(isDark)),
                    if (roleLabel != null)
                      Text(roleLabel!, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: AppTypography.caption(isDark)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              if (onOpenProfile != null)
                const PopupMenuItem<_UserMenuAction>(
                  value: _UserMenuAction.profile,
                  child: Text('Profil Saya'),
                ),
              if (showSettings)
                const PopupMenuItem<_UserMenuAction>(
                  enabled: false,
                  child: Text('Tetapan — Akan datang'),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem<_UserMenuAction>(
                value: _UserMenuAction.logout,
                child: Text('Log Keluar'),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.gold,
                child: Text(_initials,
                  style: const TextStyle(color: AppColors.navy,
                    fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
