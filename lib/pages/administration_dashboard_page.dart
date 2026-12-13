import 'package:material_ui/material_ui.dart';

import '../core/models/user_permission.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/app_stat_card.dart';
import '../widgets/app_status_badge.dart';

class AdministrationDashboardPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onOpenProfile;

  const AdministrationDashboardPage({
    super.key,
    required this.permissions,
    this.onOpenProfile,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!_allows(AccessModule.dashboard)) {
      return const SizedBox.shrink();
    }
    final cards = <Widget>[
      if (_allows(AccessModule.correspondence)) ...[
        const AppStatCard(title: 'Surat Masuk', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.mail_outline),
        const AppStatCard(title: 'Surat Keluar', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.send),
        const AppStatCard(title: 'Belum Didaftarkan', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.assignment_outlined),
        const AppStatCard(title: 'Menunggu Minit', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.warning_amber),
        const AppStatCard(title: 'Menunggu Penghantaran', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.send),
        const AppStatCard(title: 'Surat Diarkibkan', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.folder_open),
      ],
    ];
    return SingleChildScrollView(
      key: const Key('administration_dashboard'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Utama / Dashboard', style: AppTypography.caption(isDark)),
              const SizedBox(height: 8),
              Text('Dashboard Pembantu Tadbir', style: AppTypography.headingLarge(isDark)),
              const SizedBox(height: 8),
              Text('Ringkasan pengurusan surat, fail dan rekod pejabat.', style: AppTypography.bodyMedium(isDark)),
              const SizedBox(height: 12),
              const Align(alignment: Alignment.centerLeft, child: AppStatusBadge(label: 'Pembangunan Berperingkat', tone: AppStatusBadgeTone.info)),
              const SizedBox(height: 20),
              AppCard(child: Text('Simbol — menunjukkan sumber data belum tersedia, bukan nilai sifar.', style: AppTypography.bodySmall(isDark))),
              if (cards.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Ringkasan Surat Menyurat', style: AppTypography.headingMedium(isDark)),
                const SizedBox(height: 12),
                _cards(cards),
              ],
              if (_allows(AccessModule.documents)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Pengurusan Fail & Rekod', [
                  for (final label in ['Fail Berdaftar', 'Dokumen Dalam Tindakan', 'Dokumen Diarkibkan']) _metric(isDark, label),
                ]),
              ],
              if (_allows(AccessModule.tasks)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Tugasan Saya', [
                  _metric(isDark, 'Tugasan Aktif'),
                  _metric(isDark, 'Tugasan Tertunggak'),
                ]),
              ],
              if (_allows(AccessModule.activities)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Aktiviti Terkini', [Text('Sumber aktiviti belum tersedia.', style: AppTypography.bodySmall(isDark))]),
              ],
              if (_allows(AccessModule.reports)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Laporan', [Text('Modul laporan belum tersedia.', style: AppTypography.bodySmall(isDark))]),
              ],
              if (onOpenProfile != null ||
                  (_allows(AccessModule.correspondence) &&
                      _allows(AccessModule.correspondence, AccessAction.create)) ||
                  _allows(AccessModule.documents)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Tindakan Pantas', [
                  if (_allows(AccessModule.correspondence) &&
                      _allows(AccessModule.correspondence, AccessAction.create)) ...[
                    const OutlinedButton(onPressed: null, child: Text('Daftar Surat Masuk — Akan datang')),
                    const OutlinedButton(onPressed: null, child: Text('Daftar Surat Keluar — Akan datang')),
                  ],
                  if (_allows(AccessModule.documents))
                    const OutlinedButton(onPressed: null, child: Text('Carian Nombor Fail — Akan datang')),
                  if (_allows(AccessModule.documents) &&
                      _allows(AccessModule.documents, AccessAction.create))
                    const OutlinedButton(onPressed: null, child: Text('Daftar Fail Baharu — Akan datang')),
                  if (onOpenProfile != null)
                    OutlinedButton.icon(key: const Key('administration_open_profile'), onPressed: onOpenProfile, icon: const Icon(Icons.person_outline), label: const Text('Profil Saya')),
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
