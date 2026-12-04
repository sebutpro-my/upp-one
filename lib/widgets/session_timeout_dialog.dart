import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'app_button.dart';

class SessionTimeoutDialog extends StatelessWidget {
  final Duration remaining;

  final VoidCallback? onContinue;

  final VoidCallback? onLogout;

  final bool isProcessing;

  const SessionTimeoutDialog({
    super.key,
    required this.remaining,
    this.onContinue,
    this.onLogout,
    this.isProcessing = false,
  });

  static String formatRemaining(
    Duration duration,
  ) {
    final milliseconds =
        duration.inMilliseconds;

    final totalSeconds =
        milliseconds <= 0
            ? 0
            : (milliseconds + 999) ~/ 1000;

    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final hasExpired =
        remaining <= Duration.zero;

    final warningColor =
        AppColors.statusWarning(isDark);

    return PopScope(
      canPop: false,
      child: AlertDialog(
        key: const Key(
          'session_timeout_dialog',
        ),
        backgroundColor:
            AppColors.surface(isDark),
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.circular(20),
        ),
        scrollable: true,
        content: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 380,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              Icon(
                hasExpired
                    ? Icons.lock_outline
                    : Icons.timer_outlined,
                size: 48,
                color: warningColor,
              ),
              const SizedBox(height: 16),
              Text(
                hasExpired
                    ? 'Sesi Ditamatkan'
                    : 'Sesi Akan Ditamatkan',
                key: const Key(
                  'session_timeout_title',
                ),
                textAlign: TextAlign.center,
                style:
                    AppTypography.headingMedium(
                  isDark,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                hasExpired
                    ? 'Tempoh ketidakaktifan '
                        'telah tamat. '
                        'Akses sesi disekat.'
                    : 'Tiada aktiviti pengguna '
                        'dikesan. Sesi anda akan '
                        'ditamatkan secara automatik.',
                textAlign: TextAlign.center,
                style:
                    AppTypography.bodyMedium(
                  isDark,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                formatRemaining(remaining),
                key: const Key(
                  'session_timeout_countdown',
                ),
                textAlign: TextAlign.center,
                style:
                    AppTypography.headingLarge(
                  isDark,
                ).copyWith(
                  color: warningColor,
                  fontSize: 36,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Baki masa sesi',
                textAlign: TextAlign.center,
                style: AppTypography.caption(
                  isDark,
                ),
              ),
              const SizedBox(height: 24),
              AppButton(
                key: const Key(
                  'session_timeout_continue',
                ),
                label: 'Teruskan Sesi',
                icon: Icons.refresh,
                isLoading: isProcessing,
                onPressed:
                    isProcessing || hasExpired
                        ? null
                        : onContinue,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key(
                  'session_timeout_logout',
                ),
                onPressed: isProcessing
                    ? null
                    : onLogout,
                icon: const Icon(Icons.logout),
                label: const Text('Log Keluar'),
              ),
              const SizedBox(height: 16),
              Text(
                'UPP ONE',
                textAlign: TextAlign.center,
                style: AppTypography.caption(
                  isDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
