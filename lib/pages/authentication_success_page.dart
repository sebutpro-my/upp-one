import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_card.dart';
import '../widgets/app_button.dart';

class AuthenticationSuccessPage extends StatelessWidget {
  final String email;
  final VoidCallback? onToggleTheme;
  final VoidCallback? onEndSession;
  final String logoutLabel;
  final bool isEndingSession;
  final String? errorMessage;
  final VoidCallback? onOpenStaff;
  final VoidCallback? onOpenProfile;

  const AuthenticationSuccessPage({
    super.key,
    required this.email,
    this.onToggleTheme,
    this.onEndSession,
    this.logoutLabel = 'Tamatkan Sesi Ujian',
    this.isEndingSession = false,
    this.errorMessage,
    this.onOpenStaff,
    this.onOpenProfile,
  });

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
              padding: const EdgeInsets.fromLTRB(
                24,
                28,
                24,
                12,
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  if (onToggleTheme != null)
                    _buildThemeControl(isDark),

                  const SizedBox(height: 4),

                  _buildIdentity(isDark),

                  const SizedBox(height: 16),

                  _buildSuccessCard(isDark),

                  const SizedBox(height: 12),

                  if (onOpenProfile != null) ...[
                    AppButton(
                      key: const Key('open_my_profile'),
                      label: 'Profil Saya',
                      icon: Icons.person_outline,
                      onPressed: onOpenProfile,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (onOpenStaff != null) ...[
                    AppButton(
                      key: const Key('open_staff_directory'),
                      label: 'Pengurusan Kakitangan',
                      icon: Icons.people_outline,
                      onPressed: onOpenStaff,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _buildDevelopmentNotice(
                    isDark,
                  ),

                  if (errorMessage != null &&
                      errorMessage!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildSessionError(isDark),
                  ],

                  const SizedBox(height: 16),

                  AppButton(
                    key: const Key(
                      'auth_success_end_session',
                    ),
                    label: logoutLabel,
                    icon: Icons.logout,
                    isLoading: isEndingSession,
                    onPressed: isEndingSession
                        ? null
                        : onEndSession,
                  ),

                  const SizedBox(height: 16),

                  _buildAccessNotice(isDark),

                  const SizedBox(height: 12),

                  const Divider(),

                  const SizedBox(height: 8),

                  _buildFooter(isDark),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemeControl(bool isDark) {
    return Align(
      alignment: Alignment.centerRight,
      child: IconButton(
        key: const Key(
          'auth_success_theme_toggle',
        ),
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
    );
  }

  Widget _buildIdentity(bool isDark) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        const AppLogo(
          type: AppLogoType.primary,
          height: 144,
          imageKey: Key('auth_success_logo'),
        ),

        const SizedBox(height: 12),

        Text(
          'Unit Pembangunan dan '
          'Penyelenggaraan',
          textAlign: TextAlign.center,
          style: AppTypography.headingSmall(
            isDark,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'Jabatan Agama Islam Negeri Johor',
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium(
            isDark,
          ).copyWith(
            color:
                AppColors.secondaryText(isDark),
          ),
        ),

        const SizedBox(height: 12),

        Center(
          child: Container(
            width: 40,
            height: 3,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius:
                  BorderRadius.circular(4),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessCard(bool isDark) {
    final Color successColor =
        AppColors.statusSuccess(isDark);

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: successColor.withValues(
                  alpha: 0.12,
                ),
              ),
              child: Icon(
                Icons.verified_user_outlined,
                size: 38,
                color: successColor,
              ),
            ),
          ),

          const SizedBox(height: 16),

          Text(
            'Log Masuk Berjaya',
            key: const Key(
              'auth_success_title',
            ),
            textAlign: TextAlign.center,
            style: AppTypography.headingLarge(
              isDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Identiti pengguna telah disahkan.',
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium(
              isDark,
            ).copyWith(
              color:
                  AppColors.secondaryText(isDark),
            ),
          ),

          const SizedBox(height: 16),

          const Divider(),

          const SizedBox(height: 12),

          Row(
            crossAxisAlignment:
                CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      AppColors.secondarySurface(
                    isDark,
                  ),
                ),
                child: Icon(
                  Icons.person_outline,
                  color:
                      AppColors.primary(isDark),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengguna UPP ONE',
                      style: AppTypography
                          .label(isDark)
                          .copyWith(
                            fontWeight:
                                FontWeight.w600,
                          ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      email,
                      key: const Key(
                        'auth_success_email',
                      ),
                      style: AppTypography
                          .bodySmall(isDark)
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
            ],
          ),

          const SizedBox(height: 12),

          const Divider(),

          const SizedBox(height: 12),

          _buildStatusRow(
            isDark: isDark,
            label: 'Autentikasi',
            value: 'Disahkan',
            isSuccess: true,
          ),

          const SizedBox(height: 12),

          _buildStatusRow(
            isDark: isDark,
            label: 'Penyedia autentikasi',
            value: 'Supabase Auth',
          ),
        ],
      ),
    );
  }

  Widget _buildStatusRow({
    required bool isDark,
    required String label,
    required String value,
    bool isSuccess = false,
  }) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySmall(
              isDark,
            ).copyWith(
              color: AppColors.secondaryText(
                isDark,
              ),
            ),
          ),
        ),

        const SizedBox(width: 12),

        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTypography.label(
              isDark,
            ).copyWith(
              fontWeight: FontWeight.w600,
              color: isSuccess
                  ? AppColors.statusSuccess(
                      isDark,
                    )
                  : AppColors.primaryText(
                      isDark,
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDevelopmentNotice(
    bool isDark,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            color: AppColors.statusInfo(isDark),
            size: 22,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Mod Pembangunan',
                  style: AppTypography.label(
                    isDark,
                  ).copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  'Dashboard UPP ONE akan '
                  'disediakan dalam modul '
                  'pembangunan seterusnya.',
                  style: AppTypography.bodySmall(
                    isDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionError(bool isDark) {
    final Color errorColor =
        AppColors.statusError(isDark);

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key(
          'auth_success_session_error',
        ),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: errorColor.withValues(
            alpha: 0.08,
          ),
          borderRadius:
              BorderRadius.circular(8),
          border: Border.all(
            color: errorColor.withValues(
              alpha: 0.35,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline,
              color: errorColor,
              size: 20,
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Text(
                errorMessage!,
                style: AppTypography.bodySmall(
                  isDark,
                ).copyWith(
                  color: errorColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccessNotice(bool isDark) {
    return Row(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: [
        Icon(
          Icons.shield_outlined,
          size: 18,
          color: AppColors.secondaryText(
            isDark,
          ),
        ),

        const SizedBox(width: 8),

        Flexible(
          child: Text(
            'Akses kakitangan yang '
            'dibenarkan sahaja',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall(
              isDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(bool isDark) {
    return Column(
      children: [
        Text(
          'UPP ONE | V1.0',
          textAlign: TextAlign.center,
          style: AppTypography.caption(
            isDark,
          ).copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          'Sistem Pengurusan Dalaman '
          'UPP JAINJ',
          textAlign: TextAlign.center,
          style: AppTypography.caption(
            isDark,
          ),
        ),
      ],
    );
  }
}
