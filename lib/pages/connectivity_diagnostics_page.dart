import 'package:material_ui/material_ui.dart';

import '../core/services/supabase_connectivity_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';

class ConnectivityDiagnosticsPage
    extends StatefulWidget {
  final VoidCallback onToggleTheme;

  const ConnectivityDiagnosticsPage({
    super.key,
    required this.onToggleTheme,
  });

  @override
  State<ConnectivityDiagnosticsPage> createState() =>
      _ConnectivityDiagnosticsPageState();
}

class _ConnectivityDiagnosticsPageState
    extends State<ConnectivityDiagnosticsPage> {
  bool _isChecking = false;

  SupabaseConnectivityResult? _result;

  int? _responseTimeMs;

  Future<void> _checkConnection() async {
    if (_isChecking) {
      return;
    }

    setState(() {
      _isChecking = true;
      _result = null;
      _responseTimeMs = null;
    });

    final stopwatch = Stopwatch()..start();

    SupabaseConnectivityResult result;

    try {
      result =
          await SupabaseConnectivityService.check();
    } catch (_) {
      result = const SupabaseConnectivityResult(
        status: SupabaseConnectivityStatus.unknown,
      );
    }

    stopwatch.stop();

    if (!mounted) {
      return;
    }

    setState(() {
      _result = result;
      _responseTimeMs =
          stopwatch.elapsedMilliseconds;
      _isChecking = false;
    });
  }

  Widget _buildInfoRow({
    required String label,
    required String value,
    required bool isDark,
  }) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySmall(
                isDark,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTypography.label(
                isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectionInfo(bool isDark) {
    return AppCard(
      child: Column(
        children: [
          _buildInfoRow(
            label: 'Perkhidmatan',
            value: 'Supabase Auth',
            isDark: isDark,
          ),
          const Divider(),
          _buildInfoRow(
            label: 'Endpoint',
            value: '/auth/v1/health',
            isDark: isDark,
          ),
          const Divider(),
          _buildInfoRow(
            label: 'Kaedah',
            value: 'HTTPS GET',
            isDark: isDark,
          ),
          const Divider(),
          _buildInfoRow(
            label: 'Timeout',
            value: '10 saat',
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildResult(bool isDark) {
    if (_isChecking) {
      return AppCard(
        child: Column(
          children: [
            CircularProgressIndicator(
              color: AppColors.primary(isDark),
            ),
            const SizedBox(height: 16),
            Text(
              'Menguji sambungan...',
              style:
                  AppTypography.label(isDark),
            ),
          ],
        ),
      );
    }

    final result = _result;

    if (result == null) {
      return AppCard(
        child: Column(
          children: [
            Icon(
              Icons.wifi_outlined,
              size: 48,
              color: AppColors.primary(isDark),
            ),
            const SizedBox(height: 12),
            Text(
              'Belum Diuji',
              style: AppTypography
                  .headingSmall(isDark),
            ),
            const SizedBox(height: 8),
            Text(
              'Tekan Uji Sambungan untuk '
              'memulakan pengujian.',
              textAlign: TextAlign.center,
              style: AppTypography
                  .bodySmall(isDark),
            ),
          ],
        ),
      );
    }

    final color = result.isConnected
        ? AppColors.statusSuccess(isDark)
        : AppColors.statusError(isDark);

    return AppCard(
      child: Column(
        children: [
          Icon(
            result.isConnected
                ? Icons.check_circle_outline
                : Icons.error_outline,
            size: 56,
            color: color,
          ),

          const SizedBox(height: 16),

          Text(
            result.isConnected
                ? 'Sambungan Berjaya'
                : 'Sambungan Gagal',
            textAlign: TextAlign.center,
            style: AppTypography
                .headingSmall(isDark)
                .copyWith(color: color),
          ),

          const SizedBox(height: 8),

          Text(
            result.message,
            textAlign: TextAlign.center,
            style: AppTypography
                .bodyMedium(isDark),
          ),

          const SizedBox(height: 16),

          const Divider(),

          _buildInfoRow(
            label: 'Status',
            value: result.status.name,
            isDark: isDark,
          ),

          _buildInfoRow(
            label: 'HTTP Status',
            value:
                result.statusCode?.toString() ??
                    '-',
            isDark: isDark,
          ),

          _buildInfoRow(
            label: 'Masa respons',
            value: _responseTimeMs == null
                ? '-'
                : '$_responseTimeMs ms',
            isDark: isDark,
          ),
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
                    'Connectivity Diagnostics',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .headingLarge(isDark),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Pengujian sambungan sebenar '
                    'Supabase',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .bodyMedium(isDark),
                  ),

                  const SizedBox(height: 24),

                  _buildConnectionInfo(isDark),

                  const SizedBox(height: 16),

                  _buildResult(isDark),

                  const SizedBox(height: 24),

                  AppButton(
                    key: const Key(
                      'connectivity_test_button',
                    ),
                    label: 'Uji Sambungan',
                    icon: Icons.wifi,
                    isLoading: _isChecking,
                    onPressed: _isChecking
                        ? null
                        : _checkConnection,
                  ),

                  const SizedBox(height: 12),

                  AppButton(
                    label: 'Tukar Tema',
                    icon: isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    onPressed:
                        widget.onToggleTheme,
                  ),

                  const SizedBox(height: 24),

                  const Divider(),

                  const SizedBox(height: 12),

                  Text(
                    'UPP ONE | V1.0',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .caption(isDark),
                  ),

                  const SizedBox(height: 6),

                  Text(
                    'Mod pengujian sementara. '
                    'Tiada data pengguna diakses.',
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
