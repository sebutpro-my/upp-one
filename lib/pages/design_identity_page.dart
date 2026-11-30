import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/app_logo.dart';

class DesignIdentityPage extends StatelessWidget {
  const DesignIdentityPage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Identiti Visual'),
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
                    'Identiti Visual UPP ONE',
                    style:
                        AppTypography.headingLarge(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Panduan penggunaan logo '
                    'dan identiti rasmi sistem.',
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

                  _buildLogoSection(
                    number: '01',
                    title: 'Logo Utama',
                    description:
                        'Identiti utama UPP ONE.',
                    usage:
                        'Digunakan pada splash screen, '
                        'halaman log masuk dan '
                        'paparan identiti rasmi sistem.',
                    logoType: AppLogoType.primary,
                    logoHeight: 240,
                    isDark: isDark,
                  ),

                  const SizedBox(height: 20),

                  _buildLogoSection(
                    number: '02',
                    title: 'Logo Horizontal',
                    description:
                        'Identiti dalam susun atur '
                        'mendatar.',
                    usage:
                        'Digunakan pada header, '
                        'dashboard, laporan dan '
                        'ruang paparan mendatar.',
                    logoType: AppLogoType.horizontal,
                    logoHeight: 100,
                    isDark: isDark,
                  ),

                  const SizedBox(height: 20),

                  _buildLogoSection(
                    number: '03',
                    title: 'Logo Monogram',
                    description:
                        'Identiti ringkas UPP ONE.',
                    usage:
                        'Digunakan pada ikon aplikasi, '
                        'navigasi dan ruang paparan '
                        'bersaiz kecil.',
                    logoType: AppLogoType.monogram,
                    logoHeight: 100,
                    isDark: isDark,
                  ),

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
                    'Identiti Visual dan Logo',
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

  Widget _buildLogoSection({
    required String number,
    required String title,
    required String description,
    required String usage,
    required AppLogoType logoType,
    required double logoHeight,
    required bool isDark,
  }) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            '$number — $title',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            description,
            style: AppTypography.bodyMedium(
              isDark,
            ),
          ),

          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.secondarySurface(
                isDark,
              ),
              borderRadius:
                  BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.border(isDark),
              ),
            ),
            child: AppLogo(
              type: logoType,
              height: logoHeight,
            ),
          ),

          const SizedBox(height: 20),

          Text(
            'Cadangan Penggunaan',
            style: AppTypography.label(
              isDark,
            ).copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            usage,
            style: AppTypography.bodyMedium(
              isDark,
            ).copyWith(
              color: AppColors.secondaryText(
                isDark,
              ),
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
            'Panduan Penggunaan Logo',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 16),

          _buildGuidelineItem(
            'Gunakan aset logo rasmi UPP ONE.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Kekalkan nisbah asal logo.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Jangan ubah warna rasmi logo.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Pastikan logo sesuai dengan '
            'Light Mode dan Dark Mode.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan komponen AppLogo '
            'bagi memastikan konsistensi.',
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
