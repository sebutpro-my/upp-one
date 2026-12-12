import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models/my_staff_profile.dart';
import '../core/models/user_role.dart';
import '../core/services/my_staff_profile_service.dart';

import '../core/models/app_navigation_item.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/navigation/app_header.dart';
import '../widgets/navigation/app_sidebar.dart';
import '../widgets/navigation/app_mobile_navigation.dart';

class ApplicationShellPage extends StatefulWidget {
  final List<AppNavigationItem> items;
  final AppDestination selected;
  final ValueChanged<AppDestination> onSelect;
  final VoidCallback onLogout;
  final VoidCallback? onToggleTheme;
  final Widget content;

  static const double desktopBreakpoint = 1024;

  const ApplicationShellPage({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onLogout,
    required this.content,
    this.onToggleTheme,
  });

  @override
  State<ApplicationShellPage> createState() => _ApplicationShellPageState();
}

class _ApplicationShellPageState extends State<ApplicationShellPage> {
  final _service = const MyStaffProfileService();
  MyStaffProfile? _identity;
  int _generation = 0;

  List<AppNavigationItem> get items => widget.items;
  AppDestination get selected => widget.selected;
  ValueChanged<AppDestination> get onSelect => widget.onSelect;
  VoidCallback get onLogout => widget.onLogout;
  VoidCallback? get onToggleTheme => widget.onToggleTheme;
  Widget get content => widget.content;

  @override
  void initState() {
    super.initState();
    unawaited(_loadIdentity());
  }

  @override
  void didUpdateWidget(covariant ApplicationShellPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _identity = null;
      unawaited(_loadIdentity());
    }
  }

  Future<void> _loadIdentity() async {
    final generation = ++_generation;
    try {
      final profile = await _service.fetchProfile();
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() => _identity = profile.isActive ? profile : null);
    } catch (_) {
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() => _identity = null);
    }
  }

  String get _displayName {
    final profile = _identity;
    final display = profile?.displayName?.trim();
    if (display != null && display.isNotEmpty) {
      return display;
    }
    final fullName = profile?.fullName?.trim();
    if (fullName != null && fullName.isNotEmpty) {
      return fullName;
    }
    return 'Pengguna UPP ONE';
  }

  String? get _roleLabel {
    final profile = _identity;
    if (profile == null || profile.roles.isEmpty) {
      return null;
    }
    return profile.roles.map((code) => UserRole.fromCode(code)?.label ?? code).join(' · ');
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  bool _canOpen(AppDestination destination) => items.any(
        (item) => item.destination == destination && item.available,
      );

  String get _pageTitle {
    for (final item in items) {
      if (item.destination == selected && item.available) {
        return item.label;
      }
    }
    return 'Akses Tidak Tersedia';
  }

  void _selectDestination(AppDestination destination) {
    if (_canOpen(destination)) {
      onSelect(destination);
    }
  }

  Widget _buildSidebar() => AppSidebar(
        items: items,
        selected: selected,
        onSelect: _selectDestination,
        onLogout: onLogout,
      );

  Widget _buildContent(bool isDark) {
    if (!_canOpen(selected)) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 48,
                  color: AppColors.statusWarning(isDark)),
              const SizedBox(height: 16),
              Text('Akses Tidak Tersedia',
                  textAlign: TextAlign.center,
                  style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 8),
              Text('Halaman ini tidak tersedia atau tidak dibenarkan.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMedium(isDark)),
              const SizedBox(height: 16),
              if (_canOpen(AppDestination.dashboard))
                TextButton(
                  onPressed: () => _selectDestination(AppDestination.dashboard),
                  child: const Text('Kembali ke Dashboard'),
                ),
            ],
          ),
        ),
      );
    }
    return KeyedSubtree(key: ValueKey(selected), child: content);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= ApplicationShellPage.desktopBreakpoint;
        return Scaffold(
          key: const Key('application_shell'),
          backgroundColor: AppColors.background(isDark),
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isDesktop) _buildSidebar(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Builder(
                        builder: (context) => AppHeader(
                          pageTitle: _pageTitle,
                          displayName: _displayName,
                          roleLabel: _roleLabel,
                          onLogout: onLogout,
                          onOpenMenu: isDesktop
                              ? null
                              : () => Scaffold.of(context).openDrawer(),
                          onToggleTheme: onToggleTheme,
                          onOpenProfile: _canOpen(AppDestination.profile)
                              ? () => _selectDestination(AppDestination.profile)
                              : null,
                          showSettings: items.any((item) =>
                              item.destination == AppDestination.settings),
                        ),
                      ),
                      Expanded(
                        child: Container(
                          key: const Key('application_shell_content'),
                          child: _buildContent(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: isDesktop
              ? null
              : Builder(
                  builder: (context) => AppMobileNavigation(
                    items: items,
                    selected: selected,
                    onSelect: _selectDestination,
                    onOpenMenu: () => Scaffold.of(context).openDrawer(),
                  ),
                ),
          drawer: isDesktop
              ? null
              : Drawer(
                  width: 264,
                  child: Builder(
                    builder: (drawerContext) => AppSidebar(
                      items: items,
                      selected: selected,
                      onSelect: (destination) {
                        Scaffold.of(drawerContext).closeDrawer();
                        _selectDestination(destination);
                      },
                      onLogout: () {
                        Scaffold.of(drawerContext).closeDrawer();
                        onLogout();
                      },
                    ),
                  ),
                ),
        );
      },
    );
  }
}
