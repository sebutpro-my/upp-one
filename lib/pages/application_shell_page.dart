import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models/my_staff_profile.dart';
import '../core/models/app_notification.dart';
import '../core/services/notification_service.dart';
import '../core/services/supabase_service.dart';
import '../core/services/supabase_session_identity_service.dart';
import 'notification_centre_page.dart';
import 'personal_settings_page.dart';
import 'administrative_settings_page.dart';
import '../core/models/user_role.dart';
import '../core/services/my_staff_profile_service.dart';

import '../core/models/app_navigation_item.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/theme/app_theme_scope.dart';
import '../core/responsive/app_breakpoints.dart';
import '../core/responsive/app_responsive.dart';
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
  final Set<String> settingsPermissions;
  final bool Function(String)? allowsSettingsAction;

  static const double desktopBreakpoint = AppBreakpoints.desktop;

  const ApplicationShellPage({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onLogout,
    required this.content,
    this.onToggleTheme,
    this.settingsPermissions = const <String>{},
    this.allowsSettingsAction,
  });

  @override
  State<ApplicationShellPage> createState() => _ApplicationShellPageState();
}

class _ApplicationShellPageState extends State<ApplicationShellPage> with WidgetsBindingObserver {
  final _service = const MyStaffProfileService();
  MyStaffProfile? _identity;
  int _generation = 0;
  final _notifications = const NotificationService();
  late final String? _userId;
  late final String? _sessionId;
  Timer? _notificationTimer;
  int? _unreadCount;
  bool _notificationsOpen = false;
  bool _administrativeSettingsOpen = false;
  bool _summaryBusy = false;
  bool _foreground = true;
  int _summaryGeneration = 0;
  int _notificationViewGeneration = 0;

  bool get _sameSession => _userId != null && _sessionId != null &&
      SupabaseService.client.auth.currentUser?.id == _userId &&
      SupabaseSessionIdentityService.currentSessionId == _sessionId &&
      SupabaseSessionIdentityService.sessionExists == true;

  bool get _canUseNotifications =>
      _sameSession && _canOpen(AppDestination.dashboard);

  bool _allowsSetting(String code) => _sameSession &&
      widget.settingsPermissions.contains(code) &&
      (widget.allowsSettingsAction?.call(code) ?? false);

  bool get _showAdministrativeSettings =>
      _administrativeSettingsOpen && selected == AppDestination.settings &&
      _allowsSetting('dashboard.view') && _allowsSetting('settings.view');

  void _openAdministrativeSettings() {
    if (!_allowsSetting('dashboard.view') || !_allowsSetting('settings.view') ||
        selected != AppDestination.settings || _showNotifications) {
      return;
    }
    setState(() => _administrativeSettingsOpen = true);
  }

  bool get _showNotifications => _notificationsOpen && _canUseNotifications;

  void _invalidateSummary() {
    _summaryGeneration++;
    _unreadCount = null;
  }

  Future<void> _refreshNotificationSummary() async {
    if (!mounted || !_foreground || !_canUseNotifications ||
        _showNotifications || _summaryBusy) {
      return;
    }
    _summaryBusy = true;
    final generation = ++_summaryGeneration;
    try {
      final summary = await _notifications.fetchSummary();
      if (!mounted || generation != _summaryGeneration ||
          !_foreground || !_canUseNotifications || _showNotifications) {
        return;
      }
      setState(() => _unreadCount = summary.unreadCount);
    } catch (_) {
      if (mounted && generation == _summaryGeneration) {
        setState(() => _unreadCount = null);
      }
    } finally {
      _summaryBusy = false;
      if (mounted && generation != _summaryGeneration &&
          _foreground && _canUseNotifications && !_showNotifications) {
        unawaited(_refreshNotificationSummary());
      }
    }
  }

