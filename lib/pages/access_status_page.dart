import 'package:material_ui/material_ui.dart';

import '../core/models/access_profile_result.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_logo.dart';

class AccessStatusPage extends StatelessWidget {
  final AccessProfileResult result;

  final bool runtimeAvailable;

  final bool isProcessing;

  final VoidCallback? onRetry;

  final VoidCallback? onLogout;

  const AccessStatusPage({
    super.key,
    required this.result,
    this.runtimeAvailable = true,
    this.isProcessing = false,
    this.onRetry,
    this.onLogout,
  });

  bool get _isLoading =>
      runtimeAvailable &&
      (result.isIdle || result.isLoading);

  bool get _isUnavailable =>
      !runtimeAvailable ||
      result.status ==
          AccessProfileStatus.failed;

  String get _title {
    if (_isLoading) {
      return 'Menyemak Akses';
    }

    if (_isUnavailable) {
      return 'Akses Tidak Dapat Disahkan';
    }

    if (result.isPendingActivation) {
      return 'Menunggu Pengaktifan';
    }
    return 'Akses Tidak Dibenarkan';
  }

  String get _message {
    if (!runtimeAvailable) {
      return 'Perkhidmatan semakan akses '
          'tidak tersedia. '
          'Sila cuba semula.';
    }

    if (_isLoading) {
      return 'Sila tunggu sementara '
          'profil akses anda disahkan.';
    }

    if (result.isReady) {
      return 'Anda tidak mempunyai '
          'kebenaran untuk mengakses '
          'bahagian ini.';
    }

    return result.message;
  }

  IconData get _statusIcon {
    if (_isLoading) {
      return Icons.shield_outlined;
    }

    if (_isUnavailable) {
      return Icons.error_outline;
    }

    if (result.isPendingActivation) {
      return Icons.access_time;
    }
    return Icons.lock_outline;
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      key: const Key('access_status_page'),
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
                    type: AppLogoType.primary,
                    height: 144,
                  ),

                  const SizedBox(height: 20),

                  AppCard(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .stretch,
                      children: [
                        Icon(
                          _statusIcon,
                          key: const Key(
                            'access_status_icon',
                          ),
                          size: 48,
                          color: AppColors
                              .statusWarning(
                            isDark,
                          ),
                        ),

                        const SizedBox(height: 16),

                        Text(
                          _title,
                          key: const Key(
                            'access_status_title',
                          ),
                          textAlign:
                              TextAlign.center,
                          style: AppTypography
                              .headingMedium(
                            isDark,
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          _message,
                          key: const Key(
                            'access_status_message',
                          ),
                          textAlign:
                              TextAlign.center,
                          style: AppTypography
                              .bodyMedium(
                            isDark,
                          ),
                        ),

                        const SizedBox(height: 20),

                        if (_isLoading) ...[
                          const LinearProgressIndicator(
                            key: Key(
                              'access_status_loading',
                            ),
                          ),

                          const SizedBox(height: 20),
                        ],

                        if (!_isLoading) ...[
                          AppButton(
                            key: const Key(
                              'access_status_retry',
                            ),
                            label: 'Semak Semula',
                            icon: Icons.refresh,
                            onPressed: isProcessing
                                ? null
                                : onRetry,
                          ),

                          const SizedBox(height: 12),
                        ],

                        AppButton(
                          key: const Key(
                            'access_status_logout',
                          ),
                          label: 'Log Keluar',
                          icon: Icons.logout,
                          onPressed: isProcessing
                              ? null
                              : onLogout,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Text(
                    'UPP ONE | V1.0',
                    textAlign: TextAlign.center,
                    style: AppTypography.caption(
                      isDark,
                    ),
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
