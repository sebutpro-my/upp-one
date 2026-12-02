import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';

class DesignTypographyPage extends StatelessWidget {
  const DesignTypographyPage({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tipografi'),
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
                    'Tipografi UPP ONE',
                    style:
                        AppTypography.headingLarge(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Panduan penggunaan font, '
                    'saiz dan gaya tulisan '
                    'rasmi sistem.',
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

                  _buildFontFamilies(isDark),

                  const SizedBox(height: 20),

                  _buildTypographySection(
                    title: '02 — Gaya Tajuk',
                    description:
                        'Digunakan bagi tajuk halaman, '
                        'seksyen dan maklumat utama.',
                    isDark: isDark,
                    styles: {
                      'Display':
                          AppTypography.display(
                        isDark,
                      ),
                      'Heading Large':
                          AppTypography.headingLarge(
                        isDark,
                      ),
                      'Heading Medium':
                          AppTypography.headingMedium(
                        isDark,
                      ),
                      'Heading Small':
                          AppTypography.headingSmall(
                        isDark,
                      ),
                    },
                  ),

                  const SizedBox(height: 20),

                  _buildTypographySection(
                    title: '03 — Gaya Kandungan',
                    description:
                        'Digunakan bagi kandungan '
                        'utama dan penerangan.',
                    isDark: isDark,
                    styles: {
                      'Body Large':
                          AppTypography.bodyLarge(
                        isDark,
                      ),
                      'Body Medium':
                          AppTypography.bodyMedium(
                        isDark,
                      ),
                      'Body Small':
                          AppTypography.bodySmall(
                        isDark,
                      ),
                    },
                  ),

                  const SizedBox(height: 20),

                  _buildTypographySection(
                    title: '04 — Gaya Sokongan',
                    description:
                        'Digunakan bagi label, '
                        'butang dan maklumat tambahan.',
                    isDark: isDark,
                    styles: {
                      'Label':
                          AppTypography.label(
                        isDark,
                      ),
                      'Button':
                          AppTypography.button(isDark).copyWith(
                        color: AppColors.primaryText(isDark),
                      ),
                      'Caption':
                          AppTypography.caption(
                        isDark,
                      ),
                    },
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
                    'Sistem Tipografi Berpusat',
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

  Widget _buildFontFamilies(bool isDark) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            '01 — Keluarga Font',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Dua keluarga font rasmi '
            'yang digunakan dalam UPP ONE.',
            style: AppTypography.bodySmall(
              isDark,
            ),
          ),

          const SizedBox(height: 16),

          _buildFontSample(
            name: 'Plus Jakarta Sans',
            description: 'Font utama tajuk',
            fontFamily:
                AppTypography.headingFont,
            fontWeight: FontWeight.w700,
            isDark: isDark,
          ),

          const SizedBox(height: 12),

          _buildFontSample(
            name: 'Inter',
            description: 'Font utama kandungan',
            fontFamily:
                AppTypography.bodyFont,
            fontWeight: FontWeight.w400,
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildFontSample({
    required String name,
    required String description,
    required String fontFamily,
    required FontWeight fontWeight,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.secondarySurface(
          isDark,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.border(isDark),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            'Aa Bb Cc',
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: 36,
              fontWeight: fontWeight,
              color: AppColors.primary(isDark),
            ),
          ),

          const SizedBox(height: 12),

          Text(
            name,
            style: AppTypography.bodyMedium(
              isDark,
            ).copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            description,
            style: AppTypography.caption(
              isDark,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
            softWrap: true,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              fontWeight: fontWeight,
              color: AppColors.primaryText(
                isDark,
              ),
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'abcdefghijklmnopqrstuvwxyz',
            softWrap: true,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              fontWeight: fontWeight,
              color: AppColors.primaryText(
                isDark,
              ),
            ),
          ),

          const SizedBox(height: 6),

          Text(
            '0123456789',
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: 14,
              fontWeight: fontWeight,
              color: AppColors.primaryText(
                isDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypographySection({
    required String title,
    required String description,
    required Map<String, TextStyle> styles,
    required bool isDark,
  }) {
    final entries = styles.entries.toList();

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            description,
            style: AppTypography.bodySmall(
              isDark,
            ),
          ),

          const SizedBox(height: 20),

          for (
            int i = 0;
            i < entries.length;
            i++
          ) ...[
            _buildStyleSample(
              name: entries[i].key,
              style: entries[i].value,
              isDark: isDark,
            ),

            if (i < entries.length - 1) ...[
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 16),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildStyleSample({
    required String name,
    required TextStyle style,
    required bool isDark,
  }) {
    final fontFamily =
        style.fontFamily ??
            AppTypography.bodyFont;

    final fontSize =
        style.fontSize ?? 14;

    final fontWeight =
        style.fontWeight ??
            FontWeight.w400;

    final fontWeightValue =
        fontWeight.value;

    final displayFontName =
        fontFamily == AppTypography.headingFont
            ? 'Plus Jakarta Sans'
            : fontFamily == AppTypography.bodyFont
                ? 'Inter'
                : fontFamily;

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        Text(
          name,
          style: name == 'Button'
              ? style.copyWith(
                  color: AppColors.primaryText(isDark),
                 )
               : style,
        ),

        const SizedBox(height: 8),

        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildMetadataChip(
              displayFontName,
              isDark,
            ),

            _buildMetadataChip(
              '${fontSize.toStringAsFixed(0)} px',
              isDark,
            ),

            _buildMetadataChip(
              'Weight $fontWeightValue',
              isDark,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetadataChip(
    String text,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: AppColors.secondarySurface(
          isDark,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: AppTypography.caption(
          isDark,
        ).copyWith(
          color: AppColors.secondaryText(
            isDark,
          ),
        ),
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
            'Panduan Penggunaan Tipografi',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 16),

          _buildGuidelineItem(
            'Gunakan AppTypography sebagai '
            'sumber utama gaya tulisan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan Plus Jakarta Sans '
            'untuk tajuk dan hierarki utama.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan Inter untuk kandungan, '
            'label dan maklumat tambahan.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Kekalkan hierarki saiz tulisan '
            'yang konsisten.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Pastikan tulisan mudah dibaca '
            'dalam Light Mode dan Dark Mode.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Elakkan menetapkan gaya tulisan '
            'secara berasingan tanpa keperluan.',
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
