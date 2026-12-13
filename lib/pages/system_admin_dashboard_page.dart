import 'package:material_ui/material_ui.dart';

import '../core/models/user_permission.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/app_stat_card.dart';
import '../widgets/app_status_badge.dart';

class SystemAdminDashboardPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenStaff;

  const SystemAdminDashboardPage({
    super.key,
    required this.permissions,
    this.onOpenProfile,
    this.onOpenStaff,
  });

  bool _allows(AccessModule module, [AccessAction action = AccessAction.view]) =>
      permissions.contains('${module.code}.${action.code}');

  Widget _section(bool isDark, String title, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.headingSmall(isDark)),
          const SizedBox(height: 12),
          const Divider(),
          for (final child in children) ...[
            const SizedBox(height: 12),
            child,
          ],
        ],
      ),
    );
  }

  Widget _metric(bool isDark, String label) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: AppTypography.bodyMedium(isDark))),
          const SizedBox(width: 12),
          Text('—', style: AppTypography.label(isDark)),
        ],
      );

  Widget _cards(List<Widget> cards) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final columns = width >= 960 ? 4 : width >= 650 ? 3 : width >= 340 ? 2 : 1;
          final cardWidth = (width - (columns - 1) * 12) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final card in cards) SizedBox(width: cardWidth, child: card),
            ],
          );
        },
      );

  Widget _placeholder(String title, IconData icon) => AppStatCard(
        title: title,
        value: '—',
        subtitle: 'Data belum disambungkan',
        icon: icon,
      );

  Widget _futureAction(String title) => OutlinedButton(
        onPressed: null,
        child: Text('$title — Akan datang'),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!_allows(AccessModule.dashboard)) {
      return const SizedBox.shrink();
    }
    final accounts = _allows(AccessModule.accounts);
    final manage = accounts &&
        _allows(AccessModule.accounts, AccessAction.manage);
    final audit = _allows(AccessModule.audit);
    final settings = _allows(AccessModule.settings);
    return SingleChildScrollView(
      key: const Key('system_admin_dashboard'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Utama / Dashboard', style: AppTypography.caption(isDark)),
              const SizedBox(height: 8),
              Text('Dashboard Pentadbir Sistem', style: AppTypography.headingLarge(isDark)),
              const SizedBox(height: 8),
              Text('Pengurusan pengguna, kawalan akses dan keselamatan UPP ONE.', style: AppTypography.bodyMedium(isDark)),
              const SizedBox(height: 12),
              const Align(alignment: Alignment.centerLeft, child: AppStatusBadge(label: 'Pembangunan Berperingkat', tone: AppStatusBadgeTone.info)),
              const SizedBox(height: 20),
              _section(isDark, 'Pentadbiran Sistem', [
                Text('Persekitaran Pembangunan — UPP ONE | JAINJ', style: AppTypography.bodyMedium(isDark)),
                Text('Simbol — menunjukkan sumber data belum disambungkan, bukan nilai sifar atau pengesahan keselamatan.', style: AppTypography.bodySmall(isDark)),
              ]),
              if (accounts) ...[
                const SizedBox(height: 24),
                Text('Ringkasan Akaun Pengguna', style: AppTypography.headingMedium(isDark)),
                const SizedBox(height: 12),
                _cards([
                  _placeholder('Jumlah Akaun', Icons.people_outline),
                  _placeholder('Akaun Aktif', Icons.check_circle_outline),
                  _placeholder('Akaun Digantung', Icons.lock_outline),
                  _placeholder('Akaun Tidak Aktif', Icons.person_outline),
                  _placeholder('Menunggu Pengaktifan', Icons.access_time),
                  _placeholder('Profil Belum Lengkap', Icons.assignment_outlined),
                ]),
              ],
              if (manage) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Pengurusan Peranan', [
                  for (final label in ['Pentadbir Sistem', 'Ketua Unit', 'Pengurusan', 'Pegawai Teknikal', 'Pembantu Tadbir', 'Kewangan', 'Sokongan Operasi', 'Pemerhati'])
                    _metric(isDark, label),
                  Text('Bilangan mengikut peranan belum disambungkan. Satu akaun boleh mempunyai lebih daripada satu peranan.', style: AppTypography.bodySmall(isDark)),
                ]),
              ],
              if (audit) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Pemantauan Keselamatan', [
                  for (final label in ['Rekod Aktiviti Akaun', 'Perubahan Peranan', 'Penggantungan Akaun', 'Pemantauan Sesi Pengguna', 'Percubaan Akses Tidak Sah'])
                    _metric(isDark, label),
                  Text('Audit akaun individu tertakluk kepada kawalan akses sedia ada. Pemantauan keseluruhan belum tersedia.', style: AppTypography.bodySmall(isDark)),
                ]),
              ],
              if (accounts || audit) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Keutamaan Tindakan', [
                  if (accounts) ...[
                    _metric(isDark, 'Akaun menunggu pengaktifan'),
                    _metric(isDark, 'Profil kakitangan belum lengkap'),
                  ],
                  if (accounts && _allows(AccessModule.accounts, AccessAction.create))
                    _metric(isDark, 'Pendaftaran memerlukan semakan'),
                  if (audit) _metric(isDark, 'Isu keselamatan memerlukan perhatian'),
                ]),
              ],
              if (accounts || audit || settings || onOpenProfile != null) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Tindakan Pantas', [
                  if (accounts) ...[
                    OutlinedButton.icon(key: const Key('system_admin_open_staff'), onPressed: onOpenStaff, icon: const Icon(Icons.people_outline), label: const Text('Pengurusan Kakitangan')),
                    if (manage) Text('Pengurusan peranan tersedia melalui rekod kakitangan yang dibenarkan.', style: AppTypography.bodySmall(isDark)),
                    if (audit) Text('Semak rekod audit akaun individu melalui Pengurusan Kakitangan, tertakluk kepada kawalan akses.', style: AppTypography.bodySmall(isDark)),
                  ],
                  if (audit) _futureAction('Pemantauan Sistem'),
                  if (settings) _futureAction('Tetapan Sistem'),
                  if (onOpenProfile != null)
                    OutlinedButton.icon(key: const Key('system_admin_open_profile'), onPressed: onOpenProfile, icon: const Icon(Icons.person_outline), label: const Text('Profil Saya')),
                ]),
              ],
              const SizedBox(height: 24),
              Text('UPP ONE | JAINJ', textAlign: TextAlign.center, style: AppTypography.caption(isDark)),
            ],
          ),
        ),
      ),
    );
  }
}
