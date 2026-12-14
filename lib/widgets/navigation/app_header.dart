import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

class AppHeader extends StatefulWidget {
  final String pageTitle;
  final String displayName;
  final String? roleLabel;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onOpenProfile;
  final VoidCallback onLogout;
  final bool showSettings;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenNotifications;
  final int? unreadNotificationCount;
  final bool notificationsOpen;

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
    this.onOpenSettings,
    this.onOpenNotifications,
    this.unreadNotificationCount,
    this.notificationsOpen = false,
  });

  @override
  State<AppHeader> createState() => _AppHeaderState();
}

class _AppHeaderState extends State<AppHeader> {
  bool _open = false;

  @override
  void didUpdateWidget(covariant AppHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageTitle != widget.pageTitle ||
        oldWidget.displayName != widget.displayName ||
        oldWidget.roleLabel != widget.roleLabel ||
        oldWidget.showSettings != widget.showSettings ||
        (oldWidget.onOpenSettings == null) != (widget.onOpenSettings == null) ||
        (oldWidget.onOpenProfile == null) != (widget.onOpenProfile == null)) {
      _open = false;
    }
  }

  void _choose(VoidCallback action) {
    setState(() => _open = false);
    action();
  }

  String get _initials {
    final parts = widget.displayName.trim().split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return 'UP';
    final first = String.fromCharCode(parts.first.runes.first);
    if (parts.length == 1) return first.toUpperCase();
    return (first + String.fromCharCode(parts.last.runes.first)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const Key('application_shell_header'),
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: AppColors.navy,
          child: Row(children: [
            if (widget.onOpenMenu != null)
              IconButton(key: const Key('shell_open_menu'), tooltip: 'Buka menu',
                onPressed: () => _choose(widget.onOpenMenu!),
                icon: const Icon(Icons.menu, color: Colors.white)),
            Expanded(child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('UPP ONE', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppTypography.headingSmall(isDark).copyWith(color: Colors.white)),
                Text(widget.pageTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall(isDark).copyWith(color: Colors.white70)),
              ],
            )),
            if (widget.onOpenNotifications != null)
              IconButton(
                key: const Key('shell_notifications'),
                tooltip: widget.notificationsOpen
                    ? 'Kembali ke halaman asal'
                    : widget.unreadNotificationCount == null
                        ? 'Notifikasi — bilangan belum tersedia'
                        : 'Notifikasi — ${widget.unreadNotificationCount} belum dibaca',
                onPressed: () => _choose(widget.onOpenNotifications!),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(widget.notificationsOpen
                        ? Icons.notifications_active
                        : Icons.notifications_none,
                        color: AppColors.gold),
                    if ((widget.unreadNotificationCount ?? 0) > 0)
                      Positioned(
                        top: -6,
                        right: -8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.gold,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            widget.unreadNotificationCount! > 99
                                ? '99+'
                                : '${widget.unreadNotificationCount}',
                            style: const TextStyle(color: AppColors.navy,
                                fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            if (widget.onToggleTheme != null)
              IconButton(key: const Key('shell_theme_toggle'),
                tooltip: isDark ? 'Tukar kepada Light Mode' : 'Tukar kepada Dark Mode',
                onPressed: widget.onToggleTheme,
                icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  color: AppColors.gold)),
            IconButton(key: const Key('shell_user_menu'),
              tooltip: _open ? 'Tutup menu pengguna' : 'Menu pengguna',
              onPressed: () => setState(() => _open = !_open),
              icon: CircleAvatar(radius: 18, backgroundColor: AppColors.gold,
                child: Text(_initials, style: const TextStyle(color: AppColors.navy,
                  fontWeight: FontWeight.w700)))),
          ]),
        ),
        if (_open)
          Align(alignment: Alignment.centerRight,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 280, maxHeight: 180),
              child: Material(color: AppColors.surface(isDark),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(8), children: [
                  ListTile(title: Text(widget.displayName),
                    subtitle: widget.roleLabel == null ? null : Text(widget.roleLabel!)),
                  if (widget.onOpenProfile != null)
                    ListTile(leading: const Icon(Icons.person_outline), title: const Text('Profil Saya'),
                      onTap: () => _choose(widget.onOpenProfile!)),
                  if (widget.onOpenSettings != null)
                    ListTile(leading: const Icon(Icons.settings_outlined),
                      title: const Text('Tetapan'),
                      onTap: () => _choose(widget.onOpenSettings!))
                  else if (widget.showSettings)
                    const ListTile(enabled: false, leading: Icon(Icons.settings_outlined),
                      title: Text('Tetapan — Akan datang')),
                  ListTile(leading: const Icon(Icons.logout), title: const Text('Log Keluar'),
                    onTap: () => _choose(widget.onLogout)),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}
