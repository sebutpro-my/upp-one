import 'package:material_ui/material_ui.dart';

import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';

/// Administrative settings content for the authorized application shell.
/// Permission checks here control presentation only. The parent and backend
/// must independently authorize every navigation and administrative action.
class AdministrativeSettingsPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onBack;
  final VoidCallback? onOpenStaff;

  const AdministrativeSettingsPage({
    super.key,
    required this.permissions,
    this.onBack,
    this.onOpenStaff,
  });

  Widget _section(bool isDark, String title, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.headingSmall(isDark)),
          for (final child in children) ...[
            const SizedBox(height: 12),
            child,
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!permissions.contains('dashboard.view') ||
        !permissions.contains('settings.view')) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canManageSettings = permissions.contains('settings.manage');
    final canManageAccounts = permissions.contains('accounts.manage');
    final canViewAccounts = permissions.contains('accounts.view');
    final canViewAudit = permissions.contains('audit.view');
    final staffAction = onOpenStaff;
    final backAction = onBack;

    return SingleChildScrollView(
      key: const Key('administrative_settings_page'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Utama / Tetapan / Pentadbiran',
                style: AppTypography.caption(isDark),
              ),
              const SizedBox(height: 8),
              Text(
                'Tetapan Pentadbiran',
                style: AppTypography.headingLarge(isDark),
              ),
              const SizedBox(height: 8),
              Text(
                'Semak maklumat organisasi dan akses fungsi pentadbiran yang dibenarkan.',
                style: AppTypography.bodyMedium(isDark),
              ),
              if (backAction != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('administrative_settings_back'),
                  onPressed: backAction,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali ke Tetapan Peribadi'),
                ),
              ],
              const SizedBox(height: 20),
              _section(isDark, 'Maklumat Organisasi', [
                Text('UPP ONE', style: AppTypography.headingSmall(isDark)),
                Text(
                  'Unit Pembangunan & Penyelenggaraan',
                  style: AppTypography.bodyMedium(isDark),
                ),
                Text(
                  'Jabatan Agama Islam Negeri Johor',
                  style: AppTypography.bodyMedium(isDark),
                ),
                Text(
                  'Sistem pengurusan dalaman unit.',
                  style: AppTypography.bodySmall(isDark),
                ),
                Text(
                  'Maklumat rujukan sahaja. Penyuntingan konfigurasi organisasi belum tersedia.',
                  style: AppTypography.caption(isDark),
                ),
              ]),
              if (canViewAccounts) ...[
                const SizedBox(height: 16),
                _section(isDark, canManageAccounts ? 'Pengurusan Pengguna' : 'Direktori Kakitangan', [
                  Text(
                    'Semak akaun dan maklumat kakitangan. Tindakan pengurusan tertakluk kepada permission masing-masing.',
                    style: AppTypography.bodyMedium(isDark),
                  ),
                  if (staffAction != null)
                    OutlinedButton.icon(
                      key: const Key('administrative_settings_open_staff'),
                      onPressed: staffAction,
                      icon: const Icon(Icons.people_outline),
                      label: Text(canManageAccounts ? 'Buka Pengurusan Kakitangan' : 'Buka Direktori Kakitangan'),
                    )
                  else
                    Text(
                      'Pintasan belum disambungkan.',
                      style: AppTypography.caption(isDark),
                    ),
                ]),
              ],
              const SizedBox(height: 16),
              _section(isDark, 'Konfigurasi Sistem', [
                Text(
                  canManageSettings
                      ? 'Kelayakan mengurus tetapan: Dibenarkan'
                      : 'Kelayakan mengurus tetapan: Tidak dibenarkan',
                  key: const Key('administrative_settings_manage_status'),
                  style: AppTypography.label(isDark),
                ),
                Text(
                  'Tetapan operasi dan penyimpanan konfigurasi belum tersedia. Tiada perubahan sistem boleh dibuat melalui bahagian ini.',
                  style: AppTypography.bodySmall(isDark),
                ),
              ]),
              if (canViewAudit) ...[
                const SizedBox(height: 16),
                _section(isDark, 'Rekod Audit', [
                  Text(
                    'Akses rekod audit tertakluk kepada permission dan semakan keselamatan backend.',
                    style: AppTypography.bodyMedium(isDark),
                  ),
                  Text(
                    'Pusat audit berasingan belum tersedia. Rekod audit akaun sedia ada kekal tertakluk kepada kawalan akses asal.',
                    style: AppTypography.bodySmall(isDark),
                  ),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
