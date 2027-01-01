import 'package:material_ui/material_ui.dart';

import '../core/models/user_permission.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/app_responsive_grid.dart';
import '../widgets/app_stat_card.dart';
import '../widgets/app_status_badge.dart';

class FinanceDashboardPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onOpenProfile;

  /// Live task counts. When null, the original placeholders are shown.
  final Widget? taskSection;

  /// Live finance summary. When null, the original placeholders are shown.
  final Widget? financeSection;
  final VoidCallback? onOpenFinance;

  const FinanceDashboardPage({
    super.key,
    required this.permissions,
    this.onOpenProfile,
    this.taskSection,
    this.financeSection,
    this.onOpenFinance,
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

  Widget _cards(List<Widget> cards) =>
      AppResponsiveGrid(children: cards);

  Widget _placeholder(String title, IconData icon) => AppStatCard(
        title: title,
        value: '—',
        subtitle: 'Modul belum tersedia',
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
    final finance = _allows(AccessModule.finance);
    final isLive = finance && financeSection != null;
    final projects = _allows(AccessModule.projects);
    final documents = _allows(AccessModule.documents);
    final canRegister = finance && projects && documents &&
        _allows(AccessModule.finance, AccessAction.create) &&
        _allows(AccessModule.documents, AccessAction.create);
    final canCreateFinance = finance &&
        _allows(AccessModule.finance, AccessAction.create);
    return SingleChildScrollView(
      key: const Key('finance_dashboard'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Utama / Dashboard', style: AppTypography.caption(isDark)),
              const SizedBox(height: 8),
              Text('Dashboard Pembantu Kewangan', style: AppTypography.headingLarge(isDark)),
              const SizedBox(height: 8),
              Text('Pengurusan peruntukan, inden dan pembayaran projek.', style: AppTypography.bodyMedium(isDark)),
              const SizedBox(height: 12),
              const Align(alignment: Alignment.centerLeft, child: AppStatusBadge(label: 'Pembangunan Berperingkat', tone: AppStatusBadgeTone.info)),
              const SizedBox(height: 20),
              if (!isLive) AppCard(child: Text('Simbol — menunjukkan sumber data belum tersedia, bukan nilai sifar.', style: AppTypography.bodySmall(isDark))),
              if (taskSection != null) ...[
                const SizedBox(height: 24),
                taskSection!,
              ],
              if (isLive) ...[
                const SizedBox(height: 24),
                Text('Kewangan ${DateTime.now().year}',
                    style: AppTypography.headingMedium(isDark)),
                const SizedBox(height: 12),
                financeSection!,
                if (onOpenFinance != null)
                  OutlinedButton.icon(
                    key: const Key('finance_open_module'),
                    onPressed: onOpenFinance,
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                    label: const Text('Buka Peruntukan & Kewangan'),
                  ),
              ],
              if (finance && !isLive) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Ringkasan Peruntukan', [
                  const AppStatCard(title: 'Jumlah Peruntukan Tahunan', value: 'RM —', subtitle: 'Modul belum tersedia', icon: Icons.account_balance_wallet_outlined),
                  const AppStatCard(title: 'Perbelanjaan', value: 'RM —', subtitle: 'Modul belum tersedia', icon: Icons.receipt_long),
                  const AppStatCard(title: 'Baki Peruntukan', value: 'RM —', subtitle: 'Modul belum tersedia', icon: Icons.account_balance_wallet_outlined),
                ]),
              ],
              if (finance && projects && documents && !isLive) ...[
                const SizedBox(height: 24),
                Text('Pengurusan Inden Kerja', style: AppTypography.headingMedium(isDark)),
                const SizedBox(height: 12),
                _cards([
                  _placeholder('Menunggu Dokumen', Icons.folder_open),
                  _placeholder('Menunggu Inden', Icons.access_time),
                  _placeholder('Inden Dikeluarkan', Icons.assignment_outlined),
                  _placeholder('PIC Belum Semak', Icons.notifications_none),
                ]),
                const SizedBox(height: 20),
                _section(isDark, 'Inden Kerja & Notifikasi PIC', [
                  Text('Akan datang: daftar Inden Kerja rasmi selepas dokumen kontraktor lengkap, lampirkan dokumen dan maklumkan PIC selepas rekod berjaya disimpan.', style: AppTypography.bodyMedium(isDark)),
                  if (canRegister) _futureAction('Simpan Inden & Maklumkan PIC'),
                ]),
                const SizedBox(height: 24),
                Text('Pengurusan Bayaran & EFT', style: AppTypography.headingMedium(isDark)),
                const SizedBox(height: 12),
                _cards([
                  _placeholder('Bayaran Dalam Tindakan', Icons.access_time),
                  _placeholder('Bayaran Selesai', Icons.check_circle_outline),
                  _placeholder('Menunggu EFT', Icons.assignment_outlined),
                  _placeholder('EFT Tersedia', Icons.receipt_long),
                ]),
                const SizedBox(height: 20),
                _section(isDark, 'EFT Bayaran & Notifikasi PIC', [
                  Text('Akan datang: daftar EFT selepas pelepasan bayaran disahkan melalui sumber rasmi. PIC yang dibenarkan boleh menyemak dan memuat turun dokumen mengikut rekod bayaran projek.', style: AppTypography.bodyMedium(isDark)),
                  Text('Sejarah bayaran kemajuan dan muktamad akan dikekalkan. UPP ONE tidak menjana Inden atau EFT rasmi.', style: AppTypography.bodySmall(isDark)),
                  if (canRegister) _futureAction('Simpan EFT & Maklumkan PIC'),
                ]),
                const SizedBox(height: 20),
                _section(isDark, 'Keutamaan Tindakan', [
                  for (final label in ['Dokumen kontraktor belum lengkap', 'Inden Kerja belum dikeluarkan', 'Dokumen bayaran belum lengkap', 'Bayaran selesai tetapi EFT belum tersedia']) _metric(isDark, label),
                ]),
              ],
              if (finance && !isLive) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Pemantauan Kewangan', [
                  for (final label in ['Komitmen Kontrak', 'Baki Komitmen', 'Peruntukan Belum Dikomitmen', 'Prestasi Perbelanjaan']) _metric(isDark, label),
                  Text('Pecahan kod peruntukan akan menggunakan rekod sebenar apabila modul kewangan tersedia.', style: AppTypography.bodySmall(isDark)),
                ]),
              ],
              if (onOpenProfile != null || finance || _allows(AccessModule.reports)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Tindakan Pantas', [
                  if (canRegister && !isLive) ...[
                    _futureAction('Daftar Inden Kerja'),
                    _futureAction('Daftar EFT Bayaran'),
                  ],
                  if (finance && projects && documents && !isLive) _futureAction('Semak Status Dokumen'),
                  if (canCreateFinance && !isLive) ...[
                    _futureAction('Daftar Peruntukan'),
                    _futureAction('Rekod Bayaran'),
                  ],
                  if (_allows(AccessModule.reports) && finance) _futureAction('Laporan Kewangan'),
                  if (onOpenProfile != null)
                    OutlinedButton.icon(key: const Key('finance_open_profile'), onPressed: onOpenProfile, icon: const Icon(Icons.person_outline), label: const Text('Profil Saya')),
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
