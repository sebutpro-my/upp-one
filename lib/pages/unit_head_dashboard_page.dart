
import 'package:material_ui/material_ui.dart';

import '../core/models/user_permission.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/app_stat_card.dart';
import '../widgets/app_status_badge.dart';

class UnitHeadDashboardPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onOpenStaff;
  final VoidCallback? onOpenProfile;

  const UnitHeadDashboardPage({
    super.key,
    required this.permissions,
    this.onOpenStaff,
    this.onOpenProfile,
  });

  bool _allows(AccessModule module) {
    return permissions.contains(
      '${module.code}.view',
    );
  }

  Widget _section({
    required bool isDark,
    required String title,
    required List<Widget> children,
  }) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppTypography.headingSmall(isDark),
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            children[i],
          ],
        ],
      ),
    );
  }

  Widget _notice(
    bool isDark,
    String message,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline,
          size: 20,
          color: AppColors.statusInfo(isDark),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: AppTypography.bodySmall(isDark),
          ),
        ),
      ],
    );
  }

  Widget _metricRow({
    required bool isDark,
    required String label,
    String value = '—',
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodyMedium(isDark),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: AppTypography.label(isDark),
        ),
      ],
    );
  }

  Widget _responsiveCards(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final columns = width >= 960
            ? 4
            : width >= 650
                ? 3
                : width >= 340
                    ? 2
                    : 1;

        final cardWidth =
            (width - ((columns - 1) * 12)) /
                columns;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: card,
              ),
          ],
        );
      },
    );
  }

  List<Widget> _summaryCards() {
    return [
      if (_allows(AccessModule.correspondence)) ...[
        const AppStatCard(
          title: 'Surat Masuk',
          value: '—',
          subtitle: 'Modul belum tersedia',
          icon: Icons.mail_outline,
          tone: AppStatCardTone.info,
        ),
        const AppStatCard(
          title: 'Surat Keluar',
          value: '—',
          subtitle: 'Modul belum tersedia',
          icon: Icons.send,
          tone: AppStatCardTone.info,
        ),
      ],
      if (_allows(AccessModule.tasks))
        const AppStatCard(
          title: 'Tugasan Aktif',
          value: '—',
          subtitle: 'Modul belum tersedia',
          icon: Icons.assignment_outlined,
        ),
      if (_allows(AccessModule.projects))
        const AppStatCard(
          title: 'Projek Aktif',
          value: '—',
          subtitle: 'Modul belum tersedia',
          icon: Icons.construction,
        ),
      if (_allows(AccessModule.documents))
        const AppStatCard(
          title: 'Fail dan Dokumen',
          value: '—',
          subtitle: 'Modul belum tersedia',
          icon: Icons.folder_open,
        ),
      if (_allows(AccessModule.activities))
        const AppStatCard(
          title: 'Aktiviti Unit',
          value: '—',
          subtitle: 'Modul belum tersedia',
          icon: Icons.event,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    if (!_allows(AccessModule.dashboard)) {
      return const SizedBox.shrink();
    }

    final cards = _summaryCards();

    final canViewStaff =
        _allows(AccessModule.accounts);

    final attentionRows = <Widget>[
      if (_allows(AccessModule.correspondence))
        _metricRow(
          isDark: isDark,
          label: 'Surat menunggu tindakan',
        ),
      if (_allows(AccessModule.tasks))
        _metricRow(
          isDark: isDark,
          label: 'Tugasan melebihi tempoh',
        ),
      if (_allows(AccessModule.projects))
        _metricRow(
          isDark: isDark,
          label: 'Projek memerlukan semakan',
        ),
    ];

    return SingleChildScrollView(
      key: const Key('unit_head_dashboard'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 1400,
          ),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              Text(
                'Utama / Dashboard',
                style: AppTypography.caption(isDark),
              ),
              const SizedBox(height: 8),
              Text(
                'Dashboard Ketua Unit',
                style:
                    AppTypography.headingLarge(isDark),
              ),
              const SizedBox(height: 8),
              Text(
                'Ringkasan pengurusan dan operasi '
                'Unit Pembangunan dan Penyelenggaraan.',
                style:
                    AppTypography.bodyMedium(isDark),
              ),
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: AppStatusBadge(
                  label: 'Pembangunan Berperingkat',
                  tone: AppStatusBadgeTone.info,
                ),
              ),
              const SizedBox(height: 20),
              AppCard(
                child: _notice(
                  isDark,
                  'Simbol — menunjukkan sumber data '
                  'belum tersedia, bukan nilai sifar.',
                ),
              ),
              if (cards.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Ringkasan Operasi',
                  style:
                      AppTypography.headingMedium(
                    isDark,
                  ),
                ),
                const SizedBox(height: 12),
                _responsiveCards(cards),
              ],
              if (attentionRows.isNotEmpty) ...[
                const SizedBox(height: 20),
                _section(
                  isDark: isDark,
                  title: 'Memerlukan Perhatian',
                  children: [
                    ...attentionRows,
                    _notice(
                      isDark,
                      'Pemantauan akan tersedia apabila '
                      'modul berkaitan dibangunkan.',
                    ),
                  ],
                ),
              ],
              if (_allows(AccessModule.finance)) ...[
                const SizedBox(height: 20),
                _section(
                  isDark: isDark,
                  title: 'Ringkasan Peruntukan',
                  children: [
                    _metricRow(
                      isDark: isDark,
                      label: 'Jumlah Peruntukan',
                      value: 'RM —',
                    ),
                    _metricRow(
                      isDark: isDark,
                      label: 'Jumlah Komitmen',
                      value: 'RM —',
                    ),
                    _metricRow(
                      isDark: isDark,
                      label: 'Jumlah Perbelanjaan',
                      value: 'RM —',
                    ),
                    const Divider(),
                    _metricRow(
                      isDark: isDark,
                      label: 'Baki Peruntukan',
                      value: 'RM —',
                    ),
                    _notice(
                      isDark,
                      'Data kewangan belum tersedia.',
                    ),
                  ],
                ),
              ],
              if (canViewStaff) ...[
                const SizedBox(height: 20),
                _section(
                  isDark: isDark,
                  title: 'Pemantauan Kakitangan',
                  children: [
                    _metricRow(
                      isDark: isDark,
                      label: 'Kakitangan',
                    ),
                    if (_allows(
                      AccessModule.tasks,
                    )) ...[
                      _metricRow(
                        isDark: isDark,
                        label: 'Tugasan Aktif',
                      ),
                      _metricRow(
                        isDark: isDark,
                        label: 'Tugasan Selesai',
                      ),
                      _metricRow(
                        isDark: isDark,
                        label: 'Tugasan Tertunggak',
                      ),
                    ],
                    _notice(
                      isDark,
                      'Ringkasan kakitangan belum '
                      'disambungkan kepada sumber data.',
                    ),
                  ],
                ),
              ],
              if (_allows(AccessModule.activities)) ...[
                const SizedBox(height: 20),
                _section(
                  isDark: isDark,
                  title: 'Aktiviti Terkini',
                  children: [
                    _notice(
                      isDark,
                      'Sumber aktiviti operasi '
                      'belum tersedia.',
                    ),
                  ],
                ),
              ],
              if (onOpenProfile != null ||
                  (canViewStaff &&
                      onOpenStaff != null)) ...[
                const SizedBox(height: 20),
                _section(
                  isDark: isDark,
                  title: 'Tindakan Pantas',
                  children: [
                    if (canViewStaff &&
                        onOpenStaff != null)
                      OutlinedButton.icon(
                        key: const Key(
                          'unit_head_open_staff',
                        ),
                        onPressed: onOpenStaff,
                        icon: const Icon(
                          Icons.people_outline,
                        ),
                        label: const Text(
                          'Pengurusan Kakitangan',
                        ),
                      ),
                    if (onOpenProfile != null)
                      OutlinedButton.icon(
                        key: const Key(
                          'unit_head_open_profile',
                        ),
                        onPressed: onOpenProfile,
                        icon: const Icon(
                          Icons.person_outline,
                        ),
                        label: const Text(
                          'Profil Saya',
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Text(
                'UPP ONE | JAINJ',
                textAlign: TextAlign.center,
                style:
                    AppTypography.caption(isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
