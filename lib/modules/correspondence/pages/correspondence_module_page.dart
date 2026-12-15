import 'package:material_ui/material_ui.dart';

import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../runtime/correspondence_runtime.dart';

/// Development dashboard. No correspondence RPC is called from this page.
class CorrespondenceModulePage extends StatefulWidget {
  final AccessSessionIdentity identity;
  final bool Function() allowsAccess;
  final Set<String> permissions;

  const CorrespondenceModulePage({
    super.key,
    required this.identity,
    required this.allowsAccess,
    this.permissions = const <String>{},
  });

  @override
  State<CorrespondenceModulePage> createState() =>
      _CorrespondenceModulePageState();
}

class _CorrespondenceModulePageState extends State<CorrespondenceModulePage> {
  CorrespondenceRuntime? _runtime;

  @override
  void initState() {
    super.initState();
    _initializeRuntime();
  }

  void _initializeRuntime() {
    try {
      _runtime = CorrespondenceRuntime.foundation(
        identity: widget.identity,
        allowsAccess: () => mounted && widget.allowsAccess(),
      );
    } catch (_) {
      _runtime = null;
    }
  }

  @override
  void didUpdateWidget(covariant CorrespondenceModulePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.identity.matches(widget.identity) ||
        oldWidget.permissions.length != widget.permissions.length ||
        !oldWidget.permissions.containsAll(widget.permissions) ||
        _runtime?.isAvailable != true) {
      _releaseRuntime();
      _initializeRuntime();
    }
  }

  void _releaseRuntime() {
    final runtime = _runtime;
    _runtime = null;
    runtime?.invalidate();
    runtime?.dispose();
  }

  @override
  void dispose() {
    _releaseRuntime();
    super.dispose();
  }

  Widget _metric(String label, IconData icon, bool isDark) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon),
          const SizedBox(height: 8),
          Text(label, style: AppTypography.bodyMedium(isDark)),
          const SizedBox(height: 4),
          Text('—', style: AppTypography.headingLarge(isDark)),
          const Text('Data belum tersedia'),
        ],
      ),
    );
  }

  Widget _action(String label, IconData icon) {
    return OutlinedButton.icon(
      onPressed: null,
      icon: Icon(icon),
      label: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(label),
      ),
    );
  }

  Widget _responsiveTiles(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final width = constraints.maxWidth;
        final columns = width >= 920
            ? 4
            : width >= 440 ? 2 : 1;
        final tileWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_runtime?.isAvailable != true) {
      return const Center(child: Text('Akses surat menyurat tidak tersedia.'));
    }
    // Permission snapshot is for presentation only. No actions are enabled.
    final canCreate = widget.permissions.contains('correspondence.create');
    return ListView(
      key: const Key('correspondence_module_page'),
      padding: const EdgeInsets.all(20),
      children: [
        Text('Surat Menyurat', style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 8),
        Text('Pengurusan surat rasmi Unit Pembangunan & Penyelenggaraan',
            style: AppTypography.bodyMedium(isDark)),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Modul dalam pembangunan',
                  style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 8),
              const Text('Data operasi sebenar belum dibenarkan. Statistik '
                  'dan tindakan akan tersedia selepas pengesahan berkaitan.'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _responsiveTiles([
          _metric('Surat Masuk', Icons.inbox, isDark),
          _metric('Surat Keluar', Icons.send, isDark),
          _metric('Menunggu Tindakan', Icons.assignment, isDark),
          _metric('Selesai', Icons.check_circle_outline, isDark),
        ]),
        const SizedBox(height: 20),
        Text('Tindakan Pantas', style: AppTypography.headingSmall(isDark)),
        const SizedBox(height: 8),
        const Text('Fungsi berikut belum diaktifkan.'),
        const SizedBox(height: 12),
        _responsiveTiles([
          if (canCreate) _action('Daftar Surat Masuk', Icons.mail_outline),
          if (canCreate) _action('Daftar Surat Keluar', Icons.send),
          _action('Carian Surat', Icons.search),
          _action('Pengurusan Fail', Icons.folder_open),
          if (canCreate) _action('Daftar Fail', Icons.create_new_folder),
        ]),
        const SizedBox(height: 20),
        Text('Surat Terkini', style: AppTypography.headingSmall(isDark)),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            children: [
              const Icon(Icons.mail_outline, size: 32),
              const SizedBox(height: 8),
              Text('Paparan rekod belum diaktifkan',
                  style: AppTypography.bodyMedium(isDark),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ],
    );
  }
}
