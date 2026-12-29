// UPP ONE E2 — own completion receipts. No record or document navigation.
import 'package:material_ui/material_ui.dart';

import '../../../widgets/app_card.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../repositories/supabase_correspondence_repository.dart';
import 'correspondence_calendar_field.dart';

class CorrespondenceOwnHistoryPanel extends StatefulWidget {
  const CorrespondenceOwnHistoryPanel({
    super.key, required this.scope, required this.allowsAccess,
  });

  final CorrespondenceReadScope scope;
  final bool Function() allowsAccess;

  @override
  State<CorrespondenceOwnHistoryPanel> createState() => _HistoryState();
}

class _HistoryState extends State<CorrespondenceOwnHistoryPanel> {
  final _repository = SupabaseCorrespondenceRepository();
  List<OwnCompletedAssignment> _items = const [];
  CorrespondenceCursor? _cursor;
  bool _loaded = false;
  bool _busy = false;
  String? _error;

  bool get _allowed {
    try {
      return mounted && widget.scope.isCurrent && widget.allowsAccess();
    } catch (_) {
      return false;
    }
  }

  Future<void> _load({bool more = false}) async {
    if (!_allowed || _busy || (more && _cursor == null)) return;
    final scope = widget.scope;
    setState(() {
      _busy = true;
      _error = null;
      if (!more) {
        _items = const []; _cursor = null; _loaded = false;
      }
    });
    try {
      final page = await _repository.listOwnCompletedAssignments(
        CorrespondenceRequest.listOwnCompletedAssignments(cursor: more ? _cursor : null),
        expectedIdentity: scope.identity,
      );
      if (!_allowed || !identical(scope, widget.scope)) return;
      setState(() {
        _items = [..._items, ...page.items];
        _cursor = page.nextCursor;
        _loaded = true;
      });
    } catch (_) {
      if (_allowed && identical(scope, widget.scope)) {
        setState(() => _error = 'Sejarah tidak dapat dimuatkan. Cuba semula.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void didUpdateWidget(covariant CorrespondenceOwnHistoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.scope, widget.scope) || !_allowed) {
      _items = const []; _cursor = null; _loaded = false; _error = null;
    }
  }

  String _myt(String timestamp) {
    final local = DateTime.parse(timestamp).toUtc().add(const Duration(hours: 8));
    final iso = local.toIso8601String();
    return '${correspondenceDateDisplay(iso.substring(0, 10))} ${iso.substring(11, 16)} MYT';
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) return const SizedBox.shrink();
    return AppCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Sejarah Tugasan Saya'),
        const Text('Tugasan yang telah anda selesaikan. Kandungan surat, minit dan dokumen tidak dipaparkan.'),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _load(),
          icon: const Icon(Icons.history),
          label: Text(_loaded ? 'Muat semula sejarah' : 'Papar sejarah tugasan'),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) Text(_error!),
        if (_loaded && _items.isEmpty) const Text('Tiada tugasan selesai.'),
        for (final item in _items) ...[
          const Divider(),
          Text('Tugasan ${item.assignmentId.substring(0, 8)} — Selesai'),
          Text('Ditugaskan: ${_myt(item.assignedAt)}'),
          if (item.dueDate != null)
            Text('Tarikh sasaran: ${correspondenceDateDisplay(item.dueDate!)}'),
          Text('Diselesaikan: ${_myt(item.completedAt)}'),
          if (item.resolutionNotes != null) ...[
            const Text('Catatan penyelesaian sendiri'),
            SelectableText(item.resolutionNotes!),
          ],
        ],
        if (_cursor != null)
          OutlinedButton(onPressed: _busy ? null : () => _load(more: true),
            child: const Text('Muat lagi')),
      ],
    ));
  }
}
