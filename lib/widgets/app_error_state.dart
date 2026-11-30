import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'app_button.dart';

enum AppErrorType {
  general,
  network,
  server,
  permission,
  notFound,
  timeout,
}

class AppErrorState extends StatelessWidget {
  final AppErrorType type;
  final String? title;
  final String? message;
  final IconData? icon;
  final String retryLabel;
  final VoidCallback? onRetry;
  final String backLabel;
  final VoidCallback? onBack;
  final bool compact;

  const AppErrorState({
    super.key,
    this.type = AppErrorType.general,
    this.title,
    this.message,
    this.icon,
    this.retryLabel = 'Cuba Semula',
    this.onRetry,
    this.backLabel = 'Kembali',
    this.onBack,
    this.compact = false,
  });

  String get _defaultTitle {
    switch (type) {
      case AppErrorType.general:
        return 'Ralat Berlaku';

      case AppErrorType.network:
        return 'Sambungan Terputus';

      case AppErrorType.server:
        return 'Ralat Pelayan';

      case AppErrorType.permission:
        return 'Akses Tidak Dibenarkan';

      case AppErrorType.notFound:
        return 'Rekod Tidak Dijumpai';

      case AppErrorType.timeout:
        return 'Masa Sambungan Tamat';
    }
  }

  String get _defaultMessage {
    switch (type) {
      case AppErrorType.general:
        return 'Sesuatu yang tidak dijangka berlaku. '
            'Sila cuba semula.';

      case AppErrorType.network:
        return 'Maklumat tidak dapat dimuatkan. '
            'Sila semak sambungan internet anda '
            'dan cuba semula.';

      case AppErrorType.server:
        return 'Pelayan tidak dapat memproses '
            'permintaan anda buat masa ini. '
            'Sila cuba semula kemudian.';

      case AppErrorType.permission:
        return 'Anda tidak mempunyai kebenaran '
            'untuk mengakses maklumat ini. '
            'Sila hubungi pentadbir sistem.';

      case AppErrorType.notFound:
        return 'Rekod yang dicari tidak dapat '
            'dijumpai atau mungkin telah dipadam.';

      case AppErrorType.timeout:
        return 'Permintaan mengambil masa '
            'terlalu lama. Sila cuba semula.';
    }
  }

  IconData get _defaultIcon {
    switch (type) {
      case AppErrorType.general:
        return Icons.error_outline;

      case AppErrorType.network:
        return Icons.wifi_off;

      case AppErrorType.server:
        return Icons.dns_outlined;

      case AppErrorType.permission:
        return Icons.lock_outline;

      case AppErrorType.notFound:
        return Icons.search_off;

      case AppErrorType.timeout:
        return Icons.access_time;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final Color errorColor =
        AppColors.statusError(isDark);

    final double iconContainerSize =
        compact ? 56 : 80;

    final String displayTitle =
        title ?? _defaultTitle;

    final String displayMessage =
        message ?? _defaultMessage;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 420,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 24,
            vertical: compact ? 20 : 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                CrossAxisAlignment.center,
            children: [
              Container(
                width: iconContainerSize,
                height: iconContainerSize,
                decoration: BoxDecoration(
                  color: errorColor.withValues(
                    alpha: isDark ? 0.16 : 0.10,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon ?? _defaultIcon,
                  size: compact ? 28 : 40,
                  color: errorColor,
                ),
              ),

              SizedBox(
                height: compact ? 12 : 20,
              ),

              Text(
                displayTitle,
                textAlign: TextAlign.center,
                style: compact
                    ? AppTypography.bodyLarge(
                        isDark,
                      ).copyWith(
                        fontWeight: FontWeight.w600,
                      )
                    : AppTypography.headingSmall(
                        isDark,
                      ),
              ),

              const SizedBox(height: 8),

              Text(
                displayMessage,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium(
                  isDark,
                ).copyWith(
                  color: AppColors.secondaryText(
                    isDark,
                  ),
                ),
              ),

              if (onRetry != null) ...[
                SizedBox(
                  height: compact ? 16 : 24,
                ),

                AppButton(
                  label: retryLabel,
                  icon: Icons.refresh,
                  onPressed: onRetry,
                  fullWidth: false,
                ),
              ],

              if (onBack != null) ...[
                const SizedBox(height: 8),

                TextButton(
                  onPressed: onBack,
                  child: Text(
                    backLabel,
                    style: AppTypography.button(
                      isDark,
                    ).copyWith(
                      color: AppColors.primary(
                        isDark,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
