import 'package:material_ui/material_ui.dart';

import '../core/models/supabase_startup_result.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';

class StartupErrorPage extends StatelessWidget {
  final SupabaseStartupResult result;
  final VoidCallback? onRetry;
  final bool isRetrying;

  const StartupErrorPage({
    super.key,
    required this.result,
    this.onRetry,
    this.isRetrying = false,
  });

  String get _actionMessage {
    if (result.error ==
        SupabaseStartupError.invalidConfiguration) {
      return 'Hubungi pentadbir sistem untuk '
          'mendapatkan bantuan.';
    }

    return 'Semak sambungan internet anda. '
        'Hubungi pentadbir sekiranya '
        'masalah berterusan.';
  }

  IconData get _errorIcon {
    if (result.error ==
        SupabaseStartupError.timeout) {
      return Icons.access_time_outlined;
    }

    return Icons.error_outline;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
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
                    type: AppLogoType.primary,
                    height: 120,
                    imageKey: Key(
                      'startup_error_logo',
                    ),
                  ),

                  const SizedBox(height: 32),

                  Center(
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors
                            .statusError(isDark)
                            .withValues(alpha: 0.12),
                      ),
                      child: Icon(
                        _errorIcon,
                        key: const Key(
                          'startup_error_icon',
                        ),
                        size: 42,
                        color: AppColors
                            .statusError(isDark),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'Sistem Belum Bersedia',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .headingLarge(isDark),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    result.errorMessage.isEmpty
                        ? 'UPP ONE tidak dapat '
                            'dimulakan.'
                        : result.errorMessage,
                    key: const Key(
                      'startup_error_message',
                    ),
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .bodyMedium(isDark)
                        .copyWith(
                          color: AppColors
                              .secondaryText(isDark),
                        ),
                  ),

                  const SizedBox(height: 24),

                  AppCard(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 20,
                              color:
                                  AppColors.primary(
                                isDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Cadangan tindakan',
                                style: AppTypography
                                    .label(isDark),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _actionMessage,
                          style: AppTypography
                              .bodyMedium(isDark)
                              .copyWith(
                                color: AppColors
                                    .secondaryText(
                                  isDark,
                                ),
                              ),
                        ),
                      ],
                    ),
                  ),

                  if (result.canRetry) ...[
                    const SizedBox(height: 24),
                    AppButton(
                      key: const Key(
                        'startup_error_retry',
                      ),
                      label: 'Cuba Semula',
                      icon: Icons.refresh,
                      isLoading: isRetrying,
                      onPressed: isRetrying
                          ? null
                          : onRetry,
                    ),
                  ],

                  const SizedBox(height: 32),

                  const Divider(),

                  const SizedBox(height: 12),

                  Text(
                    'UPP ONE | V1.0',
                    textAlign: TextAlign.center,
                    style: AppTypography
                        .caption(isDark)
                        .copyWith(
                          fontWeight:
                              FontWeight.w600,
                        ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    'Sistem Pengurusan '
                    'Dalaman UPP JAINJ',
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
