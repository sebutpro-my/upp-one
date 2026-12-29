// UPP ONE — 3.5D-3/4/5. One inline editor for live correspondence workflow.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../widgets/app_card.dart';
import '../controllers/correspondence_live_mutation_controller.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_transaction_recovery.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../widgets/correspondence_calendar_field.dart';
import '../repositories/supabase_correspondence_repository.dart';

class CorrespondenceLiveWorkflowPanel extends StatefulWidget {
  const CorrespondenceLiveWorkflowPanel({
    super.key, required this.record, required this.workflow, required this.scope,
    required this.mutation, required this.allowsAction, required this.eligibleActions,
    required this.labels, required this.onReload,
  });

  final CorrespondenceRecord record;
  final CorrespondenceWorkflow workflow;
  final CorrespondenceReadScope scope;
  final CorrespondenceLiveMutationController? mutation;
  final bool Function(String) allowsAction;
  final List<String> Function() eligibleActions;
  final Map<String, String> labels;
  final Future<void> Function() onReload;

  @override
  State<CorrespondenceLiveWorkflowPanel> createState() => _PanelState();
}

class _PanelState extends State<CorrespondenceLiveWorkflowPanel> {
  final _repository = SupabaseCorrespondenceRepository();
  final _fields = <String, String>{};
  final _pics = <String>{};
  List<CorrespondenceAssignee> _assignees = const [];
  List<FileReference> _files = const [];
  String? _action;
  String? _assignmentId;
  String? _message;
  bool _busy = false;
  bool _loading = false;
  bool _confirmed = false;
  int _editorGeneration = 0;

  bool get _available => mounted && widget.scope.isCurrent &&
      widget.mutation?.canRead == true;
  bool get _released => correspondenceWorkflowWritesEnabled && _available;
  bool _eligible(String action) {
    try {
      return _released && widget.allowsAction(action) &&
          widget.eligibleActions().contains(action);
    } catch (_) {
      return false;
    }
  }
  bool get _idle => widget.mutation?.phase == CorrespondenceTransactionPhase.idle;

  @override
  void initState() {
    super.initState();
    widget.mutation?.addListener(_changed);
    _restoreDraft();
  }

