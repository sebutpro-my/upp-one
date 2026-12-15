import 'package:material_ui/material_ui.dart';

import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../runtime/correspondence_runtime.dart';
import '../models/correspondence_dashboard_navigation.dart';
import 'correspondence_list_page.dart';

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
  CorrespondenceDashboardDestination _destination =
      CorrespondenceDashboardDestination.dashboard;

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
      _destination = CorrespondenceDashboardDestination.dashboard;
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

  void _open(CorrespondenceDashboardDestination destination) {
    if (!mounted || _runtime?.isAvailable != true ||
        !destination.allows(widget.permissions)) {
      return;
    }
    setState(() => _destination = destination);
  }

  Widget _preview(bool isDark) {
    return ListView(
      key: ValueKey('correspondence_preview_${_destination.name}'),
      padding: const EdgeInsets.all(20),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _open(CorrespondenceDashboardDestination.dashboard),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Kembali ke Surat Menyurat'),
          ),
        ),
        const SizedBox(height: 12),
        Text(_destination.label, style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pratonton halaman', style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 8),
              const Text('Navigasi tersedia. Paparan data dan operasi surat '
                  'belum diaktifkan dalam build ini.'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metric(String label, IconData icon, bool isDark,
      CorrespondenceDashboardDestination destination) {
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
          TextButton(
            onPressed: () => _open(destination),
            child: const Text('Buka halaman'),
          ),
        ],
      ),
    );
  }

  Widget _action(String label, IconData icon,
      {CorrespondenceDashboardDestination? destination}) {
    return OutlinedButton.icon(
      onPressed: destination == null ? null : () => _open(destination),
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
    if (_runtime?.isAvailable != true ||
        !_destination.allows(widget.permissions)) {
      return const Center(child: Text('Akses surat menyurat tidak tersedia.'));
    }
    if (_destination != CorrespondenceDashboardDestination.dashboard) {
      if (_destination != CorrespondenceDashboardDestination.files) {
        return CorrespondenceListPage(
          key: ValueKey(_destination),
          destination: _destination,
          scope: _runtime!.scope,
          allowsAccess: () => mounted &&
              _runtime?.isAvailable == true &&
              _destination.allows(widget.permissions),
          onBack: () => _open(CorrespondenceDashboardDestination.dashboard),
        );
      }
      return _preview(isDark);
    }
    // Permission snapshot controls presentation only. No RPC is enabled.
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
          _metric('Surat Masuk', Icons.inbox, isDark, CorrespondenceDashboardDestination.incoming),
          _metric('Surat Keluar', Icons.send, isDark, CorrespondenceDashboardDestination.outgoing),
          _metric('Tindakan Saya', Icons.assignment, isDark, CorrespondenceDashboardDestination.myActions),
          _metric('Selesai', Icons.check_circle_outline, isDark, CorrespondenceDashboardDestination.completed),
        ]),
        const SizedBox(height: 20),
        Text('Tindakan Pantas', style: AppTypography.headingSmall(isDark)),
        const SizedBox(height: 8),
        const Text('Carian dan fail tersedia sebagai pratonton. Pendaftaran belum diaktifkan.'),
        const SizedBox(height: 12),
        _responsiveTiles([
          if (canCreate) _action('Daftar Surat Masuk', Icons.mail_outline),
          if (canCreate) _action('Daftar Surat Keluar', Icons.send),
          _action('Carian Surat', Icons.search, destination: CorrespondenceDashboardDestination.search),
          _action('Pengurusan Fail', Icons.folder_open, destination: CorrespondenceDashboardDestination.files),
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
