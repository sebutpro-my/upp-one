import 'package:material_ui/material_ui.dart';

import '../core/models/user_permission.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';

class OperationalSupportDashboardPage extends StatelessWidget {
  final Set<String> permissions;
  final VoidCallback? onOpenProfile;

  /// Live task counts. When null, the original placeholders are shown.
  final Widget? taskSection;
  final VoidCallback? onOpenCorrespondence;

  const OperationalSupportDashboardPage({
    super.key,
    required this.permissions,
    this.onOpenProfile,
    this.taskSection,
    this.onOpenCorrespondence,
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!_allows(AccessModule.dashboard)) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      key: const Key('operational_support_dashboard'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Utama / Dashboard', style: AppTypography.caption(isDark)),
              const SizedBox(height: 8),
              Text('Dashboard Penghantar Surat', style: AppTypography.headingLarge(isDark)),
              const SizedBox(height: 8),
              Text('Rekod penghantaran surat dan akses tugasan harian anda.', style: AppTypography.bodyMedium(isDark)),
              const SizedBox(height: 12),
              if (_allows(AccessModule.correspondence)) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Penghantaran Surat', [
                  Text('Buka Surat Menyurat > Menunggu Penghantaran. Pilih surat keluar berdaftar dan rekod penghantaran selepas dihantar.',
                    style: AppTypography.bodyMedium(isDark)),
                  OutlinedButton.icon(
                    onPressed: onOpenCorrespondence,
                    icon: const Icon(Icons.send),
                    label: const Text('Buka Surat Menyurat'),
                  ),
                  const Text('Surat yang telah dihantar boleh disemak melalui Surat Keluar, status Dihantar.'),
                ]),
              ],
              if (taskSection != null) ...[
                const SizedBox(height: 24),
                taskSection!,
              ],
              if (_allows(AccessModule.tasks) && taskSection == null) ...[
                const SizedBox(height: 20),
                _section(isDark, 'Tugasan Saya', [
                  _metric(isDark, 'Tugasan Aktif'),
                  _metric(isDark, 'Tugasan Tertunggak'),
                  _metric(isDark, 'Tugasan Selesai'),
                ]),
              ],
              if (onOpenProfile != null) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(key: const Key('operational_support_open_profile'),
                  onPressed: onOpenProfile, icon: const Icon(Icons.person_outline),
                  label: const Text('Profil Saya')),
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
