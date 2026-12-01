import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/component_preview.dart';

class DesignComponentsPage extends StatelessWidget {
  const DesignComponentsPage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Butang dan Kad'),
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
                    'Butang dan Kad UPP ONE',
                    style:
                        AppTypography.headingLarge(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Panduan penggunaan dan '
                    'pengujian komponen '
                    'antaramuka sistem.',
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

                  const ComponentPreview(),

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
                    'Komponen Butang dan Kad',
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
            'Panduan Penggunaan Komponen',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 16),

          _buildGuidelineItem(
            'Gunakan AppButton bagi semua '
            'tindakan utama sistem.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan butang primary untuk '
            'tindakan utama seperti menyimpan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan butang secondary untuk '
            'tindakan sokongan seperti kembali.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan butang danger untuk '
            'tindakan berisiko seperti '
            'memadam rekod.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan keadaan loading bagi '
            'proses yang sedang dilaksanakan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan keadaan disabled apabila '
            'tindakan tidak boleh dilaksanakan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppCard untuk '
            'menghimpunkan maklumat berkaitan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppStatCard untuk '
            'statistik dan ringkasan dashboard.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Pastikan komponen kekal konsisten '
            'dalam Light Mode dan Dark Mode.',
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
