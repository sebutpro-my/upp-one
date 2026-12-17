import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../controllers/correspondence_read_controllers.dart';
import '../models/correspondence_dashboard_navigation.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../repositories/supabase_correspondence_repository.dart';

/// Read-only dashboard. Counts are bounded by the first page.
class CorrespondenceLiveDashboard extends StatefulWidget {
  const CorrespondenceLiveDashboard({
    super.key,
    required this.scope,
    required this.allowsAccess,
    required this.onOpen,
  });

  final CorrespondenceReadScope scope;
  final bool Function() allowsAccess;
  final ValueChanged<CorrespondenceDashboardDestination> onOpen;

  @override
  State<CorrespondenceLiveDashboard> createState() =>
      _CorrespondenceLiveDashboardState();
}

class _CorrespondenceLiveDashboardState
    extends State<CorrespondenceLiveDashboard> {
  static const _destinations = [
    CorrespondenceDashboardDestination.incoming,
    CorrespondenceDashboardDestination.outgoing,
    CorrespondenceDashboardDestination.myActions,
    CorrespondenceDashboardDestination.completed,
  ];
  late final CorrespondenceReadScope _boundScope;
  late final Map<CorrespondenceDashboardDestination, CorrespondenceListController>
      _controllers;
  late final CorrespondenceListController _recent;
  late final Listenable _changes;

  bool get _allowed => mounted && identical(widget.scope, _boundScope) &&
      _boundScope.isCurrent && widget.allowsAccess();

  @override
  void initState() {
    super.initState();
    _boundScope = widget.scope;
    final scope = CorrespondenceReadScope(
      identity: _boundScope.identity,
      currentIdentity: _boundScope.currentIdentity,
      allowsAccess: () => _allowed,
    );
    final repository = SupabaseCorrespondenceRepository();
    _controllers = {
      for (final destination in _destinations)
        destination: CorrespondenceListController(scope, repository),
    };
    _recent = CorrespondenceListController(scope, repository);
    _changes = Listenable.merge([..._controllers.values, _recent]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_allowed) {
        unawaited(_refresh());
      }
    });
  }

  bool get _busy => [..._controllers.values, _recent].any(
      (controller) => controller.phase == CorrespondenceReadPhase.loading);

  Future<void> _refresh() async {
    if (!_allowed || _busy) {
      return;
    }
    await Future.wait<void>([
      for (final entry in _controllers.entries)
        entry.value.search((cursor) => CorrespondenceRequest.list(
          direction: switch (entry.key) {
            CorrespondenceDashboardDestination.incoming => LetterDirection.incoming,
            CorrespondenceDashboardDestination.outgoing => LetterDirection.outgoing,
            _ => null,
          },
          status: entry.key == CorrespondenceDashboardDestination.completed
              ? LetterStatus.completed : null,
          assignedToMe: entry.key == CorrespondenceDashboardDestination.myActions,
          cursor: cursor,
        )),
      _recent.search((cursor) => CorrespondenceRequest.list(limit: 5, cursor: cursor)),
    ]);
  }

  String _count(CorrespondenceListController controller) {
    if (!controller.canRead) {
      return 'Tidak tersedia';
    }
    return switch (controller.phase) {
      CorrespondenceReadPhase.idle => 'Belum dimuat',
      CorrespondenceReadPhase.loading => 'Memuatkan...',
      CorrespondenceReadPhase.failed => 'Gagal dimuat',
      CorrespondenceReadPhase.ready => controller.hasMore
          ? 'Lebih daripada ${controller.items.length}'
          : '${controller.items.length}',
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _recent.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _changes,
      builder: (context, _) {
        if (!_allowed) {
          return const Text('Akses dashboard tidak tersedia.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Ringkasan rekod sebenar'),
            const Text('Bilangan rekod aktif yang boleh diakses. '
                'Jika ada halaman tambahan, bilangan ditunjukkan sebagai had bawah.'),
            for (final entry in _controllers.entries)
              ListTile(
                title: Text(entry.key.label),
                subtitle: Text(_count(entry.value)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  if (_allowed) {
                    widget.onOpen(entry.key);
                  }
                },
              ),
            const Divider(),
            const Text('Surat terkini (maksimum 5)'),
            if (!_recent.canRead)
              const Text('Akses surat terkini tidak tersedia.')
            else if (_recent.phase == CorrespondenceReadPhase.loading)
              const Center(child: CircularProgressIndicator())
            else if (_recent.phase == CorrespondenceReadPhase.failed)
              const Text('Surat terkini gagal dimuatkan.')
            else if (_recent.phase == CorrespondenceReadPhase.idle)
              const Text('Surat terkini belum dimuatkan.')
            else if (_recent.items.isEmpty)
              const Text('Tiada surat terkini yang boleh diakses.')
            else
              for (final record in _recent.items)
                ListTile(
                  title: Text(record.subject),
                  subtitle: Text(record.registrationNumber ??
                      record.referenceNumber ?? 'Tiada nombor rujukan'),
                ),
            TextButton(
              onPressed: () {
                if (_allowed) {
                  widget.onOpen(CorrespondenceDashboardDestination.search);
                }
              },
              child: const Text('Lihat semua surat sebenar'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Muat semula ringkasan'),
            ),
          ],
        );
      },
    );
  }
}
