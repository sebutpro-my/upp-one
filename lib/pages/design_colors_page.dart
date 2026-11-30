import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';

class DesignColorsPage extends StatelessWidget {
  const DesignColorsPage({
    super.key,
  });

  String _colorToHex(Color color) {
    return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
  }

  Future<void> _copyColor(
    BuildContext context,
    Color color,
  ) async {
    final hex = _colorToHex(color);

    try {
      await Clipboard.setData(
        ClipboardData(text: hex),
      );

      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Kod warna $hex telah disalin.',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    } catch (_) {
      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Kod warna gagal disalin.',
            ),
            duration: Duration(seconds: 2),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sistem Warna'),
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
                    'Sistem Warna UPP ONE',
                    style:
                        AppTypography.headingLarge(
                      isDark,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Panduan penggunaan palet '
                    'warna rasmi dan konsistensi '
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

                  _buildColorSection(
                    context: context,
                    title: '01 — Warna Identiti',
                    description:
                        'Warna utama identiti '
                        'rasmi UPP ONE.',
                    colors: {
                      'Navy': AppColors.navy,
                      'Gold': AppColors.gold,
                    },
                    isDark: isDark,
                  ),

                  const SizedBox(height: 20),

                  _buildColorSection(
                    context: context,
                    title: '02 — Warna Permukaan',
                    description:
                        'Warna latar belakang, '
                        'kad dan sempadan.',
                    colors: {
                      'Background':
                          AppColors.background(isDark),
                      'Surface':
                          AppColors.surface(isDark),
                      'Secondary Surface':
                          AppColors.secondarySurface(
                        isDark,
                      ),
                      'Border':
                          AppColors.border(isDark),
                    },
                    isDark: isDark,
                  ),

                  const SizedBox(height: 20),

                  _buildColorSection(
                    context: context,
                    title:
                        '03 — Warna Teks dan Utama',
                    description:
                        'Warna teks dan tindakan '
                        'utama mengikut tema.',
                    colors: {
                      'Primary Text':
                          AppColors.primaryText(
                        isDark,
                      ),
                      'Secondary Text':
                          AppColors.secondaryText(
                        isDark,
                      ),
                      'Primary':
                          AppColors.primary(isDark),
                      'On Primary':
                          AppColors.onPrimary(isDark),
                    },
                    isDark: isDark,
                  ),

                  const SizedBox(height: 20),

                  _buildColorSection(
                    context: context,
                    title: '04 — Warna Status',
                    description:
                        'Warna semantik bagi '
                        'status dan makluman.',
                    colors: {
                      'Success':
                          AppColors.statusSuccess(
                        isDark,
                      ),
                      'Warning':
                          AppColors.statusWarning(
                        isDark,
                      ),
                      'Error':
                          AppColors.statusError(
                        isDark,
                      ),
                      'Info':
                          AppColors.statusInfo(
                        isDark,
                      ),
                    },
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
                    'Sistem Warna Berpusat',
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

  Widget _buildColorSection({
    required BuildContext context,
    required String title,
    required String description,
    required Map<String, Color> colors,
    required bool isDark,
  }) {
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

          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, constraints) {
              final bool useTwoColumns =
                  constraints.maxWidth >= 280;

              final double itemWidth = useTwoColumns
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: colors.entries.map(
                  (entry) {
                    return SizedBox(
                      width: itemWidth,
                      child: _buildColorSwatch(
                        context: context,
                        name: entry.key,
                        color: entry.value,
                        isDark: isDark,
                      ),
                    );
                  },
                ).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildColorSwatch({
    required BuildContext context,
    required String name,
    required Color color,
    required bool isDark,
  }) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.border(isDark),
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 72,
            color: color,
          ),

          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTypography.label(
                    isDark,
                  ).copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 4),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _colorToHex(color),
                        style: AppTypography.caption(
                          isDark,
                        ).copyWith(
                          color:
                              AppColors.secondaryText(
                            isDark,
                          ),
                        ),
                      ),
                    ),

                    IconButton(
                      onPressed: () {
                        _copyColor(
                          context,
                          color,
                        );
                      },
                      tooltip:
                          'Salin kod warna $name',
                      icon: Icon(
                        Icons.copy_outlined,
                        size: 16,
                        color:
                            AppColors.primary(isDark),
                      ),
                    ),
                  ],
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
            'Panduan Penggunaan Warna',
            style: AppTypography.headingSmall(
              isDark,
            ),
          ),

          const SizedBox(height: 16),

          _buildGuidelineItem(
            'Gunakan AppColors sebagai sumber '
            'utama warna sistem.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Kekalkan Navy dan Gold sebagai '
            'warna identiti rasmi UPP ONE.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Gunakan warna status mengikut '
            'maksud dan fungsi yang sesuai.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Pastikan teks mempunyai kontras '
            'yang sesuai dengan latar belakang.',
            isDark,
          ),

          const SizedBox(height: 12),

          _buildGuidelineItem(
            'Elakkan penggunaan kod warna '
            'secara terus dalam modul aplikasi.',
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
