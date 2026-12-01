import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/form_preview.dart';

class DesignFormPage extends StatelessWidget {
  const DesignFormPage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Komponen Borang'),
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
                    'Komponen Borang UPP ONE',
                    style:
                        AppTypography.headingLarge(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Panduan penggunaan dan '
                    'pengujian input serta '
                    'pengesahan borang sistem.',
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

                  const FormPreview(),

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
                    'Komponen dan Pengesahan Borang',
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
            'Panduan Penggunaan Borang',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 16),

          _buildGuidelineItem(
            'Gunakan AppTextField untuk '
            'input teks dan maklumat pengguna.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppDropdown untuk '
            'pilihan daripada senarai '
            'yang telah ditetapkan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppDateField untuk '
            'pemilihan tarikh yang konsisten.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppCheckbox bagi '
            'pengesahan dan pilihan pengguna.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppSwitch bagi '
            'tetapan aktif atau tidak aktif.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppFormSection untuk '
            'menghimpunkan medan berkaitan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan AppValidators untuk '
            'pengesahan input yang seragam.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Tandakan medan wajib dan '
            'paparkan mesej ralat yang jelas.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Sahkan semua maklumat sebelum '
            'rekod dibenarkan untuk disimpan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Pastikan borang mudah digunakan '
            'dalam Light Mode, Dark Mode '
            'dan paparan mudah alih.',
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