  void _restoreDraft() {
    final mutation = widget.mutation;
    if (mutation == null) {
      return;
    }
    final draft = mutation.readWorkflowDraft(widget.record.id, widget.record.version);
    if (draft == null || !_idle) {
      return;
    }
    if (!_eligible(draft.action)) {
      mutation.clearWorkflowDraft();
      return;
    }
    ++_editorGeneration;
    _action = draft.action;
    _fields.addAll(draft.fields);
    _pics.addAll(draft.pics);
    _assignmentId = draft.assignmentId;
    // Always require a new explicit confirmation after rebuilding the editor.
    _confirmed = false;
    if (draft.action == 'assign') {
      _loading = true;
      final generation = _editorGeneration;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _editorGeneration &&
            _eligible('assign') && _idle) {
          unawaited(_loadAssignees(generation));
        }
      });
    } else if (const {'revoke', 'start', 'finish'}.contains(draft.action)) {
      if (!_eligibleAssignments(draft.action).any((a) => a.id == _assignmentId)) {
        _assignmentId = null;
      }
    }
  }

  void _saveDraft() {
    final action = _action;
    if (action == null || !_eligible(action) || !_idle || _busy) {
      return;
    }
    widget.mutation?.saveWorkflowDraft((
      recordId: widget.record.id,
      recordVersion: widget.record.version,
      action: action,
      fields: _fields,
      pics: _pics,
      assignmentId: _assignmentId,
    ));
  }

  void _cancelEditor() {
    widget.mutation?.clearWorkflowDraft();
    setState(_reset);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.mutation?.removeListener(_changed);
    _fields.clear();
    _pics.clear();
    super.dispose();
  }

  void _reset() {
    ++_editorGeneration;
    _action = null;
    _fields.clear();
    _pics.clear();
    _assignees = const [];
    _files = const [];
    _assignmentId = null;
    _loading = false;
    _confirmed = false;
  }

  bool _editing(String action) =>
      action == 'updateIncoming' || action == 'updateOutgoing';

  Future<void> _open(String action) async {
    if (!_eligible(action) || !_idle || _busy) return;
    setState(() {
      _reset();
      _message = null;
      _action = action;
      final r = widget.record;
      if (_editing(action)) {
        _fields.addAll({
          'subject': r.subject, 'sender': r.sender ?? '',
          'recipient': r.recipient ?? '', 'reference_number': r.referenceNumber ?? '',
          'letter_date': r.letterDate ?? '', 'category': r.category ?? '',
          'priority': r.priority.name, 'notes': r.notes ?? '',
        });
      } else if (action == 'dispatch') {
        _fields['method'] = 'hand_delivery';
        _fields['destination'] = r.recipient ?? '';
      }
      _loading = action == 'assign';
    });
    _saveDraft();
    if (action != 'assign') {
      return;
    }
    await _loadAssignees(_editorGeneration);
  }

  Future<void> _loadAssignees(int generation) async {
    const action = 'assign';
    try {
      final rows = await _repository.listAssignees(
        CorrespondenceRequest.listAssignees(), expectedIdentity: widget.scope.identity,
      );
      if (!mounted || generation != _editorGeneration || !_eligible(action)) return;
      final activeIds = widget.workflow.assignments.where((a) =>
          a.status == AssignmentStatus.pending || a.status == AssignmentStatus.inProgress)
          .map((a) => a.assigneeUserId).toSet();
      setState(() {
        _assignees = rows.where((a) => !activeIds.contains(a.userId)).toList();
        _pics.removeWhere((id) => !_assignees.any((a) => a.userId == id));
      });
      _saveDraft();
    } catch (_) {
      if (mounted && generation == _editorGeneration && _eligible(action)) {
        setState(() => _message = 'Senarai PIC tidak dapat dimuatkan.');
      }
    } finally {
      if (mounted && generation == _editorGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _searchFiles() async {
    final action = _action;
    if (action == null || !_editing(action) || !_eligible(action) || _loading) return;
    final generation = _editorGeneration;
    setState(() { _loading = true; _files = const []; _message = null; });
    try {
      final page = await _repository.listFiles(CorrespondenceRequest.listFiles(
        search: _optional('file_query'), limit: 30,
      ), expectedIdentity: widget.scope.identity);
      if (!mounted || generation != _editorGeneration || !_eligible(action)) return;
      setState(() {
        _files = page.items;
        if (page.hasMore) _message = 'Perincikan carian untuk melihat fail lain.';
        if (_files.isEmpty) _message = 'Tiada fail aktif sepadan.';
      });
    } catch (_) {
      if (mounted && generation == _editorGeneration && _eligible(action)) {
        setState(() => _message = 'Carian fail tidak dapat dimuatkan.');
      }
    } finally {
      if (mounted && generation == _editorGeneration) {
        setState(() => _loading = false);
      }
    }
  }

  String _text(String key, int max, {bool requiredValue = false}) {
    final v = (_fields[key] ?? '').trim();
    if ((requiredValue && v.isEmpty) || v.runes.length > max ||
        v.runes.contains(0)) {
      throw const FormatException('Invalid input');
    }
    return v;
  }
  String? _optional(String key, {int max = 4000}) {
    final v = _text(key, max);
    return v.isEmpty ? null : v;
  }

  List<CorrespondenceAssignment> _eligibleAssignments(String action) =>
      widget.workflow.assignments.where((a) {
        if (action == 'revoke') {
          return a.status == AssignmentStatus.pending ||
              a.status == AssignmentStatus.inProgress;
        }
        return a.assigneeUserId == widget.scope.identity.userId &&
            (action == 'start' ? a.status == AssignmentStatus.pending :
            a.status == AssignmentStatus.inProgress);
      }).toList();

  String _dispatchTimestamp() {
    final value = _text('dispatched_at', 16);
    final now = DateTime.now().toUtc();
    if (value.isEmpty) return now.toIso8601String();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$').hasMatch(value)) {
      throw const FormatException('Invalid dispatch time');
    }
    final local = DateTime.parse('${value.replaceFirst(' ', 'T')}:00Z');
    if (local.toIso8601String().substring(0, 16).replaceFirst('T', ' ') != value) {
      throw const FormatException('Invalid dispatch time');
    }
    final utc = local.subtract(const Duration(hours: 8));
    if (utc.isAfter(now)) throw const FormatException('Future dispatch time');
    return utc.toIso8601String();
  }

  CorrespondenceRequest _request(String action) {
    final r = widget.record;
    final id = r.id;
    final version = r.version;
    String instruction() => _text('instruction', 4000, requiredValue: true);
    switch (action) {
      case 'updateIncoming':
      case 'updateOutgoing':
        return CorrespondenceRequest.update(id: id, expectedVersion: version, changes: {
          'subject': _text('subject', 500, requiredValue: true),
          'sender': _text('sender', 500, requiredValue: true),
          'recipient': _text('recipient', 500, requiredValue: true),
          'reference_number': _optional('reference_number', max: 200),
          'letter_date': _optional('letter_date', max: 10),
          'category': _optional('category', max: 100),
          'priority': _fields['priority'],
          'notes': _optional('notes'),
          if (_fields.containsKey('file_reference_id'))
            'file_reference_id': _optional('file_reference_id', max: 36),
        });
      case 'submitIncoming':
      case 'submitOutgoing':
        return CorrespondenceRequest.submit(id: id, expectedVersion: version);
      case 'assign':
        if (!_pics.every((id) => _assignees.any((a) => a.userId == id))) {
          throw const FormatException('Invalid PIC');
        }
        return CorrespondenceRequest.assign(id: id, expectedVersion: version,
          instruction: instruction(), assigneeIds: _pics.toList(),
          dueDate: _optional('due_date', max: 10));
      case 'revoke':
      case 'start':
      case 'finish':
        final a = _eligibleAssignments(action).singleWhere((a) => a.id == _assignmentId);
        if (action == 'revoke') {
          return CorrespondenceRequest.revokeAssignment(id: id, expectedVersion: version,
            assignmentId: a.id, expectedAssignmentVersion: a.version, reason: instruction());
        }
        return CorrespondenceRequest.updateAssignment(id: id, expectedVersion: version,
          assignmentId: a.id, expectedAssignmentVersion: a.version,
          status: action == 'start' ? AssignmentStatus.inProgress : AssignmentStatus.completed,
          resolutionNotes: action == 'finish' ? instruction() : _optional('instruction'));
      case 'close':
        return CorrespondenceRequest.complete(id: id, expectedVersion: version,
          instruction: instruction());
      case 'return':
      case 'approve':
        return CorrespondenceRequest.review(id: id, expectedVersion: version,
          decision: action == 'return' ? ReviewDecision.returned : ReviewDecision.awaitingSignature,
          instruction: instruction());
      case 'sign':
        return CorrespondenceRequest.sign(id: id, expectedVersion: version,
          instruction: instruction());
      case 'registerSigned':
        return CorrespondenceRequest.registerSigned(id: id, expectedVersion: version,
          registrationNumber: _text('registration_number', 200, requiredValue: true));
      case 'dispatch':
        return CorrespondenceRequest.dispatch(id: id, expectedVersion: version,
          method: _fields['method'] ?? '', destination: _text('destination', 500, requiredValue: true),
          dispatchedAt: _dispatchTimestamp(),
          trackingReference: _optional('tracking_reference', max: 200), notes: _optional('notes'));
      default:
        throw const FormatException('Invalid action');
    }
  }

  Future<void> _submit() async {
    final action = _action;
    final mutation = widget.mutation;
    if (action == null || mutation == null || !_eligible(action) ||
        !_confirmed || !_idle || _busy || _loading) {
      return;
    }
    CorrespondenceRequest request;
    try {
      request = _request(action);
    } catch (_) {
      setState(() => _message = 'Semak semua medan dan pilihan yang diperlukan.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      if (!_eligible(action) || !_idle) return;
      final accepted = await mutation.submitWorkflow(request);
      if (!_available) return;
      setState(() {
        // A successfully claimed slot already discarded the draft. If the
        // controller refused before claiming, keep the editable inputs.
        if (accepted || !_idle) {
          _reset();
        } else {
          _confirmed = false;
        }
        if (!accepted) {
          _message = 'Permintaan tidak dapat disahkan. Semak status transaksi.';
        }
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _saveDraft();
      }
    }
  }

  Future<void> _reconcile(CorrespondenceTransactionSnapshot snapshot) async {
    final mutation = widget.mutation;
    if (!_available || mutation == null || _busy) return;
    setState(() => _busy = true);
    try {
      var conflictRead = false;
      if (snapshot.phase == CorrespondenceTransactionPhase.conflict) {
        final latest = await _repository.get(CorrespondenceRequest.get(widget.record.id),
          expectedIdentity: widget.scope.identity);
        conflictRead = snapshot.result != null && latest.version >= snapshot.result!.version;
        if (!conflictRead) throw StateError('Unverified conflict');
      }
      if (!_available || !mutation.acknowledgeWorkflow(widget.record.id,
          snapshot.generation, conflictRead: conflictRead)) {
        return;
      }
      await widget.onReload();
    } catch (_) {
      if (_available) setState(() => _message = 'Rekod belum dapat disahkan. Cuba muat semula.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String key, String label, int max, {int lines = 1}) =>
      TextFormField(
        initialValue: _fields[key] ?? '', maxLength: max, maxLines: lines,
        enabled: !_busy, decoration: InputDecoration(labelText: label),
        onChanged: (value) {
          _fields[key] = value;
          _saveDraft();
        },
      );

  Widget _calendar(String key, String label, {bool withTime = false}) =>
      CorrespondenceCalendarField(
        value: _fields[key] ?? '', label: label, withTime: withTime,
        canEdit: () => _action != null && _eligible(_action!) && _idle && !_busy,
        onChanged: (value) {
          if (_action == null || !_eligible(_action!) || !_idle || _busy) return;
          setState(() { _fields[key] = value; _confirmed = false; });
          _saveDraft();
        },
      );

  Widget _choice(String label, String? current, Map<String, String> values,
      ValueChanged<String?> changed) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      DropdownButton<String>(
        isExpanded: true, value: current,
        items: [for (final item in values.entries)
          DropdownMenuItem(value: item.key, child: Text(item.value, overflow: TextOverflow.ellipsis))],
        onChanged: _busy ? null : changed,
      ),
    ],
  );

  List<Widget> _editor(String action) {
    if (_editing(action)) {
      return [
        _field('subject', 'Tajuk', 500), _field('sender', 'Pengirim', 500),
        _field('recipient', 'Penerima', 500), _field('reference_number', 'No. rujukan', 200),
        _calendar('letter_date', 'Tarikh surat'),
        _field('category', 'Kategori', 100),
        _choice('Keutamaan', _fields['priority'], const {
          'normal': 'Biasa', 'urgent': 'Segera', 'critical': 'Kritikal',
        }, (v) {
          if (v != null) {
            setState(() => _fields['priority'] = v);
            _saveDraft();
          }
        }),
        _field('notes', 'Catatan', 4000, lines: 3),
        _field('file_query', 'Carian nombor fail / tajuk', 200),
        OutlinedButton(onPressed: _loading || _busy ? null : _searchFiles, child: const Text('Cari fail aktif')),
        if (_files.isNotEmpty)
          for (final f in _files)
            TextButton(onPressed: _busy ? null : () {
              setState(() {
                _fields['file_reference_id'] = f.id;
                _fields['file_display'] = f.fileNumber;
              });
              _saveDraft();
            }, child: Text('${f.fileNumber} — ${f.title}')),
        Text('Fail: ${_fields['file_display'] ?? 'Kekalkan fail asal'}'),
        TextButton(onPressed: _busy ? null : () {
          setState(() {
            _fields['file_reference_id'] = '';
            _fields['file_display'] = 'Tiada fail';
          });
          _saveDraft();
        }, child: const Text('Kosongkan pautan fail')),
      ];
    }
    if (action == 'registerSigned') return [_field('registration_number', 'No. pendaftaran', 200)];
    if (action == 'dispatch') {
      return [
        _choice('Kaedah penghantaran', _fields['method'], const {
          'hand_delivery': 'Serahan tangan', 'post': 'Pos', 'courier': 'Kurier',
          'email': 'E-mel', 'other': 'Lain-lain',
        }, (v) {
        if (v != null) {
          setState(() => _fields['method'] = v);
          _saveDraft();
        }
      }),
        _field('destination', 'Destinasi', 500), _field('tracking_reference', 'No. penjejakan (pilihan)', 200),
        _field('notes', 'Catatan (pilihan)', 4000, lines: 3),
        _calendar('dispatched_at', 'Tarikh / masa penghantaran (MYT)', withTime: true),
        const Text('Kosongkan masa untuk gunakan masa semasa. Bukti PDF belum tersedia.'),
      ];
    }
    return [
      if (action == 'assign') ...[
        if (_assignees.isEmpty && !_loading) const Text('Tiada PIC tersedia.'),
        for (final a in _assignees)
          CheckboxListTile(
            value: _pics.contains(a.userId), title: Text(a.fullName), subtitle: Text(a.positionLabel),
            onChanged: _busy ? null : (v) {
              setState(() {
                if (v == true && _pics.length < 16) {
                  _pics.add(a.userId);
                }
                if (v == false) {
                  _pics.remove(a.userId);
                }
              });
              _saveDraft();
            },
          ),
        _calendar('due_date', 'Tarikh sasaran (pilihan)'),
      ],
      if (const {'revoke', 'start', 'finish'}.contains(action))
        _choice('Penetapan PIC', _assignmentId, {
          for (final a in _eligibleAssignments(action)) a.id: a.instruction,
        }, (v) {
          setState(() => _assignmentId = v);
          _saveDraft();
        }),
      if (!const {'submitIncoming', 'submitOutgoing'}.contains(action))
        _field('instruction', action == 'start' ? 'Catatan (pilihan)' : 'Arahan / catatan', 4000, lines: 3),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.scope.isCurrent) return const SizedBox.shrink();
    final actions = widget.eligibleActions();
    final snapshot = widget.mutation?.workflowTransaction(widget.record.id);
    final phase = snapshot?.phase;
    final action = _action;
    return AppCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Tindakan workflow'),
        const Divider(),
        if (!correspondenceWorkflowWritesEnabled)
          const Text('Tindakan sebenar belum diaktifkan (release gate OFF).'),
        if (snapshot != null) ...[
          Text(switch (phase) {
            CorrespondenceTransactionPhase.dispatched => 'Permintaan sedang diproses.',
            CorrespondenceTransactionPhase.confirmed => 'Keputusan berjaya diterima daripada pelayan.',
            CorrespondenceTransactionPhase.conflict => 'Versi rekod berubah. Muat semula sebelum tindakan baharu.',
            CorrespondenceTransactionPhase.rejected => 'Permintaan ditolak oleh pelayan.',
            _ => 'Keputusan tidak pasti. Jangan ulang tindakan; rujuk pentadbir untuk semakan.',
          }),
          if (phase == CorrespondenceTransactionPhase.confirmed ||
              phase == CorrespondenceTransactionPhase.conflict ||
              phase == CorrespondenceTransactionPhase.rejected)
            OutlinedButton(onPressed: _busy ? null : () => _reconcile(snapshot),
              child: const Text('Sahkan dan muat semula')),
        ] else if (widget.mutation != null && !_idle)
          const Text('Transaksi lain masih belum diselesaikan.'),
        if (actions.isEmpty) const Text('Tiada tindakan sepadan dengan akses dan status semasa.'),
        for (final name in actions)
          OutlinedButton(onPressed: !_busy && _idle && _eligible(name)
              ? () => _open(name) : null, child: Text(widget.labels[name] ?? name)),
        if (action != null && _eligible(action) && _idle) ...[
          const Divider(),
          KeyedSubtree(key: ValueKey(_editorGeneration), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _editor(action),
          )),
          if (_loading || _busy) const Center(child: CircularProgressIndicator()),
          CheckboxListTile(
            title: Text('Saya mengesahkan tindakan: ${widget.labels[action]}'),
            value: _confirmed, onChanged: _busy ? null : (v) => setState(() => _confirmed = v == true),
          ),
          OutlinedButton(onPressed: _confirmed && !_busy && !_loading ? _submit : null,
            child: const Text('Sahkan dan hantar')),
          TextButton(onPressed: _busy ? null : _cancelEditor, child: const Text('Batal')),
        ],
        if (_message != null) Text(_message!),
      ],
    ));
  }
}
