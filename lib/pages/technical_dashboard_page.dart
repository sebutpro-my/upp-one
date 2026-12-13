import 'package:material_ui/material_ui.dart';

import '../core/models/user_permission.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/app_stat_card.dart';
import '../widgets/app_status_badge.dart';

class TechnicalDashboardPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onOpenProfile;

  const TechnicalDashboardPage({
    super.key,
    required this.permissions,
    this.onOpenProfile,
  });

  bool _allows(AccessModule module) =>
      permissions.contains('${module.code}.view');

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
      if (_allows(AccessModule.correspondence))
        const AppStatCard(title: 'Surat Dalam Tindakan', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.mail_outline, tone: AppStatCardTone.info),
      if (_allows(AccessModule.tasks)) ...[
        const AppStatCard(title: 'Tugasan Aktif', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.assignment_outlined),
        const AppStatCard(title: 'Tugasan Tertunggak', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.warning_amber, tone: AppStatCardTone.warning),
      ],
      if (_allows(AccessModule.projects))
        const AppStatCard(title: 'Projek Seliaan', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.construction),
      if (_allows(AccessModule.documents))
        const AppStatCard(title: 'Fail dan Dokumen', value: '—', subtitle: 'Modul belum tersedia', icon: Icons.folder_open),
    ];
    final attention = <Widget>[
      if (_allows(AccessModule.correspondence)) _metric(isDark, 'Surat memerlukan tindakan'),
      if (_allows(AccessModule.tasks)) _metric(isDark, 'Tugasan hampir tamat tempoh'),
      if (_allows(AccessModule.projects)) _metric(isDark, 'Projek memerlukan semakan'),
    ];
    return SingleChildScrollView(
      key: const Key('technical_dashboard'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Utama / Dashboard', style: AppTypography.caption(isDark)),
              const SizedBox(height: 8),
              Text('Dashboard Kakitangan Teknikal', style: AppTypography.headingLarge(isDark)),
              const SizedBox(height: 8),
              Text('Ringkasan tugasan dan tanggungjawab anda.', style: AppTypography.bodyMedium(isDark)),
              const SizedBox(height: 12),
              const Align(alignment: Alignment.centerLeft, child: AppStatusBadge(label: 'Pembangunan Berperingkat', tone: AppStatusBadgeTone.info)),
              const SizedBox(height: 20),
              AppCard(child: Text('Simbol — menunjukkan sumber data belum tersedia, bukan nilai sifar.', style: AppTypography.bodySmall(isDark))),
              if (cards.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Ringkasan Tugasan Saya', style: AppTypography.headingMedium(isDark)),
                const SizedBox(height: 12),
                _cards(cards),
              ],
              if (attention.isNotEmpty) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Keutamaan Tindakan', attention),
              ],
              if (_allows(AccessModule.projects)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Pemantauan Projek Saya', [
                  for (final label in ['Dalam Pelaksanaan', 'Menunggu Tindakan', 'Hampir Tamat Kontrak', 'Selesai']) _metric(isDark, label),
                ]),
              ],
              if (_allows(AccessModule.finance)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Pemantauan Kewangan', [Text('Data kewangan dalam skop dibenarkan belum tersedia.', style: AppTypography.bodySmall(isDark))]),
              ],
              if (_allows(AccessModule.activities)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Aktiviti Terkini', [Text('Sumber aktiviti belum tersedia.', style: AppTypography.bodySmall(isDark))]),
              ],
              if (_allows(AccessModule.reports)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Laporan', [Text('Modul laporan belum tersedia.', style: AppTypography.bodySmall(isDark))]),
              ],
              if (onOpenProfile != null) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Tindakan Pantas', [
                  OutlinedButton.icon(key: const Key('technical_open_profile'), onPressed: onOpenProfile, icon: const Icon(Icons.person_outline), label: const Text('Profil Saya')),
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