  void _startNotificationTimer() {
    _notificationTimer?.cancel();
    _notificationTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted) return;
      if (!_canUseNotifications) {
        setState(() {
          _notificationsOpen = false;
          _invalidateSummary();
        });
        return;
      }
      unawaited(_refreshNotificationSummary());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _notificationTimer?.cancel();
      setState(_invalidateSummary);
      return;
    }
    // Rebuild to recheck identity and permission on resume.
    setState(() {
      if (!_canUseNotifications) _notificationsOpen = false;
      _notificationViewGeneration++;
      _invalidateSummary();
    });
    _startNotificationTimer();
    unawaited(_refreshNotificationSummary());
  }

  void _toggleNotifications() {
    if (!_canUseNotifications) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _notificationsOpen = !_notificationsOpen;
      _invalidateSummary();
    });
    if (!_notificationsOpen) {
      unawaited(_refreshNotificationSummary());
    }
  }

  void _onNotificationSummary(NotificationSummary? summary) {
    if (!mounted || !_showNotifications || !_foreground) return;
    setState(() {
      _summaryGeneration++;
      _unreadCount = summary?.unreadCount;
    });
  }

  List<AppNavigationItem> get items => widget.items;
  AppDestination get selected => widget.selected;
  ValueChanged<AppDestination> get onSelect => widget.onSelect;
  VoidCallback get onLogout => widget.onLogout;
  VoidCallback? get onToggleTheme => widget.onToggleTheme;
  Widget get content => widget.content;

  @override
  void initState() {
    super.initState();
    _userId = SupabaseService.client.auth.currentUser?.id;
    _sessionId = SupabaseSessionIdentityService.currentSessionId;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    if (_foreground) {
      _startNotificationTimer();
      unawaited(_refreshNotificationSummary());
    }
    unawaited(_loadIdentity());
  }

  @override
  void didUpdateWidget(covariant ApplicationShellPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canUseNotifications) {
      _notificationsOpen = false;
      _invalidateSummary();
    }
    if (!_allowsSetting('settings.view') || oldWidget.selected != widget.selected) {
      _administrativeSettingsOpen = false;
    }
    if (oldWidget.selected != widget.selected) {
      _notificationsOpen = false;
      _invalidateSummary();
      unawaited(_refreshNotificationSummary());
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
    _summaryGeneration++;
    _notificationTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _canOpen(AppDestination destination) => items.any(
        (item) => item.destination == destination && item.available,
      );

  String get _pageTitle {
    if (_showNotifications) return 'Pusat Notifikasi';
    if (_showAdministrativeSettings) return 'Tetapan Pentadbiran';
    if (selected == AppDestination.settings && _canOpen(selected)) {
      return 'Tetapan Peribadi';
    }
    for (final item in items) {
      if (item.destination == selected && item.available) {
        return item.label;
      }
    }
    return 'Akses Tidak Tersedia';
  }

  void _selectDestination(AppDestination destination) {
    if (_canOpen(destination)) {
      if (_notificationsOpen) {
        setState(() {
          _notificationsOpen = false;
          _invalidateSummary();
        });
        unawaited(_refreshNotificationSummary());
      }
      if (_administrativeSettingsOpen) {
        setState(() => _administrativeSettingsOpen = false);
      }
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
    if (selected == AppDestination.settings) {
      if (!_allowsSetting('dashboard.view')) {
        return const SizedBox.shrink();
      }
      final permissions = widget.settingsPermissions;
      if (_showAdministrativeSettings) {
        return AdministrativeSettingsPage(
          permissions: permissions,
          onBack: () {
            if (_allowsSetting('dashboard.view')) {
              setState(() => _administrativeSettingsOpen = false);
            }
          },
          onOpenStaff: _canOpen(AppDestination.staff) && _allowsSetting('accounts.view')
              ? () {
                  if (_allowsSetting('settings.view') && _allowsSetting('accounts.view')) {
                    _selectDestination(AppDestination.staff);
                  }
                }
              : null,
        );
      }
      final themeScope = AppThemeScope.maybeOf(context);
      return PersonalSettingsPage(
        permissions: permissions,
        themeMode: themeScope?.mode,
        appVersion: themeScope?.appVersion,
        onChangeThemeMode: themeScope == null ? null : (mode) {
          if (_allowsSetting('dashboard.view') &&
              selected == AppDestination.settings &&
              !_showNotifications && !_showAdministrativeSettings) {
            themeScope.onChangeMode(mode);
          }
        },
        onToggleTheme: onToggleTheme == null ? null : () {
          if (_allowsSetting('dashboard.view')) {
            onToggleTheme?.call();
          }
        },
        onOpenProfile: _canOpen(AppDestination.profile) ? () {
          if (_allowsSetting('dashboard.view')) {
            _selectDestination(AppDestination.profile);
          }
        } : null,
        onOpenNotifications: _canUseNotifications ? () {
          if (_allowsSetting('dashboard.view') && !_showNotifications) {
            _toggleNotifications();
          }
        } : null,
        onOpenAdministrativeSettings: _allowsSetting('settings.view')
            ? _openAdministrativeSettings : null,
      );
    }
    return KeyedSubtree(key: ValueKey(selected), child: content);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = AppResponsive.showPermanentSidebar(constraints.maxWidth);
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
                          onOpenNotifications: _canUseNotifications
                              ? _toggleNotifications : null,
                          notificationsOpen: _showNotifications,
                          unreadNotificationCount: _canUseNotifications
                              ? _unreadCount : null,
                          onOpenProfile: _canOpen(AppDestination.profile)
                              ? () => _selectDestination(AppDestination.profile)
                              : null,
                          onOpenSettings: _canOpen(AppDestination.settings)
                              ? () => _selectDestination(AppDestination.settings)
                              : null,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          key: const Key('application_shell_content'),
                          child: IndexedStack(
                            index: _showNotifications ? 1 : 0,
                            sizing: StackFit.expand,
                            children: [
                              ExcludeFocus(
                                excluding: _showNotifications,
                                child: TickerMode(
                                  enabled: !_showNotifications,
                                  child: _buildContent(isDark),
                                ),
                              ),
                              if (_showNotifications)
                                NotificationCentrePage(
                                  key: ValueKey('notifications-$_sessionId-$_notificationViewGeneration'),
                                  onSummaryChanged: _onNotificationSummary,
                                )
                              else
                                const SizedBox.shrink(),
                            ],
                          ),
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
