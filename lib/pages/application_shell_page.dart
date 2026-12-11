
import 'package:material_ui/material_ui.dart';

import '../core/models/app_navigation_item.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/navigation/app_sidebar.dart';

class ApplicationShellPage extends StatelessWidget {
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

  bool get _canOpenSelected => items.any(
        (item) =>
            item.destination == selected &&
            item.available,
      );

  String get _pageTitle {
    for (final item in items) {
      if (item.destination == selected &&
          item.available) {
        return item.label;
      }
    }

    return 'Akses Tidak Tersedia';
  }

  void _selectDestination(
    AppDestination destination,
  ) {
    final allowed = items.any(
      (item) =>
          item.destination == destination &&
          item.available,
    );

    if (allowed) {
      onSelect(destination);
    }
  }

  Widget _buildSidebar() {
    return AppSidebar(
      items: items,
      selected: selected,
      onSelect: _selectDestination,
      onLogout: onLogout,
    );
  }

  Widget _buildHeader({
    required bool isDark,
    required bool isDesktop,
    required VoidCallback onOpenMenu,
  }) {
    return Container(
      key: const Key('application_shell_header'),
      constraints: const BoxConstraints(
        minHeight: 64,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface(isDark),
        border: Border(
          bottom: BorderSide(
            color: AppColors.border(isDark),
          ),
        ),
      ),
      child: Row(
        children: [
          if (!isDesktop) ...[
            IconButton(
              key: const Key('shell_open_menu'),
              tooltip: 'Buka menu',
              onPressed: onOpenMenu,
              icon: Icon(
                Icons.menu,
                color: AppColors.primaryText(
                  isDark,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              _pageTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.headingSmall(
                isDark,
              ),
            ),
          ),
          if (onToggleTheme != null)
            IconButton(
              key: const Key('shell_theme_toggle'),
              tooltip: isDark
                  ? 'Tukar kepada Light Mode'
                  : 'Tukar kepada Dark Mode',
              onPressed: onToggleTheme,
              icon: Icon(
                isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                color: AppColors.primary(isDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildContent(bool isDark) {
    if (!_canOpenSelected) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lock_outline,
                size: 48,
                color: AppColors.statusWarning(
                  isDark,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Akses Tidak Tersedia',
                textAlign: TextAlign.center,
                style: AppTypography.headingSmall(
                  isDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Halaman ini tidak tersedia '
                'atau tidak dibenarkan.',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium(
                  isDark,
                ),
              ),
              const SizedBox(height: 16),
              if (items.any(
                (item) =>
                    item.destination ==
                        AppDestination.dashboard &&
                    item.available,
              ))
                TextButton(
                  onPressed: () =>
                      _selectDestination(
                    AppDestination.dashboard,
                  ),
                  child: const Text(
                    'Kembali ke Dashboard',
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return KeyedSubtree(
      key: ValueKey(selected),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop =
            constraints.maxWidth >=
                desktopBreakpoint;

        return Scaffold(
          key: const Key('application_shell'),
          backgroundColor:
              AppColors.background(isDark),
          body: SafeArea(
            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                if (isDesktop) _buildSidebar(),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      Builder(
                        builder: (context) {
                          return _buildHeader(
                            isDark: isDark,
                            isDesktop: isDesktop,
                            onOpenMenu: () {
                              Scaffold.of(context)
                                  .openDrawer();
                            },
                          );
                        },
                      ),
                      Expanded(
                        child: Container(
                          key: const Key(
                            'application_shell_content',
                          ),
                          child: _buildContent(
                            isDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          drawer: isDesktop
              ? null
              : Drawer(
                  width: 264,
                  child: Builder(
                    builder: (drawerContext) {
                      return AppSidebar(
                        items: items,
                        selected: selected,
                        onSelect: (destination) {
                          Scaffold.of(drawerContext)
                              .closeDrawer();

                          _selectDestination(
                            destination,
                          );
                        },
                        onLogout: () {
                          Scaffold.of(drawerContext)
                              .closeDrawer();

                          onLogout();
                        },
                      );
                    },
                  ),
                ),
        );
      },
    );
  }
}
