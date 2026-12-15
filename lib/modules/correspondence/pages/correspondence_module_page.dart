import 'package:material_ui/material_ui.dart';

import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../runtime/correspondence_runtime.dart';

/// Development entry point only. No record reads or writes are triggered.
class CorrespondenceModulePage extends StatefulWidget {
  final AccessSessionIdentity identity;
  final bool Function() allowsAccess;

  const CorrespondenceModulePage({
    super.key,
    required this.identity,
    required this.allowsAccess,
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
        _runtime?.isAvailable != true) {
      _releaseRuntime();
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_runtime?.isAvailable != true) {
      return const Center(child: Text('Akses surat menyurat tidak tersedia.'));
    }
    return ListView(
      key: const Key('correspondence_module_page'),
      padding: const EdgeInsets.all(20),
      children: [
        Text('Surat Menyurat', style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Modul dalam pembangunan',
                  style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 8),
              Text('Integrasi navigasi tersedia. Pendaftaran, carian dan '
                  'pengurusan surat akan diaktifkan selepas pembangunan '
                  'antaramuka dan pengesahan berkaitan.',
                  style: AppTypography.bodyMedium(isDark)),
              const SizedBox(height: 8),
              const Text('Penggunaan data operasi sebenar belum dibenarkan.'),
            ],
          ),
        ),
      ],
    );
  }
}
