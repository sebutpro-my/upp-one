import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/status_preview.dart';

class DesignStatusPage extends StatelessWidget {
  const DesignStatusPage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Status dan Notifikasi',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 700,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Status dan Notifikasi UPP ONE',
                    style:
                        AppTypography.headingLarge(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Panduan penggunaan dan '
                    'pengujian status, makluman, '
                    'notifikasi serta keadaan sistem.',
                    style: AppTypography.bodyMedium(
                      isDark,
                    ).copyWith(
                      color: AppColors.secondaryText(
                        isDark,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  _buildThemeIndicator(isDark),

                  const SizedBox(height: 24),

                  const StatusPreview(),

                  const SizedBox(height: 24),

                  _buildGuidelines(isDark),

                  const SizedBox(height: 32),

                  const Divider(),

                  const SizedBox(height: 16),

                  Text(
                    'UPP ONE | Design System V1.0',
                    textAlign: TextAlign.center,
                    style: AppTypography.caption(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Komponen Status dan Notifikasi',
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

  Widget _buildThemeIndicator(bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.secondarySurface(
                isDark,
              ),
              borderRadius:
                  BorderRadius.circular(12),
            ),
            child: Icon(
              isDark
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
              color: AppColors.primary(isDark),
              size: 24,
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Tema Aktif',
                  style: AppTypography.bodySmall(
                    isDark,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  isDark
                      ? 'Dark Mode'
                      : 'Light Mode',
                  style: AppTypography.bodyMedium(
                    isDark,
                  ).copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuidelines(bool isDark) {
    return AppCard(
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            'Panduan Penggunaan Status '
            'dan Notifikasi',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 16),

          _buildGuidelineItem(
            'Gunakan AppStatusBadge untuk '
            'menunjukkan status semasa rekod.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppPriorityBadge untuk '
            'menunjukkan tahap keutamaan '
            'sesuatu tindakan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppAlert bagi makluman, '
            'amaran, pengesahan dan ralat.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppNotificationCard '
            'untuk makluman yang memerlukan '
            'perhatian pengguna.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppEmptyState apabila '
            'tiada rekod atau hasil carian.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppLoadingState semasa '
            'proses pemuatan atau pemprosesan '
            'maklumat sedang berjalan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppErrorState apabila '
            'berlaku kegagalan sistem atau '
            'sambungan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan warna semantik mengikut '
            'maksud status yang betul.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Sertakan label atau ikon yang '
            'jelas dan jangan bergantung '
            'kepada warna semata-mata.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Pastikan status dan notifikasi '
            'mudah dibaca dalam Light Mode, '
            'Dark Mode dan paparan mudah alih.',
            isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildGuidelineItem(
    String text,
    bool isDark,
  ) {
    return Row(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.check_circle_outline,
          color: AppColors.statusSuccess(isDark),
          size: 18,
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            text,
            style: AppTypography.bodyMedium(
              isDark,
            ),
          ),
        ),
      ],
    );
  }
}
