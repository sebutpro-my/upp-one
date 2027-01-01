
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_colors.dart';
import 'core/theme/app_typography.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_theme_storage.dart';
import 'core/theme/app_theme_scope.dart';
import 'core/models/supabase_startup_result.dart';
import 'core/controllers/supabase_startup_controller.dart';
import 'core/services/supabase_service.dart';
import 'widgets/app_logo.dart';
import 'widgets/app_update_gate.dart';
import 'widgets/component_preview.dart';
import 'widgets/form_preview.dart';
import 'widgets/status_preview.dart';
import 'widgets/test_site_banner.dart';
import 'pages/design_system_page.dart';
import 'pages/app_startup_page.dart';

// Keep the fallback aligned with pubspec.yaml. Release builds may override it
// with --dart-define=UPP_ONE_APP_VERSION=<version+build>.
const String _appVersion = String.fromEnvironment(
  'UPP_ONE_APP_VERSION',
  defaultValue: '1.0.0+1',
);

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final enableAppUpdates =
      AppUpdateGate.isSafeUpdateUri(Uri.base);

  SupabaseService.captureStartupUri(Uri.base);

  runApp(
    MyApp(
      showDesignPreview: false,
      enableSupabase: true,
      enableAppUpdates: enableAppUpdates,
    ),
  );
}

class MyApp extends StatefulWidget {
  final bool showDesignPreview;
  final bool enableSupabase;
  final bool enableAppUpdates;

