import 'package:material_ui/material_ui.dart';

import '../core/theme/app_typography.dart';

import 'app_card.dart';
import 'app_status_badge.dart';
import 'app_priority_badge.dart';
import 'app_alert.dart';
import 'app_notification_card.dart';
import 'app_empty_state.dart';
import 'app_loading_state.dart';
import 'app_error_state.dart';

class StatusPreview extends StatefulWidget {
  const StatusPreview({super.key});

  @override
  State<StatusPreview> createState() =>
      _StatusPreviewState();
}

class _StatusPreviewState extends State<StatusPreview> {
  bool _showInfoAlert = true;
  bool _letterRead = false;
  bool _emergencyRead = false;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _resetPreview() {
    setState(() {
      _showInfoAlert = true;
      _letterRead = false;
      _emergencyRead = false;
    });

    _showMessage(
      'Paparan pengujian telah ditetapkan semula.',
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return AppCard(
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

          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),

          for (int i = 0; i < children.length; i++) ...[
            if (i > 0)
              const SizedBox(height: 16),

            children[i],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        Text(
          'Pengujian Status dan Notifikasi',
          style: AppTypography.headingMedium(
            isDark,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'UPP ONE Design System',
          style: AppTypography.bodySmall(isDark),
        ),

        const SizedBox(height: 24),

        _buildSection(
          title: '01 — Status Rekod',
          children: const [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppStatusBadge(
                  label: 'Draf',
                ),

                AppStatusBadge(
                  label: 'Dalam Proses',
                  tone: AppStatusBadgeTone.info,
                ),

                AppStatusBadge(
                  label: 'Menunggu Kelulusan',
                  tone: AppStatusBadgeTone.warning,
                ),

                AppStatusBadge(
                  label: 'Selesai',
                  tone: AppStatusBadgeTone.success,
                ),

                AppStatusBadge(
                  label: 'Ditolak',
                  tone: AppStatusBadgeTone.danger,
                ),
              ],
            ),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppStatusBadge(
                  label: 'Baharu',
                  compact: true,
                ),

                AppStatusBadge(
                  label: 'Diluluskan',
                  tone: AppStatusBadgeTone.success,
                  showIcon: false,
                ),

                AppStatusBadge(
                  label: 'Dalam Tindakan',
                  tone: AppStatusBadgeTone.info,
                  icon: Icons.assignment_outlined,
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 20),

        _buildSection(
          title: '02 — Tahap Keutamaan',
          children: const [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppPriorityBadge(
                  priority: AppPriorityLevel.low,
                ),

                AppPriorityBadge(
                  priority: AppPriorityLevel.medium,
                ),

                AppPriorityBadge(
                  priority: AppPriorityLevel.high,
                ),

                AppPriorityBadge(
                  priority: AppPriorityLevel.critical,
                ),
              ],
            ),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppPriorityBadge(
                  priority: AppPriorityLevel.high,
                  compact: true,
                ),

                AppPriorityBadge(
                  priority: AppPriorityLevel.critical,
                  label: 'Segera',
                  showIcon: false,
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 20),

        _buildSection(
          title: '03 — Makluman Sistem',
          children: [
            if (_showInfoAlert)
              AppAlert(
                title: 'Makluman Sistem',
                message:
                    'Sila kemas kini maklumat '
                    'profil kakitangan.',
                onDismiss: () {
                  setState(() {
                    _showInfoAlert = false;
                  });
                },
              ),

            const AppAlert(
              title: 'Rekod Berjaya Disimpan',
              message:
                  'Rekod simulasi telah '
                  'berjaya disahkan.',
              type: AppAlertType.success,
            ),

            AppAlert(
              title: 'Peringatan Tempoh Kontrak',
              message:
                  'Projek menghampiri tarikh '
                  'siap kontrak.',
              type: AppAlertType.warning,
              actionLabel: 'Lihat Projek',
              onAction: () {
                _showMessage(
                  'Ujian tindakan makluman berjaya.',
                );
              },
            ),

            AppAlert(
              title: 'Ralat Penyimpanan',
              message:
                  'Rekod gagal disimpan. '
                  'Sila cuba semula.',
              type: AppAlertType.error,
              actionLabel: 'Cuba Semula',
              onAction: () {
                _showMessage(
                  'Ujian cuba semula makluman berjaya.',
                );
              },
            ),
          ],
        ),

        const SizedBox(height: 20),

        _buildSection(
          title: '04 — Notifikasi',
          children: [
            AppNotificationCard(
              title: 'Surat Baharu Diterima',
              message:
                  'Anda telah ditetapkan sebagai '
                  'PIC bagi surat simulasi.',
              timeLabel: '5 minit lalu',
              type: AppNotificationType.letter,
              isRead: _letterRead,
              onTap: () {
                setState(() {
                  _letterRead = true;
                });

                _showMessage(
                  'Ujian buka notifikasi surat berjaya.',
                );
              },
              onMarkAsRead: () {
                setState(() {
                  _letterRead = true;
                });
              },
            ),

            AppNotificationCard(
              title: 'Aduan Kecemasan',
              message:
                  'Aduan simulasi memerlukan '
                  'tindakan segera.',
              timeLabel: '1 jam lalu',
              type: AppNotificationType.emergency,
              isRead: _emergencyRead,
              onTap: () {
                setState(() {
                  _emergencyRead = true;
                });

                _showMessage(
                  'Ujian buka notifikasi aduan berjaya.',
                );
              },
              onMarkAsRead: () {
                setState(() {
                  _emergencyRead = true;
                });
              },
            ),

            const AppNotificationCard(
              title: 'Dokumen Diluluskan',
              message:
                  'Dokumen simulasi telah diluluskan.',
              timeLabel: 'Semalam',
              type: AppNotificationType.approval,
              isRead: true,
            ),
          ],
        ),

        const SizedBox(height: 20),

        _buildSection(
          title: '05 — Keadaan Kosong',
          children: [
            AppEmptyState(
              title: 'Tiada Rekod Projek',
              message:
                  'Belum terdapat projek '
                  'yang didaftarkan.',
              icon: Icons.folder_open,
              actionLabel: 'Daftar Projek',
              actionIcon: Icons.add,
              onAction: () {
                _showMessage(
                  'Ujian tindakan rekod kosong berjaya.',
                );
              },
            ),

            const Divider(),

            const AppEmptyState(
              title: 'Tiada Hasil Carian',
              message:
                  'Cuba gunakan kata kunci lain.',
              icon: Icons.search,
              compact: true,
            ),
          ],
        ),

        const SizedBox(height: 20),

        _buildSection(
          title: '06 — Paparan Loading',
          children: const [
            AppLoadingState(
              title: 'Memuatkan Rekod',
              message: 'Simulasi kemajuan proses.',
              progress: 0.65,
            ),

            Divider(),

            AppLoadingState(
              title: 'Memproses Dokumen',
              type: AppLoadingType.linear,
              progress: 0.75,
              compact: true,
            ),

            Divider(),

            TickerMode(
              enabled: false,
              child: AppLoadingState(
                title: 'Sila Tunggu',
                message:
                    'Simulasi loading tanpa '
                    'nilai kemajuan.',
                compact: true,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        _buildSection(
          title: '07 — Paparan Ralat',
          children: [
            AppErrorState(
              type: AppErrorType.network,
              onRetry: () {
                _showMessage(
                  'Ujian cuba semula berjaya.',
                );
              },
              onBack: () {
                _showMessage(
                  'Ujian tindakan kembali berjaya.',
                );
              },
            ),

            const Divider(),

            const AppErrorState(
              type: AppErrorType.permission,
              compact: true,
            ),

            const Divider(),

            const AppErrorState(
              type: AppErrorType.notFound,
              compact: true,
            ),
          ],
        ),

        const SizedBox(height: 24),

        OutlinedButton.icon(
          onPressed: _resetPreview,
          icon: const Icon(Icons.refresh),
          label: const Text(
            'Tetapkan Semula Pengujian',
          ),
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
