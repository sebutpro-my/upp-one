import 'package:material_ui/material_ui.dart';

import '../core/models/supabase_startup_result.dart';
import '../core/controllers/supabase_startup_controller.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import 'app_startup_page.dart';

class StartupDiagnosticsPage
    extends StatelessWidget {
  final VoidCallback onToggleTheme;

  const StartupDiagnosticsPage({
    super.key,
    required this.onToggleTheme,
  });

  void _openSimulation(
    BuildContext context,
    SupabaseStartupError error,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) {
          return _StartupSimulationPage(
            error: error,
            onToggleTheme: onToggleTheme,
          );
        },
      ),
    );
  }

  Widget _buildOption({
    required BuildContext context,
    required String title,
    required String description,
    required IconData icon,
    required SupabaseStartupError error,
  }) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return AppCard(
      onTap: () =>
          _openSimulation(context, error),
      child: Row(
        children: [
          Icon(
            icon,
            size: 28,
            color: AppColors.primary(isDark),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography
                      .label(isDark),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: AppTypography
                      .bodySmall(isDark),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      backgroundColor:
          AppColors.background(isDark),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 460,
            ),
            child: SingleChildScrollView(
              padding:
                  const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  const AppLogo(
                    height: 100,
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'Startup Diagnostics',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .headingLarge(isDark),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Mod pengujian sementara',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .bodyMedium(isDark),
                  ),

                  const SizedBox(height: 24),

                  _buildOption(
                    context: context,
                    title: 'Initialization Timeout',
                    description:
                        'Simulasi had masa menunggu',
                    icon: Icons.access_time_outlined,
                    error:
                        SupabaseStartupError.timeout,
                  ),

                  const SizedBox(height: 12),

                  _buildOption(
                    context: context,
                    title: 'Invalid Configuration',
                    description:
                        'Simulasi konfigurasi tidak sah',
                    icon: Icons.settings_outlined,
                    error: SupabaseStartupError
                        .invalidConfiguration,
                  ),

                  const SizedBox(height: 12),

                  _buildOption(
                    context: context,
                    title: 'Initialization Failed',
                    description:
                        'Simulasi kegagalan SDK',
                    icon: Icons.error_outline,
                    error: SupabaseStartupError
                        .initializationFailed,
                  ),

                  const SizedBox(height: 12),

                  _buildOption(
                    context: context,
                    title: 'Unknown Error',
                    description:
                        'Simulasi ralat tidak dijangka',
                    icon: Icons.help_outline,
                    error:
                        SupabaseStartupError.unknown,
                  ),

                  const SizedBox(height: 24),

                  AppButton(
                    label: 'Tukar Tema',
                    icon: isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    onPressed: onToggleTheme,
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'Tiada sambungan '
                    'Supabase sebenar.',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .caption(isDark),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StartupSimulationPage
    extends StatefulWidget {
  final SupabaseStartupError error;
  final VoidCallback onToggleTheme;

  const _StartupSimulationPage({
    required this.error,
    required this.onToggleTheme,
  });

  @override
  State<_StartupSimulationPage> createState() =>
      _StartupSimulationPageState();
}

class _StartupSimulationPageState
    extends State<_StartupSimulationPage> {
  late final SupabaseStartupController
      _controller;

  int _simulationAttempts = 0;

  @override
  void initState() {
    super.initState();

    _controller = SupabaseStartupController(
      initializer: _simulateInitialization,
    );

    _controller.start();
  }

  Future<SupabaseStartupResult>
      _simulateInitialization() async {
    _simulationAttempts++;

    if (_simulationAttempts == 1) {
      return SupabaseStartupResult.failed(
        error: widget.error,
      );
    }

    await Future<void>.delayed(
      const Duration(seconds: 2),
    );

    return const SupabaseStartupResult.ready();
  }

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Simulasi Startup',
        ),
        actions: [
          IconButton(
            tooltip: 'Tukar Tema',
            onPressed: widget.onToggleTheme,
            icon: const Icon(
              Icons.brightness_6_outlined,
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, child) {
          return AppStartupPage(
            isThemeReady: true,
            startupResult: _controller.result,
            onRetry: _controller.canRetry
                ? _controller.retry
                : null,
            isRetrying:
                _controller.isInitializing,
            onToggleTheme:
                widget.onToggleTheme,
          );
        },
      ),
    );
  }
}
