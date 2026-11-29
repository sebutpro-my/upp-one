import 'package:material_ui/material_ui.dart';

import '../core/theme/app_typography.dart';
import 'app_button.dart';
import 'app_card.dart';
import 'app_stat_card.dart';

class ComponentPreview extends StatelessWidget {
  const ComponentPreview({super.key});

  void _showMessage(
    BuildContext context,
    String message,
  ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Komponen Antaramuka',
          style: AppTypography.headingMedium(isDark),
        ),
        const SizedBox(height: 8),
        Text(
          'UPP ONE Design System',
          style: AppTypography.bodySmall(isDark),
        ),
        const SizedBox(height: 24),

        Text(
          'Komponen Butang',
          style: AppTypography.headingSmall(isDark),
        ),
        const SizedBox(height: 16),

        AppButton(
          label: 'Simpan Rekod',
          icon: Icons.save,
          onPressed: () => _showMessage(
            context,
            'Ujian simpan berjaya',
          ),
        ),
        const SizedBox(height: 12),

        AppButton(
          label: 'Kembali',
          icon: Icons.arrow_back,
          type: AppButtonType.secondary,
          onPressed: () => _showMessage(
            context,
            'Ujian kembali berjaya',
          ),
        ),
        const SizedBox(height: 12),

        AppButton(
          label: 'Padam Rekod',
          icon: Icons.delete,
          type: AppButtonType.danger,
          onPressed: () => _showMessage(
            context,
            'Ujian padam berjaya',
          ),
        ),
        const SizedBox(height: 12),

        AppButton(
          label: 'Tambah Rekod',
          icon: Icons.add,
          type: AppButtonType.accent,
          onPressed: () => _showMessage(
            context,
            'Ujian tambah berjaya',
          ),
        ),
        const SizedBox(height: 12),

        const TickerMode(
          enabled: false,
          child: AppButton(
            label: 'Memproses',
            onPressed: null,
            isLoading: true,
          ),
        ),
        const SizedBox(height: 12),

        const AppButton(
          label: 'Butang Tidak Aktif',
          onPressed: null,
        ),

        const SizedBox(height: 32),

        Text(
          'Komponen Kad',
          style: AppTypography.headingSmall(isDark),
        ),
        const SizedBox(height: 16),

        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.folder_open, size: 28),
              const SizedBox(height: 12),
              Text(
                'Rekod Projek',
                style: AppTypography.headingSmall(isDark),
              ),
              const SizedBox(height: 8),
              Text(
                'Contoh kad maklumat UPP ONE.',
                style: AppTypography.bodyMedium(isDark),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        AppCard(
          onTap: () => _showMessage(
            context,
            'Ujian kad interaktif berjaya',
          ),
          child: Row(
            children: [
              const Icon(Icons.mail_outline),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Kad Interaktif',
                  style: AppTypography.bodyMedium(isDark),
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),

        const SizedBox(height: 32),

        Text(
          'Komponen Statistik',
          style: AppTypography.headingSmall(isDark),
        ),
        const SizedBox(height: 16),

        LayoutBuilder(
          builder: (context, constraints) {
            final int columns =
                constraints.maxWidth >= 280 ? 2 : 1;

            final double cardWidth =
                (constraints.maxWidth -
                    ((columns - 1) * 12)) /
                columns;

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: AppStatCard(
                    title: 'Surat Masuk',
                    value: '24',
                    subtitle: '5 belum tindakan',
                    icon: Icons.mail_outline,
                    onTap: () => _showMessage(
                      context,
                      'Ujian kad surat masuk berjaya',
                    ),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: const AppStatCard(
                    title: 'Surat Keluar',
                    value: '18',
                    subtitle: 'Bulan semasa',
                    icon: Icons.send,
                    tone: AppStatCardTone.info,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: const AppStatCard(
                    title: 'Projek Aktif',
                    value: '12',
                    subtitle: 'Dalam pelaksanaan',
                    icon: Icons.construction,
                    tone: AppStatCardTone.success,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: const AppStatCard(
                    title: 'Aduan',
                    value: '7',
                    subtitle: '3 perlu tindakan',
                    icon: Icons.warning_amber,
                    tone: AppStatCardTone.warning,
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: const AppStatCard(
                    title: 'Kecemasan',
                    value: '2',
                    subtitle: 'Tindakan segera',
                    icon: Icons.error_outline,
                    tone: AppStatCardTone.danger,
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 16),

        Text(
          'Data simulasi untuk tujuan pengujian.',
          textAlign: TextAlign.center,
          style: AppTypography.caption(isDark),
        ),
      ],
    );
  }
}