  const MyApp({
    super.key,
    this.showDesignPreview = false,
    this.enableSupabase = false,
    this.enableAppUpdates = false,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  ThemeMode _themeMode = AppThemeStorage.defaultThemeMode;
  bool _hasUserChangedTheme = false;
  bool _isThemeReady = false;
  Future<void> _themeWrite = Future<void>.value();

  late final SupabaseStartupController _startupController;

  bool get _requiresSupabase =>
      widget.enableSupabase && !widget.showDesignPreview;

  @override
  void initState() {
    super.initState();

    _startupController = SupabaseStartupController();
    _startupController.addListener(_onStartupChanged);
    _loadSavedTheme();

    if (_requiresSupabase) {
      _startupController.start();
    }
  }

  void _onStartupChanged() {
    if (!mounted) {
      return;
    }

    setState(() {});
  }

  Future<void> _retrySupabase() async {
    if (!_requiresSupabase || !_startupController.canRetry) {
      return;
    }

    await _startupController.retry();
  }

  Future<void> _loadSavedTheme() async {
    final savedTheme = await AppThemeStorage.loadThemeMode();

    if (!mounted) {
      return;
    }

    setState(() {
      if (!_hasUserChangedTheme) {
        _themeMode = savedTheme;
      }
      _isThemeReady = true;
    });
  }

  Future<void> _changeThemeMode(ThemeMode mode) async {
    if (!mounted) {
      return;
    }
    _hasUserChangedTheme = true;

    if (_themeMode != mode) {
      setState(() {
        _themeMode = mode;
      });
    }

    // Serialize rapid changes so the last selection is the last write.
    final write = _themeWrite.then((_) async {
      await AppThemeStorage.saveThemeMode(mode);
    });
    _themeWrite = write;
    await write;
  }

  Future<void> _toggleTheme() async {
    final isDark = _themeMode == ThemeMode.dark ||
        (_themeMode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
    await _changeThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
  }

  @override
  void dispose() {
    _startupController.removeListener(_onStartupChanged);
    _startupController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SupabaseStartupResult startupResult = _requiresSupabase
        ? _startupController.result
        : const SupabaseStartupResult.ready();

    return MaterialApp(
      title: 'UPP ONE',
      initialRoute: SupabaseService.invitationLaunch ? '/' : null,
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      builder: (context, child) => AppThemeScope(
        mode: _themeMode,
        onChangeMode: _changeThemeMode,
        appVersion: _appVersion,
        child: TestSiteBanner(
          isVisible: isTestSite(Uri.base),
          child: widget.enableAppUpdates && _requiresSupabase
              ? AppUpdateGate(child: child ?? const SizedBox.shrink())
              : child ?? const SizedBox.shrink(),
        ),
      ),
      home: widget.showDesignPreview
          ? Builder(
              builder: (context) => LogoPreviewPage(
                isDarkMode: Theme.of(context).brightness == Brightness.dark,
                onToggleTheme: _toggleTheme,
              ),
            )
          : AppStartupPage(
              isThemeReady: _isThemeReady,
              startupResult: startupResult,
              onRetry: _startupController.canRetry ? _retrySupabase : null,
              isRetrying: _startupController.isInitializing,
              onToggleTheme: _toggleTheme,
              enableAuthenticationFlow: _requiresSupabase,
              enableManagedSessionFlow: _requiresSupabase,
              enableRecoveryFlow: _requiresSupabase,
            ),
    );
  }
}

class LogoPreviewPage extends StatelessWidget {
  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  const LogoPreviewPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  @override
  Widget build(BuildContext context) {
    final Color textColor = AppColors.primaryText(isDarkMode);
    final Color surfaceColor = AppColors.surface(isDarkMode);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text(
          'UPP ONE',
          style: TextStyle(
            fontFamily: AppTypography.headingFont,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('theme_toggle'),
            tooltip: isDarkMode ? 'Light Mode' : 'Dark Mode',
            onPressed: onToggleTheme,
            icon: Icon(
              isDarkMode ? Icons.light_mode : Icons.dark_mode,
              color: AppColors.gold,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Text(
                    'PENGUJIAN IDENTITI VISUAL',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTypography.headingFont,
                      color: textColor,
                      fontSize: 12,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const AppLogo(
                    type: AppLogoType.primary,
                    height: 240,
                    imageKey: Key('main_logo'),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Satu Sistem. Satu Pusat Data.\n'
                    'Satu Pengurusan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isDarkMode ? 'DARK MODE' : 'LIGHT MODE',
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  _buildLogoCard(
                    title: 'Logo Horizontal',
                    logoType: AppLogoType.horizontal,
                    height: 100,
                    surfaceColor: surfaceColor,
                    textColor: textColor,
                  ),
                  const SizedBox(height: 16),
                  _buildLogoCard(
                    title: 'Logo Monogram',
                    logoType: AppLogoType.monogram,
                    height: 120,
                    surfaceColor: surfaceColor,
                    textColor: textColor,
                  ),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 24),
                  Card(
                    color: AppColors.surface(isDarkMode),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: AppColors.border(isDarkMode)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySurface(isDarkMode),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.layers_outlined,
                                  color: AppColors.primary(isDarkMode),
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'UPP ONE Design System',
                                      style: AppTypography.headingSmall(isDarkMode),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Pusat rujukan reka bentuk '
                                      'dan komponen sistem.',
                                      style: AppTypography.bodySmall(isDarkMode),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            key: const Key('open_design_system'),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (context) => const DesignSystemPage(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.layers_outlined),
                            label: const Text('Buka Design System'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                              backgroundColor: AppColors.primary(isDarkMode),
                              foregroundColor: AppColors.onPrimary(isDarkMode),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 24),
                  const ComponentPreview(),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 24),
                  const FormPreview(),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text(
                    'Komponen Status dan Notifikasi',
                    style: AppTypography.headingMedium(isDarkMode),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pengujian tujuh komponen status '
                    'dan keadaan sistem.',
                    style: AppTypography.bodySmall(isDarkMode),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) {
                            return Scaffold(
                              appBar: AppBar(title: const Text('Pengujian Status')),
                              body: SafeArea(
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 600),
                                    child: const SingleChildScrollView(
                                      padding: EdgeInsets.all(24),
                                      child: StatusPreview(),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                    icon: const Icon(Icons.notifications_outlined),
                    label: const Text('Buka Pengujian Status'),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'UPP ONE | Modul 1.2G',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: textColor),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Halaman Pengujian Aset Logo',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: textColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoCard({
    required String title,
    required AppLogoType logoType,
    required double height,
    required Color surfaceColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: AppTypography.headingFont,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 16),
          AppLogo(type: logoType, height: height),
        ],
      ),
    );
  }
}
