import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_dashboard_navigation.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';

/// Development-only filter form. Builds requests without executing them.
class CorrespondenceListPage extends StatefulWidget {
  final CorrespondenceDashboardDestination destination;
  final bool Function() allowsAccess;
  final VoidCallback onBack;

  const CorrespondenceListPage({
    super.key,
    required this.destination,
    required this.allowsAccess,
    required this.onBack,
  });

  @override
  State<CorrespondenceListPage> createState() => _CorrespondenceListPageState();
}

class _CorrespondenceListPageState extends State<CorrespondenceListPage> {
  final _search = TextEditingController();
  String _priority = '';
  String _status = '';
  String? _error;
  CorrespondenceRequest? _prepared;

  bool get _fixedCompleted =>
      widget.destination == CorrespondenceDashboardDestination.completed;

  static const _statusLabels = <LetterStatus, String>{
    LetterStatus.registered: 'Berdaftar',
    LetterStatus.awaitingMinutes: 'Menunggu minit',
    LetterStatus.awaitingAction: 'Menunggu tindakan',
    LetterStatus.inProgress: 'Dalam tindakan',
    LetterStatus.completed: 'Selesai',
    LetterStatus.cancelled: 'Dibatalkan',
    LetterStatus.draft: 'Draf',
    LetterStatus.underReview: 'Dalam semakan',
    LetterStatus.returned: 'Dikembalikan',
    LetterStatus.awaitingSignature: 'Menunggu tandatangan',
    LetterStatus.signed: 'Ditandatangani',
    LetterStatus.sent: 'Dihantar',
  };

  void _apply() {
    if (!widget.allowsAccess()) return;
    final search = _search.text.trim();
    if (search.runes.length > 200 ||
        search.runes.any((code) => code < 32 || (code >= 127 && code <= 159))) {
      setState(() {
        _prepared = null;
        _error = 'Carian mesti tidak melebihi 200 aksara dan tanpa aksara kawalan.';
      });
      return;
    }
    final direction = switch (widget.destination) {
      CorrespondenceDashboardDestination.incoming => LetterDirection.incoming,
      CorrespondenceDashboardDestination.outgoing => LetterDirection.outgoing,
      _ => null,
    };
    final request = CorrespondenceRequest.list(
      search: search.isEmpty ? null : search,
      direction: direction,
      status: _fixedCompleted ? LetterStatus.completed :
          (_status.isEmpty ? null : LetterStatus.values.byName(_status)),
      priority: _priority.isEmpty ? null : LetterPriority.values.byName(_priority),
      assignedToMe: widget.destination == CorrespondenceDashboardDestination.myActions,
    );
    setState(() {
      _error = null;
      _prepared = request;
    });
  }

  void _clear() {
    if (!widget.allowsAccess()) return;
    _search.clear();
    setState(() {
      _priority = '';
      _status = '';
      _error = null;
      _prepared = null;
    });
  }

  void _invalidatePreview() {
    setState(() {
      _prepared = null;
      _error = null;
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _choice(String label, String value, Map<String, String> options,
      ValueChanged<String?>? onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        DropdownButton<String>(
          isExpanded: true,
          value: value,
          items: [
            for (final entry in options.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Center(child: Text('Akses surat menyurat tidak tersedia.'));
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Kembali ke Surat Menyurat'),
          ),
        ),
        Text(widget.destination.label, style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 12),
        const Text('Mod pembangunan — carian menyediakan penapis sahaja. Tiada data operasi dibaca.'),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Carian & penapisan', style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Tajuk atau nombor rujukan / pendaftaran',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => _invalidatePreview(),
                onSubmitted: (_) => _apply(),
              ),
              const SizedBox(height: 12),
              _choice('Keutamaan', _priority, const {
                '': 'Semua keutamaan',
                'normal': 'Biasa',
                'urgent': 'Segera',
                'critical': 'Kritikal',
              }, (value) {
                if (value == null || !widget.allowsAccess()) return;
                setState(() => _priority = value);
                _invalidatePreview();
              }),
              const SizedBox(height: 12),
              _choice('Status', _fixedCompleted ? 'completed' : _status, {
                '': 'Semua status',
                for (final entry in _statusLabels.entries) entry.key.name: entry.value,
              }, _fixedCompleted ? null : (value) {
                if (value == null || !widget.allowsAccess()) return;
                setState(() => _status = value);
                _invalidatePreview();
              }),
              if (widget.destination == CorrespondenceDashboardDestination.myActions)
                const Text('Skop tetap: tugasan aktif yang ditetapkan kepada saya.'),
              if (_error != null) Text(_error!),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton(onPressed: _apply, child: const Text('Terapkan penapis')),
                  TextButton(onPressed: _clear, child: const Text('Set semula')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Senarai surat', style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 8),
              Text(_prepared == null
                  ? 'Paparan rekod belum diaktifkan.'
                  : 'Penapis disediakan. Permintaan tidak dihantar ke Supabase.'),
              const SizedBox(height: 8),
              const Text('Bilangan rekod: —'),
            ],
          ),
        ),
      ],
    );
  }
}
