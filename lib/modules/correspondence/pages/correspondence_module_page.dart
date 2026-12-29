import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/config/correspondence_release_config.dart';
import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../runtime/correspondence_runtime.dart';
import '../models/correspondence_dashboard_navigation.dart';
import 'correspondence_list_page.dart';
import 'correspondence_live_list_page.dart';
import 'correspondence_live_file_page.dart';
import 'correspondence_live_incoming_form_page.dart';
import 'correspondence_live_outgoing_form_page.dart';
import 'correspondence_live_dashboard.dart';
import '../widgets/correspondence_own_history_panel.dart';
import 'correspondence_detail_page.dart';
import 'correspondence_file_management_page.dart';
import '../repositories/correspondence_simulated_file_references.dart';
import 'correspondence_incoming_form_page.dart';
import 'correspondence_outgoing_form_page.dart';
import '../repositories/correspondence_simulated_list.dart';
import '../repositories/correspondence_simulated_registration.dart';
import '../models/correspondence_models.dart';
import '../repositories/form_recovery_storage.dart';
import '../repositories/correspondence_form_recovery.dart';
import '../controllers/correspondence_pdf_preview_controller.dart';
import '../controllers/correspondence_transaction_recovery.dart';

/// Authorized live module. Simulation is available only in opted-in development builds.
class CorrespondenceModulePage extends StatefulWidget {
  final AccessSessionIdentity identity;
  final bool Function() allowsAccess;
  final Set<String> permissions;
  final bool Function(String)? allowsDocumentAction;
  final CorrespondencePdfPreviewController? pdfPreviewController;
  // Borrowed from ManagedSessionPage; this widget must not dispose it.
  final CorrespondenceTransactionRecovery? transactionRecovery;
  final bool Function()? allowsIncomingRegistration;
  final bool Function()? allowsOutgoingRegistration;
  final bool Function()? allowsFileUpdate;
  final bool Function()? allowsAssignment;
  final bool Function()? allowsPicAction;
  final bool Function()? allowsIncomingClosure;
  final bool Function(String)? allowsOutgoingAction;
  final bool Function(String)? allowsLiveWorkflowAction;

  const CorrespondenceModulePage({
    super.key,
    required this.identity,
    required this.allowsAccess,
    this.permissions = const <String>{},
    this.allowsDocumentAction,
    this.pdfPreviewController,
    this.transactionRecovery,
    this.allowsIncomingRegistration,
    this.allowsOutgoingRegistration,
    this.allowsFileUpdate,
    this.allowsAssignment,
    this.allowsPicAction,
    this.allowsIncomingClosure,
    this.allowsOutgoingAction,
    this.allowsLiveWorkflowAction,
  });

  @override
  State<CorrespondenceModulePage> createState() =>
      _CorrespondenceModulePageState();
}

class _CorrespondenceModulePageState extends State<CorrespondenceModulePage> {
  CorrespondenceRuntime? _runtime;
  SimulatedCorrespondenceRegistration? _registrationStore;
  List<FileReference> _files = [];
  List<JsonMap> _minutes = [];
  List<JsonMap> _outgoingHistory = [];
  CorrespondenceDashboardDestination? _liveDestination;
  String? _liveDetailId;
  bool _startCreatingFile = false;
  String? _detailId;
  bool _incomingFormOpen = false;
  bool _liveIncomingOpen = false;
  bool _liveOutgoingOpen = false;
  bool _outgoingFormOpen = false;
  static const subpageStorageKey = 'upp_one.correspondence.navigation.v1';

  // Explicit navigation or definitive access loss only. Never clear on dispose:
  // the Session Guard can dispose this page during a temporary recheck.
  void _clearPdfPreview() {
    final controller = widget.pdfPreviewController;
    if (controller?.recordId != null) controller!.clear();
  }

  void _clearSubpage() {
    widget.transactionRecovery?.clearSubpageNavigation();
    try {
      removeRecoveryValue(subpageStorageKey);
    } catch (_) {
      // Browser storage is optional.
    }
  }

  void _saveSubpage() {
    if (!mounted || _runtime?.isAvailable != true ||
        !widget.identity.isValid || !widget.allowsAccess()) {
      return;
    }
    try {
      final raw = jsonEncode({
        'user': widget.identity.userId,
        'session': widget.identity.sessionId,
        'detail_id': _detailId,
        'live_destination': _liveDestination == CorrespondenceDashboardDestination.files
            ? null : _liveDestination?.name,
        'live_detail_id': _liveDestination == CorrespondenceDashboardDestination.files
            ? null : _liveDetailId,
        'destination': _incomingFormOpen ? 'incomingForm' :
            _outgoingFormOpen ? 'outgoingForm' : _destination.name,
      });
      widget.transactionRecovery?.saveSubpageNavigation(widget.identity, raw);
      writeRecoveryValue(subpageStorageKey, raw);
    } catch (_) {
      // Browser storage is optional.
    }
  }

  void _restoreSubpage() {
    if (_runtime?.isAvailable != true || !widget.identity.isValid ||
        !widget.allowsAccess()) {
      return;
    }
    try {
      final raw = widget.transactionRecovery?.subpageNavigation(widget.identity) ??
          readRecoveryValue(subpageStorageKey);
      if (raw == null) {
        if (correspondenceSimulationEnabled) {
          _restoreFileEditorDestination();
        }
        return;
      }
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic> ||
          data['user'] != widget.identity.userId ||
          data['session'] != widget.identity.sessionId) {
        _clearSubpage();
        return;
      }
      final liveName = data['live_destination'];
      if (liveName != null) {
        for (final destination in _liveDestinations) {
          if (destination != CorrespondenceDashboardDestination.files &&
              destination.name == liveName &&
              _allowsLiveDestination(destination)) {
            final recordId = data['live_detail_id'];
            if (recordId != null) {
              if (recordId is! String) {
                _clearSubpage();
                return;
              }
              RpcJson.uuid(recordId);
              _liveDetailId = recordId;
            }
            _liveDestination = destination;
            return;
          }
        }
        _clearSubpage();
        return;
      }
      if (!correspondenceSimulationEnabled) {
        if (data['destination'] != CorrespondenceDashboardDestination.dashboard.name ||
            data['detail_id'] != null) {
          _clearSubpage();
        }
        return;
      }
      if (data['destination'] == 'incomingForm') {
        if (_canPreviewIncoming) {
          _incomingFormOpen = true;
        } else {
          _clearSubpage();
        }
        return;
      }
      if (data['destination'] == 'outgoingForm') {
        if (_canPreviewOutgoing) {
          _outgoingFormOpen = true;
        } else {
          _clearSubpage();
        }
        return;
      }
      for (final destination in CorrespondenceDashboardDestination.values) {
        if (destination != CorrespondenceDashboardDestination.dispatchQueue && destination.name == data['destination'] &&
            destination.allows(widget.permissions)) {
          _startCreatingFile = false;
          _destination = destination;
          final detailId = data['detail_id'];
          if (destination != CorrespondenceDashboardDestination.files &&
              detailId is String && _findRecord(detailId) != null) {
            _detailId = detailId;
            return;
          }
          if (destination == CorrespondenceDashboardDestination.dashboard) {
            _restoreFileEditorDestination();
          }
          return;
        }
      }
      _clearSubpage();
    } catch (_) {
      _clearSubpage();
    }
  }

  void _restoreFileEditorDestination() {
    if (!correspondenceSimulationEnabled ||
        !widget.permissions.contains('correspondence.view')) {
      return;
    }
    final draft = FileManagementRecovery.read(FileManagementRecovery.draft, widget.identity);
    if (draft == null) return;
    final allowed = draft['id'] == null
        ? widget.permissions.contains('correspondence.create') && (widget.allowsIncomingRegistration?.call() ?? false)
        : widget.permissions.contains('correspondence.update') && (widget.allowsFileUpdate?.call() ?? false);
    if (allowed) _destination = CorrespondenceDashboardDestination.files;
  }

  bool get _canPreviewIncoming => correspondenceSimulationEnabled && mounted &&
      _runtime?.isAvailable == true &&
      widget.permissions.contains('correspondence.view') &&
      widget.permissions.contains('correspondence.create');
  bool get _canPreviewOutgoing => _canPreviewIncoming;
  CorrespondenceDashboardDestination _destination =
      CorrespondenceDashboardDestination.dashboard;

  // Only retain a preview when the same record is restored and is eligible.
  void _reconcilePdfPreview() {
    final preview = widget.pdfPreviewController;
    final id = preview?.recordId;
    if (id != null && (_detailId != id || !_canPreviewDocumentUpload(id))) {
      _clearPdfPreview();
    }
  }

  @override
  void initState() {
    super.initState();
    _initializeRuntime();
    _restoreSubpage();
    _restoreLiveFilePage();
    _restoreLiveIncomingPage();
    _restoreLiveOutgoingPage();
    _reconcilePdfPreview();
  }

  void _restoreLiveFilePage() {
    if (_liveDestination != null) {
      return;
    }
    if (_runtime?.isAvailable == true && widget.allowsAccess() &&
        CorrespondenceDashboardDestination.files.allows(widget.permissions) &&
        widget.transactionRecovery?.filePageOpen(widget.identity) == true) {
      _destination = CorrespondenceDashboardDestination.dashboard;
      _detailId = null;
      _incomingFormOpen = false;
      _outgoingFormOpen = false;
      _liveDestination = CorrespondenceDashboardDestination.files;
    }
  }

  bool get _canLiveIncoming =>
      (correspondenceReleaseEnabled || correspondenceSimulationEnabled) && mounted &&
      _runtime?.isAvailable == true && _runtime?.liveMutation != null &&
      widget.transactionRecovery != null && widget.allowsAccess() &&
      widget.permissions.contains('correspondence.view') &&
      widget.permissions.contains('correspondence.create') &&
      widget.allowsIncomingRegistration?.call() == true;

  void _restoreLiveIncomingPage() {
    if (_liveDestination != null) {
      return;
    }
    if (_canLiveIncoming &&
        widget.transactionRecovery?.incomingPageOpen(widget.identity) == true) {
      _destination = CorrespondenceDashboardDestination.dashboard;
      _detailId = null;
      _incomingFormOpen = false;
      _outgoingFormOpen = false;
      _liveDestination = null;
      _liveOutgoingOpen = false;
      _liveIncomingOpen = true;
    }
  }

  void _openLiveIncoming() {
    if (!_canLiveIncoming) {
      return;
    }
    final recovery = widget.transactionRecovery!;
    recovery.openIncomingPage(widget.identity);
    if (!recovery.incomingPageOpen(widget.identity)) {
      return;
    }
    recovery.clearWorkflowDraft();
    _clearSubpage();
    _clearPdfPreview();
    setState(() {
      _destination = CorrespondenceDashboardDestination.dashboard;
      _detailId = null;
      _incomingFormOpen = false;
      _outgoingFormOpen = false;
      _liveDestination = null;
      _liveOutgoingOpen = false;
      _liveIncomingOpen = true;
    });
  }

  bool get _canLiveOutgoing =>
      (correspondenceReleaseEnabled || correspondenceSimulationEnabled) && mounted &&
      _runtime?.isAvailable == true && _runtime?.liveMutation != null &&
      widget.transactionRecovery != null && widget.allowsAccess() &&
      widget.permissions.contains('correspondence.view') &&
      widget.permissions.contains('correspondence.create') &&
      widget.allowsOutgoingRegistration?.call() == true;

  void _restoreLiveOutgoingPage() {
    if (_liveDestination != null || _liveIncomingOpen) {
      return;
    }
    if (_canLiveOutgoing &&
        widget.transactionRecovery?.outgoingPageOpen(widget.identity) == true) {
      _destination = CorrespondenceDashboardDestination.dashboard;
      _detailId = null;
      _incomingFormOpen = false;
      _outgoingFormOpen = false;
      _liveDestination = null;
      _liveIncomingOpen = false;
      _liveOutgoingOpen = true;
    }
  }

  void _openLiveOutgoing() {
    if (!_canLiveOutgoing) {
      return;
    }
    final recovery = widget.transactionRecovery!;
    recovery.openOutgoingPage(widget.identity);
    if (!recovery.outgoingPageOpen(widget.identity)) {
      return;
    }
    recovery.clearWorkflowDraft();
    _clearSubpage();
    _clearPdfPreview();
    setState(() {
      _destination = CorrespondenceDashboardDestination.dashboard;
      _detailId = null;
      _incomingFormOpen = false;
      _outgoingFormOpen = false;
      _liveDestination = null;
      _liveIncomingOpen = false;
      _liveOutgoingOpen = true;
    });
  }

  void _initializeRuntime() {
    try {
      _runtime = CorrespondenceRuntime.foundation(
        identity: widget.identity,
        allowsAccess: () => mounted && widget.allowsAccess(),
        transactionRecovery: widget.transactionRecovery,
      );
      if (!correspondenceSimulationEnabled) {
        // Clear only development fixture storage, not live session recovery.
        CorrespondenceFormRecovery.clearAll();
        SimulatedCorrespondenceRegistration.clearRecovery();
        _files = [];
        _minutes = [];
        _outgoingHistory = [];
        return;
      }
      _files = createSimulatedFileReferences().toList();
      final saved = FileManagementRecovery.read(FileManagementRecovery.catalogue, widget.identity);
      if (saved != null) {
        try {
          final rows = saved['records'] as List;
          _files = rows.map(FileReference.fromJson).toList();
        } catch (_) { FileManagementRecovery.clear(FileManagementRecovery.catalogue); }
      }
      _minutes = [];
      _outgoingHistory = [];
      final minutes = FileManagementRecovery.read(
          FileManagementRecovery.assignments, widget.identity);
      if (minutes != null) {
        try {
          _minutes = (minutes['records'] as List).map(RpcJson.object).toList();
          for (final minute in _minutes) {
            RpcJson.uuid(RpcJson.text(minute, 'record_id'));
            RpcJson.text(minute, 'instruction');
            RpcJson.timestamp(RpcJson.text(minute, 'created_at'));
            RpcJson.list(minute['pics'], (value) => value as String);
            RpcJson.optionalDate(minute, 'due');
          }
        } catch (_) {
          _minutes = [];
          FileManagementRecovery.clear(FileManagementRecovery.assignments);
        }
      }
      if (minutes != null) {
        try {
          final events = minutes['outgoing_history'];
          if (events is List) {
            _outgoingHistory = events.map(RpcJson.object).toList();
            for (final event in _outgoingHistory) {
              RpcJson.uuid(RpcJson.text(event, 'record_id'));
              RpcJson.timestamp(RpcJson.text(event, 'created_at'));
              RpcJson.text(event, 'notes');
              if (!const ['under_review', 'returned', 'awaiting_signature',
                'signed', 'sent'].contains(event['status'])) {
                throw StateError('Invalid simulated status');
              }
            }
          }
        } catch (_) {
          _outgoingHistory = [];
        }
      }
      // Explicit, independent fixtures for the two simulation roles.
      for (final fixture in <JsonMap>[
        {'record_id': '00000000-0000-4000-8000-000000000030',
          'instruction': 'Semak tapak dan sediakan laporan simulasi.',
          'pics': ['Pegawai Simulasi A'], 'due': null,
          'created_at': '2026-12-01T01:00:00Z'},
        {'record_id': '00000000-0000-4000-8000-000000000032',
          'instruction': 'Sediakan laporan semakan simulasi.',
          'pics': ['Pegawai Simulasi A'], 'due': null,
          'created_at': '2026-12-01T01:00:00Z', 'action_steps': 2,
          'action_notes': 'Laporan simulasi telah disediakan.',
          'action_at': '2026-12-01T02:00:00Z'},
      ]) {
        if (!_minutes.any((row) => row['record_id'] == fixture['record_id'])) {
          _minutes.add(fixture);
        }
      }
      _registrationStore = SimulatedCorrespondenceRegistration(
        identity: widget.identity,
      );
    } catch (_) {
      _runtime = null;
    }
  }

  @override
  void didUpdateWidget(covariant CorrespondenceModulePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.identity.matches(widget.identity) ||
        !identical(oldWidget.transactionRecovery, widget.transactionRecovery) ||
        oldWidget.permissions.length != widget.permissions.length ||
        !oldWidget.permissions.containsAll(widget.permissions) ||
        _runtime?.isAvailable != true) {
      final identityChanged = !oldWidget.identity.matches(widget.identity);
      final permissionsChanged =
          oldWidget.permissions.length != widget.permissions.length ||
          !oldWidget.permissions.containsAll(widget.permissions);
      if (identityChanged || permissionsChanged) {
        oldWidget.transactionRecovery?.clearFilePage();
        oldWidget.transactionRecovery?.clearIncomingPage();
        oldWidget.transactionRecovery?.clearOutgoingPage();
        oldWidget.transactionRecovery?.clearWorkflowDraft();
        oldWidget.transactionRecovery?.clearSubpageNavigation();
        _clearPdfPreview();
        SimulatedCorrespondenceRegistration.clearRecovery();
        FileManagementRecovery.clearAll();
        _clearSubpage();
      }
      _liveDestination = null;
      _liveDetailId = null;
      _liveIncomingOpen = false;
      _liveOutgoingOpen = false;
      _detailId = null;
      _incomingFormOpen = false;
      _outgoingFormOpen = false;
      _destination = CorrespondenceDashboardDestination.dashboard;
      _releaseRuntime();
      _initializeRuntime();
      _restoreSubpage();
      _restoreLiveFilePage();
      _restoreLiveIncomingPage();
      _restoreLiveOutgoingPage();
      _reconcilePdfPreview();
    }
  }

  bool _persistFiles(List<FileReference> records) {
    if (!mounted || _runtime?.isAvailable != true || !widget.allowsAccess()) return false;
    final saved = FileManagementRecovery.save(FileManagementRecovery.catalogue, widget.identity, {
      'records': records.map((r) => <String, Object?>{
        'id': r.id, 'file_number': r.fileNumber, 'title': r.title,
        'is_active': r.isActive, 'created_at': r.createdAt,
        'updated_at': r.updatedAt, 'version': r.version,
      }).toList(),
    });
    if (saved) {
      setState(() => _files = List<FileReference>.of(records));
    }
    return saved;
  }

  void _releaseRuntime() {
    _registrationStore?.dispose();
    _registrationStore = null;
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
    if (!correspondenceSimulationEnabled || !mounted ||
        _runtime?.isAvailable != true || !destination.allows(widget.permissions)) {
      return;
    }
    _clearPdfPreview();
    setState(() {
      _detailId = null;
      _incomingFormOpen = false;
      _outgoingFormOpen = false;
      _startCreatingFile = false;
      _destination = destination;
    });
    _saveSubpage();
  }

  static const _liveDestinations = [
    CorrespondenceDashboardDestination.incoming,
    CorrespondenceDashboardDestination.outgoing,
    CorrespondenceDashboardDestination.myActions,
    CorrespondenceDashboardDestination.completed,
    CorrespondenceDashboardDestination.search,
    CorrespondenceDashboardDestination.files,
    CorrespondenceDashboardDestination.dispatchQueue,
  ];

  bool _allowsLiveDestination(CorrespondenceDashboardDestination destination) =>
      destination.allows(widget.permissions) &&
      (destination != CorrespondenceDashboardDestination.dispatchQueue ||
          (correspondenceReleaseEnabled &&
           widget.allowsLiveWorkflowAction?.call('dispatch') == true));

  void _openLiveRead(CorrespondenceDashboardDestination destination) {
    if (!mounted || !widget.allowsAccess() ||
        _runtime?.isAvailable != true ||
        !_allowsLiveDestination(destination) ||
        !_liveDestinations.contains(destination)) {
      return;
    }
    _clearPdfPreview();
    final recovery = widget.transactionRecovery;
    recovery?.clearWorkflowDraft();
    recovery?.clearIncomingPage();
    recovery?.clearOutgoingPage();
    if (destination == CorrespondenceDashboardDestination.files) {
      recovery?.openFilePage(widget.identity);
    } else {
      recovery?.clearFilePage();
    }
    setState(() {
      _liveDestination = destination;
      _liveDetailId = null;
    });
    _saveSubpage();
  }

  // Synthetic persona A is the sample "my actions" identity, never an auth user.
  List<JsonMap> _snapshot() {
    final base = _registrationStore!.snapshot();
    final rows = <String, JsonMap>{for (final row in base) row['id'] as String: row};
    for (final id in _minutes.map((m) => m['record_id'] as String).toSet()) {
      final record = findSimulatedCorrespondence(id, base);
      if (record == null) continue;
      final history = _history(id);
      final closed = history.any((m) => m['closed_at'] != null);
      final started = history.any((m) => _steps(m) > 0);
      final status = closed ? LetterStatus.completed : started
          ? LetterStatus.inProgress : record.status == LetterStatus.awaitingMinutes
          ? LetterStatus.awaitingAction : record.status;
      final timestamps = history.expand((m) => [m['created_at'],
        m['action_at'], m['closed_at']]).whereType<String>().toList()
        ..sort((a, b) => DateTime.parse(a).compareTo(DateTime.parse(b)));
      rows[id] = <String, Object?>{
        'id': record.id, 'direction': rpcEnumValue(record.direction),
        'registration_number': record.registrationNumber,
        'reference_number': record.referenceNumber,
        'file_reference_id': record.fileReferenceId, 'subject': record.subject,
        'letter_date': record.letterDate, 'received_date': record.receivedDate,
        'outgoing_date': record.outgoingDate, 'category': record.category,
        'priority': rpcEnumValue(record.priority),
        'visibility': rpcEnumValue(record.visibility), 'status': rpcEnumValue(status),
        'created_at': record.createdAt, 'updated_at': timestamps.last,
        'version': record.version + history.length +
            history.fold<int>(0, (total, m) => total + _steps(m) +
              (m['closed_at'] == null ? 0 : 1)), 'archived_at': record.archivedAt,
        'sender': record.sender, 'recipient': record.recipient, 'notes': record.notes,
        'created_by': record.createdBy,
        'simulation_assigned_to_me': !closed && history.any((m) =>
            (m['pics'] as List).contains('Pegawai Simulasi A') && _steps(m) < 2),
      };
    }
    for (final id in _outgoingHistory.map((e) => e['record_id'] as String).toSet()) {
      final record = findSimulatedCorrespondence(id, base);
      if (record == null || record.direction != LetterDirection.outgoing) continue;
      final events = _outgoingEvents(id);
      rows[id] = <String, Object?>{
        'id': record.id, 'direction': 'outgoing',
        'registration_number': record.registrationNumber,
        'reference_number': record.referenceNumber,
        'file_reference_id': record.fileReferenceId, 'subject': record.subject,
        'letter_date': record.letterDate, 'received_date': record.receivedDate,
        'outgoing_date': events.last['status'] == 'sent'
            ? (events.last['created_at'] as String).substring(0, 10) : record.outgoingDate,
        'category': record.category, 'priority': rpcEnumValue(record.priority),
        'visibility': rpcEnumValue(record.visibility), 'status': events.last['status'],
        'created_at': record.createdAt, 'updated_at': events.last['created_at'],
        'version': record.version + events.length, 'archived_at': record.archivedAt,
        'sender': record.sender, 'recipient': record.recipient, 'notes': record.notes,
        'created_by': record.createdBy,
      };
    }
    return rows.values.toList();
  }

  List<JsonMap> _outgoingEvents(String id) =>
      _outgoingHistory.where((e) => e['record_id'] == id).toList();

  bool _canOutgoing(String operation) {
    final permission = switch (operation) {
      'return' => 'correspondence.review',
      'approve' => 'correspondence.approve',
      'submit' || 'sign' || 'send' => 'correspondence.update',
      _ => '',
    };
    return mounted && _runtime?.isAvailable == true && widget.allowsAccess() &&
        permission.isNotEmpty && widget.permissions.contains(permission) &&
        (operation != 'approve' || widget.permissions.contains('correspondence.review')) &&
        widget.allowsOutgoingAction?.call(operation) == true;
  }

  String? _updateOutgoing(String id, int version, String operation, String notes) {
    if (!_canOutgoing(operation)) return 'Akses tindakan tidak tersedia.';
    final record = _findRecord(id);
    if (record == null || record.version != version || record.isArchived ||
        record.direction != LetterDirection.outgoing) {
      return 'Rekod berubah atau tidak tersedia.';
    }
    final nextStatus = switch (operation) {
      'submit' when record.status == LetterStatus.draft ||
          record.status == LetterStatus.returned => 'under_review',
      'return' when record.status == LetterStatus.underReview => 'returned',
      'approve' when record.status == LetterStatus.underReview => 'awaiting_signature',
      'sign' when record.status == LetterStatus.awaitingSignature => 'signed',
      'send' when record.status == LetterStatus.signed => 'sent',
      _ => null,
    };
    if (nextStatus == null) return 'Peralihan status tidak sah.';
    final text = notes.trim();
    if (text.runes.length > 4000 || text.isEmpty) {
      return 'Masukkan catatan (maksimum 4000 aksara).';
    }
    final next = <JsonMap>[..._outgoingHistory, {
      'record_id': id, 'status': nextStatus, 'notes': text,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }];
    if (!FileManagementRecovery.save(FileManagementRecovery.assignments,
        widget.identity, {'records': _minutes, 'outgoing_history': next})) {
      return 'Tindakan tidak dapat disimpan dalam sesi pelayar.';
    }
    if (nextStatus == 'sent') _clearPdfPreview();
    setState(() => _outgoingHistory = next);
    return null;
  }

  List<JsonMap> _history(String id) =>
      _minutes.where((m) => m['record_id'] == id).toList();

  int _steps(JsonMap row) => switch (row['action_steps']) {
    1 => 1, 2 => 2, _ => 0,
  };

  bool get _canPic => mounted && _runtime?.isAvailable == true &&
      widget.allowsAccess() && widget.permissions.contains('correspondence.update') &&
      widget.allowsPicAction?.call() == true;

  bool get _canClose => mounted && _runtime?.isAvailable == true &&
      widget.allowsAccess() && widget.permissions.contains('correspondence.review') &&
      widget.allowsIncomingClosure?.call() == true;

  bool _allCompleted(List<JsonMap> history) => history.isNotEmpty &&
      history.every((m) => _steps(m) == 2 && (m['pics'] as List).length == 1 &&
          (m['pics'] as List).contains('Pegawai Simulasi A'));

  String? _updateIncoming(String id, int version, String operation, String notes) {
    final closing = operation == 'close';
    if (closing ? !_canClose : !_canPic) return 'Akses tindakan tidak tersedia.';
    final record = _findRecord(id);
    if (record == null || record.version != version || record.isArchived ||
        record.direction != LetterDirection.incoming ||
        !const [LetterStatus.awaitingAction, LetterStatus.inProgress].contains(record.status)) {
      return 'Rekod berubah atau status tidak membenarkan tindakan.';
    }
    final text = notes.trim();
    if (text.runes.length > 4000 || (operation != 'start' && text.isEmpty)) {
      return 'Masukkan catatan tindakan (maksimum 4000 aksara).';
    }
    final history = _history(id);
    final stamp = DateTime.now().toUtc().toIso8601String();
    JsonMap target;
    JsonMap replacement;
    if (closing) {
      if (record.status != LetterStatus.inProgress || !_allCompleted(history)) {
        return 'Semua PIC mesti menyelesaikan tugasan terlebih dahulu.';
      }
      target = history.last;
      replacement = {...target, 'closure_instruction': text, 'closed_at': stamp};
    } else {
      final own = history.where((m) => (m['pics'] as List).contains('Pegawai Simulasi A')).toList();
      if (own.length != 1) return 'Tugasan Simulasi A tidak tersedia.';
      target = own.single;
      final steps = _steps(target);
      if (!((operation == 'start' && steps == 0) ||
          (operation == 'finish' && steps == 1))) {
        return 'Peralihan tindakan tidak sah.';
      }
      replacement = {...target, 'action_steps': steps + 1,
        'action_notes': text, 'action_at': stamp};
    }
    final next = <JsonMap>[for (final row in _minutes)
      if (identical(row, target)) replacement else row];
    if (!FileManagementRecovery.save(FileManagementRecovery.assignments,
        widget.identity, {'records': next, 'outgoing_history': _outgoingHistory})) {
      return 'Tindakan tidak dapat disimpan dalam sesi pelayar.';
    }
    if (closing) _clearPdfPreview();
    setState(() => _minutes = next);
    return null;
  }

  String? _assign(String id, int version, String instruction,
      List<String> pics, String due) {
    if (!mounted || _runtime?.isAvailable != true || !widget.allowsAccess() ||
        !widget.permissions.contains('correspondence.assign') ||
        widget.allowsAssignment?.call() != true) {
      return 'Akses penetapan tidak tersedia.';
    }
    final record = _findRecord(id);
    if (record == null || record.version != version || record.isArchived ||
        record.direction != LetterDirection.incoming ||
        !const [LetterStatus.awaitingMinutes, LetterStatus.awaitingAction,
          LetterStatus.inProgress].contains(record.status)) {
      return 'Rekod berubah atau status tidak membenarkan penetapan.';
    }
    const names = ['Pegawai Simulasi A', 'Pegawai Simulasi B', 'Pegawai Simulasi C'];
    if (instruction.trim().isEmpty || instruction.runes.length > 4000 ||
        pics.isEmpty || pics.toSet().length != pics.length ||
        !pics.every(names.contains)) {
      return 'Maklumat minit atau PIC tidak sah.';
    }
    try {
      if (due.isNotEmpty) RpcJson.date(due);
    } catch (_) {
      return 'Tarikh sasaran tidak sah.';
    }
    if (_history(id).any((m) => (m['pics'] as List).any(pics.contains))) {
      return 'PIC sudah mempunyai penetapan aktif pada surat ini.';
    }
    final next = <JsonMap>[..._minutes, {
      'record_id': id, 'instruction': instruction.trim(), 'pics': pics.toList(),
      'due': due.isEmpty ? null : due,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }];
    if (!FileManagementRecovery.save(FileManagementRecovery.assignments,
        widget.identity, {'records': next, 'outgoing_history': _outgoingHistory})) {
      return 'Minit tidak dapat disimpan dalam sesi pelayar.';
    }
    setState(() => _minutes = next);
    return null;
  }

  CorrespondenceRecord? _findRecord(String id) {
    if (!correspondenceSimulationEnabled || _runtime?.isAvailable != true ||
        !widget.allowsAccess() || !widget.permissions.contains('correspondence.view')) {
      return null;
    }
    try {
      return findSimulatedCorrespondence(id, _snapshot());
    } catch (_) {
      return null;
    }
  }

  bool _canViewDocuments(String recordId) {
    try {
      return mounted &&
          _runtime?.isAvailable == true &&
          widget.allowsAccess() &&
          _detailId == recordId &&
          _findRecord(recordId) != null &&
          widget.permissions.contains('correspondence.view') &&
          widget.permissions.contains('documents.view') &&
          widget.allowsDocumentAction?.call('documents.view') == true;
    } catch (_) {
      return false;
    }
  }

  bool _canPreviewDocumentUpload(String recordId) {
    try {
      if (!_canViewDocuments(recordId)) return false;
      final record = _findRecord(recordId);
      if (record == null || record.isArchived ||
          record.status == LetterStatus.cancelled ||
          record.status == LetterStatus.completed ||
          record.status == LetterStatus.sent) {
        return false;
      }
      return widget.permissions.contains('documents.create') &&
          widget.permissions.contains('correspondence.update') &&
          widget.allowsDocumentAction?.call('documents.create') == true &&
          widget.allowsDocumentAction?.call('correspondence.update') == true;
    } catch (_) {
      return false;
    }
  }

  void _openDetail(CorrespondenceRecord record) {
    if (!mounted || _findRecord(record.id) == null) {
      return;
    }
    if (_detailId != record.id) _clearPdfPreview();
    setState(() => _detailId = record.id);
    _saveSubpage();
  }

  void _closeDetail() {
    if (!mounted) {
      return;
    }
    _clearPdfPreview();
    setState(() => _detailId = null);
    _saveSubpage();
  }

  Widget _metric(String label, IconData icon, bool isDark,
      CorrespondenceDashboardDestination destination, int? count) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon),
          const SizedBox(height: 8),
          Text(label, style: AppTypography.bodyMedium(isDark)),
          const SizedBox(height: 4),
          Text(count?.toString() ?? '—', style: AppTypography.headingLarge(isDark)),
          Text(count == null ? 'Data simulasi tidak tersedia' : 'Rekod simulasi'),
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
    if (_liveIncomingOpen) {
      final runtime = _runtime!;
      final recovery = widget.transactionRecovery;
      final mutation = runtime.liveMutation;
      if (!_canLiveIncoming || recovery == null || mutation == null) {
        return const Center(child: Text('Akses pendaftaran tidak tersedia.'));
      }
      return CorrespondenceLiveIncomingFormPage(
        key: ValueKey(runtime.scope),
        scope: runtime.scope,
        mutation: mutation,
        recovery: recovery,
        allowsAccess: () => _liveIncomingOpen && _canLiveIncoming &&
            identical(_runtime, runtime) &&
            identical(widget.transactionRecovery, recovery),
        onBack: () {
          if (mounted) {
            recovery.clearIncomingPage();
            setState(() => _liveIncomingOpen = false);
          }
        },
      );
    }
    if (_liveOutgoingOpen) {
      final runtime = _runtime!;
      final recovery = widget.transactionRecovery;
      final mutation = runtime.liveMutation;
      if (!_canLiveOutgoing || recovery == null || mutation == null) {
        return const Center(child: Text('Akses pendaftaran tidak tersedia.'));
      }
      return CorrespondenceLiveOutgoingFormPage(
        key: ValueKey(runtime.scope),
        scope: runtime.scope,
        mutation: mutation,
        recovery: recovery,
        allowsAccess: () => _liveOutgoingOpen && _canLiveOutgoing &&
            identical(_runtime, runtime) &&
            identical(widget.transactionRecovery, recovery),
        onBack: () {
          if (mounted) {
            recovery.clearOutgoingPage();
            setState(() => _liveOutgoingOpen = false);
          }
        },
      );
    }
    final liveDestination = _liveDestination;
    if (liveDestination != null) {
      final runtime = _runtime!;
      if (liveDestination == CorrespondenceDashboardDestination.files) {
        return CorrespondenceLiveFilePage(
          key: ValueKey(runtime.scope),
          scope: runtime.scope,
          mutation: runtime.liveMutation,
          recovery: widget.transactionRecovery,
          allowsAccess: () => mounted &&
              identical(_runtime, runtime) && runtime.isAvailable &&
              widget.allowsAccess() && _liveDestination == liveDestination &&
              _allowsLiveDestination(liveDestination),
          allowsCreate: () => mounted &&
              identical(_runtime, runtime) && runtime.isAvailable &&
              widget.allowsAccess() && _liveDestination == liveDestination &&
              widget.permissions.contains('correspondence.create') &&
              widget.allowsIncomingRegistration?.call() == true,
          allowsUpdate: () => mounted &&
              identical(_runtime, runtime) && runtime.isAvailable &&
              widget.allowsAccess() && _liveDestination == liveDestination &&
              widget.permissions.contains('correspondence.update') &&
              widget.allowsFileUpdate?.call() == true,
          onBack: () {
            if (mounted) {
              widget.transactionRecovery?.clearFilePage();
              setState(() {
                _liveDestination = null;
                _liveDetailId = null;
              });
              _saveSubpage();
            }
          },
        );
      }
      return CorrespondenceLiveListPage(
        key: ValueKey((runtime.scope, liveDestination)),
        destination: liveDestination,
        initialDetailId: _liveDetailId,
        onDetailChanged: (id) {
          if (mounted && identical(_runtime, runtime) &&
              runtime.isAvailable && widget.allowsAccess() &&
              _liveDestination == liveDestination &&
              _allowsLiveDestination(liveDestination)) {
            if (_liveDetailId != id) {
              widget.transactionRecovery?.clearWorkflowDraft();
            }
            _liveDetailId = id;
            _saveSubpage();
          }
        },
        scope: runtime.scope,
        liveMutation: runtime.liveMutation,
        allowsAccess: () => mounted &&
            identical(_runtime, runtime) && runtime.isAvailable &&
            widget.allowsAccess() && _liveDestination == liveDestination &&
            _allowsLiveDestination(liveDestination),
        allowsDocumentAction: (permission) => mounted &&
            identical(_runtime, runtime) && runtime.isAvailable &&
            widget.allowsAccess() && _liveDestination == liveDestination &&
            _allowsLiveDestination(liveDestination) &&
            widget.permissions.contains(permission) &&
            widget.allowsDocumentAction?.call(permission) == true,
        allowsLiveWorkflowAction: (operation) => mounted &&
            identical(_runtime, runtime) && runtime.isAvailable &&
            widget.allowsAccess() && _liveDestination == liveDestination &&
            _allowsLiveDestination(liveDestination) &&
            widget.allowsLiveWorkflowAction?.call(operation) == true,
        onBack: () {
          if (mounted) {
            widget.transactionRecovery?.clearWorkflowDraft();
            setState(() {
              _liveDestination = null;
              _liveDetailId = null;
            });
            _saveSubpage();
          }
        },
      );
    }
    final detailId = _detailId;
    if (correspondenceSimulationEnabled && detailId != null) {
      return CorrespondenceDetailPage(
        key: ValueKey(detailId),
        record: _findRecord(detailId),
        identity: widget.identity,
        pdfPreviewController: widget.pdfPreviewController,
        allowsDocumentView: () => _canViewDocuments(detailId),
        allowsDocumentPreview: () => _canPreviewDocumentUpload(detailId),
        minutes: _history(detailId),
        outgoingHistory: _outgoingEvents(detailId),
        allowsOutgoingAction: _canOutgoing,
        onOutgoingAction: (version, operation, notes) =>
            _updateOutgoing(detailId, version, operation, notes),
        allowsPicAction: () => _canPic,
        allowsIncomingClosure: () => _canClose,
        onIncomingAction: (version, operation, notes) =>
            _updateIncoming(detailId, version, operation, notes),
        onAssign: (version, instruction, pics, due) =>
            _assign(detailId, version, instruction, pics, due),
        allowsAssignment: () => mounted &&
            _runtime?.isAvailable == true && widget.allowsAccess() &&
            widget.permissions.contains('correspondence.assign') &&
            (widget.allowsAssignment?.call() ?? false),
        allowsAccess: () => mounted && _findRecord(detailId) != null,
        onBack: _closeDetail,
      );
    }
    if (correspondenceSimulationEnabled && _outgoingFormOpen) {
      if (!_canPreviewOutgoing) {
        return const Center(child: Text('Akses pendaftaran tidak tersedia.'));
      }
      return CorrespondenceOutgoingFormPage(
        fileReferences: List<FileReference>.unmodifiable(
          _files.where((file) => file.isActive),
        ),
        allowsAccess: () => _canPreviewOutgoing && _outgoingFormOpen,
        scope: _runtime!.scope,
        registrationStore: _registrationStore!,
        allowsRegistration: () => _canPreviewOutgoing &&
            (widget.allowsOutgoingRegistration?.call() ?? false),
        onBack: () => _open(CorrespondenceDashboardDestination.dashboard),
      );
    }
    if (correspondenceSimulationEnabled && _incomingFormOpen) {
      if (!_canPreviewIncoming) {
        return const Center(child: Text('Akses pendaftaran tidak tersedia.'));
      }
      return CorrespondenceIncomingFormPage(
        allowsAccess: () => _canPreviewIncoming && _incomingFormOpen,
        scope: _runtime!.scope,
        registrationStore: _registrationStore!,
        allowsRegistration: () => _canPreviewIncoming &&
            (widget.allowsIncomingRegistration?.call() ?? false),
        onBack: () {
          if (mounted) {
            _open(CorrespondenceDashboardDestination.dashboard);
          }
        },
      );
    }
    if (correspondenceSimulationEnabled &&
        _destination != CorrespondenceDashboardDestination.dashboard) {
      if (_destination != CorrespondenceDashboardDestination.files) {
        return CorrespondenceListPage(
          key: ValueKey(_destination),
          destination: _destination,
          scope: _runtime!.scope,
          additionalRecords: _snapshot,
          onOpenRecord: _openDetail,
          allowsAccess: () => mounted &&
              _runtime?.isAvailable == true &&
              _destination.allows(widget.permissions),
          onBack: () => _open(CorrespondenceDashboardDestination.dashboard),
        );
      }
      return CorrespondenceFileManagementPage(
        records: _files,
        identity: widget.identity,
        persistRecords: _persistFiles,
        startCreating: _startCreatingFile,
        allowsAccess: () => mounted && _runtime?.isAvailable == true &&
            widget.allowsAccess() && widget.permissions.contains('correspondence.view'),
        allowsCreate: () => mounted && _runtime?.isAvailable == true &&
            widget.permissions.contains('correspondence.create') &&
            (widget.allowsIncomingRegistration?.call() ?? false),
        allowsUpdate: () => mounted && _runtime?.isAvailable == true &&
            widget.permissions.contains('correspondence.update') &&
            (widget.allowsFileUpdate?.call() ?? false),
        onBack: () => _open(CorrespondenceDashboardDestination.dashboard),
      );
    }
    // Local fixtures only. Never use the production runtime repository here.
    SimulatedCorrespondenceDashboard? summary;
    if (correspondenceSimulationEnabled) {
      try {
        summary = SimulatedCorrespondenceDashboard.load(
          additionalRecords: _snapshot(),
        );
      } catch (_) {
        summary = null;
      }
    }
    if (_runtime?.isAvailable != true) {
      return const Center(child: Text('Akses surat menyurat tidak tersedia.'));
    }
    // Permission snapshot controls presentation only. No RPC is enabled.
    final canCreate = widget.permissions.contains('correspondence.create');
    final liveMutation = _runtime!.liveMutation;
    return ListView(
      key: const Key('correspondence_module_page'),
      padding: const EdgeInsets.all(20),
      children: [
        Text('Surat Menyurat', style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 8),
        Text('Pengurusan surat rasmi Unit Pembangunan & Penyelenggaraan',
            style: AppTypography.bodyMedium(isDark)),
        const SizedBox(height: 16),
        if (liveMutation != null)
          AnimatedBuilder(
            animation: liveMutation,
            builder: (context, _) {
              if (_runtime?.isAvailable != true || !widget.allowsAccess()) {
                return const SizedBox.shrink();
              }
              final snapshot = liveMutation.workflowTransaction();
              if (snapshot == null) return const SizedBox.shrink();
              final phase = snapshot.phase;
              final id = snapshot.request.params['p_id'];
              return AppCard(child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(switch (phase) {
                    CorrespondenceTransactionPhase.confirmed => isPicCompletion(snapshot)
                        ? 'Tugasan PIC berjaya diselesaikan. Semak Sejarah Tugasan Saya.'
                        : 'Tindakan surat telah disahkan oleh pelayan.',
                    CorrespondenceTransactionPhase.rejected => 'Tindakan surat telah ditolak oleh pelayan.',
                    CorrespondenceTransactionPhase.conflict => 'Rekod berubah. Buka semula rekod berkenaan.',
                    CorrespondenceTransactionPhase.dispatched => 'Transaksi surat sedang diproses.',
                    _ => 'Keputusan transaksi tidak pasti. Jangan ulang tindakan; rujuk pentadbir.',
                  }),
                  if (id is String &&
                      (phase == CorrespondenceTransactionPhase.confirmed ||
                       phase == CorrespondenceTransactionPhase.rejected))
                    TextButton(
                      onPressed: () => liveMutation.acknowledgeWorkflow(
                        id, snapshot.generation, conflictRead: false,
                      ),
                      child: const Text('Akui keputusan transaksi'),
                    ),
                ],
              ));
            },
          ),
        if (correspondenceSimulationEnabled) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Modul dalam pembangunan',
                    style: AppTypography.headingSmall(isDark)),
                const SizedBox(height: 8),
                const Text('MOD SIMULASI — Statistik, surat terkini dan borang di bawah '
                    'menggunakan data rekaan sahaja. Bacaan sebenar tersedia secara berasingan.'),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Dashboard Surat Menyurat',
                  style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 8),
              const Text(correspondenceReleaseEnabled
                  ? 'Rekod rasmi dan tindakan mengikut kebenaran akaun anda.'
                  : 'Rekod rasmi mengikut akses akaun anda. '
                      'Pendaftaran dan tindakan belum diaktifkan.'),
              const SizedBox(height: 12),
              CorrespondenceLiveDashboard(
                key: ValueKey(_runtime!.scope),
                scope: _runtime!.scope,
                allowsAccess: () => mounted &&
                    _runtime?.isAvailable == true && widget.allowsAccess() &&
                    _liveDestination == null && !_liveIncomingOpen && !_liveOutgoingOpen && _detailId == null &&
                    !_incomingFormOpen && !_outgoingFormOpen &&
                    _destination == CorrespondenceDashboardDestination.dashboard &&
                    widget.permissions.contains('correspondence.view'),
                onOpen: _openLiveRead,
              ),
              const Divider(),
              if (correspondenceReleaseEnabled &&
                  widget.allowsPicAction?.call() == true)
                CorrespondenceOwnHistoryPanel(
                  key: ValueKey(_runtime!.scope),
                  scope: _runtime!.scope,
                  allowsAccess: () => mounted && _runtime?.isAvailable == true &&
                      widget.allowsAccess() && widget.allowsPicAction?.call() == true,
                ),
              if (_canLiveIncoming) ...[
                OutlinedButton.icon(
                  onPressed: _openLiveIncoming,
                  icon: const Icon(Icons.mail_outline),
                  label: const Text(correspondenceSimulationEnabled
                      ? 'Daftar Surat Masuk (sebenar)' : 'Daftar Surat Masuk'),
                ),
                const SizedBox(height: 8),
              ],
              if (_canLiveOutgoing) ...[
                OutlinedButton.icon(
                  onPressed: _openLiveOutgoing,
                  icon: const Icon(Icons.send),
                  label: const Text(correspondenceSimulationEnabled
                      ? 'Daftar Surat Keluar (sebenar)' : 'Daftar Surat Keluar'),
                ),
                const SizedBox(height: 8),
              ],
              for (final destination in _liveDestinations)
                if (_allowsLiveDestination(destination))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton.icon(
                    onPressed: widget.allowsAccess() &&
                            _allowsLiveDestination(destination)
                        ? () => _openLiveRead(destination)
                        : null,
                    icon: const Icon(Icons.search),
                    label: Text(correspondenceSimulationEnabled
                        ? "${destination.label} (sebenar)" : destination.label),
                  ),
                ),
            ],
          ),
        ),
        if (correspondenceSimulationEnabled) ...[
          const SizedBox(height: 20),
          Text('Dashboard Simulasi', style: AppTypography.headingSmall(isDark)),
          const SizedBox(height: 12),
          _responsiveTiles([
            _metric('Surat Masuk', Icons.inbox, isDark, CorrespondenceDashboardDestination.incoming,
                summary?.counts[CorrespondenceDashboardDestination.incoming]),
            _metric('Surat Keluar', Icons.send, isDark, CorrespondenceDashboardDestination.outgoing,
                summary?.counts[CorrespondenceDashboardDestination.outgoing]),
            _metric('Tindakan Saya (Simulasi A)', Icons.assignment, isDark, CorrespondenceDashboardDestination.myActions,
                summary?.counts[CorrespondenceDashboardDestination.myActions]),
            _metric('Selesai', Icons.check_circle_outline, isDark, CorrespondenceDashboardDestination.completed,
                summary?.counts[CorrespondenceDashboardDestination.completed]),
          ]),
          const SizedBox(height: 20),
          Text('Tindakan Pantas', style: AppTypography.headingSmall(isDark)),
          const SizedBox(height: 8),
          const Text('Carian menggunakan data simulasi. Pendaftaran surat masuk tersedia dalam simulasi sementara. Statistik merangkumi rekod baharu sepanjang sesi modul.'),
          const SizedBox(height: 12),
          _responsiveTiles([
            if (canCreate) OutlinedButton.icon(
              onPressed: () {
                if (_canPreviewIncoming) {
                  _clearPdfPreview();
                  setState(() {
                    _incomingFormOpen = true;
                    _outgoingFormOpen = false;
                  });
                  _saveSubpage();
                }
              },
              icon: const Icon(Icons.mail_outline),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Daftar Surat Masuk'),
              ),
            ),
            if (canCreate) OutlinedButton.icon(
              onPressed: _canPreviewOutgoing ? () {
                final saved = FileManagementRecovery.read(
                  FileManagementRecovery.catalogue, widget.identity,
                );
                List<FileReference>? latest;
                if (saved != null) {
                  try {
                    latest = (saved['records'] as List)
                        .map(FileReference.fromJson).toList();
                  } catch (_) {
                    // Keep the current session catalogue if decoding fails.
                  }
                }
                _clearPdfPreview();
                setState(() {
                  _files = latest ?? _files;
                  _incomingFormOpen = false;
                  _outgoingFormOpen = true;
                });
                _saveSubpage();
              } : null,
              icon: const Icon(Icons.send),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Daftar Surat Keluar'),
              ),
            ),
            _action('Carian Surat', Icons.search, destination: CorrespondenceDashboardDestination.search),
            _action('Pengurusan Fail', Icons.folder_open, destination: CorrespondenceDashboardDestination.files),
            if (canCreate && (widget.allowsIncomingRegistration?.call() ?? false))
              OutlinedButton.icon(
                onPressed: () {
                  _open(CorrespondenceDashboardDestination.files);
                  if (mounted && _destination == CorrespondenceDashboardDestination.files) {
                    setState(() => _startCreatingFile = true);
                  }
                },
                icon: const Icon(Icons.create_new_folder),
                label: const Text('Daftar Fail'),
              ),
          ]),
          const SizedBox(height: 20),
          Text('Surat Terkini', style: AppTypography.headingSmall(isDark)),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (summary == null)
                  const Text('Statistik simulasi tidak dapat dimuatkan.')
                else if (summary.recent.isEmpty)
                  const Text('Tiada surat simulasi.')
                else
                  for (final record in summary.recent) ...[
                    TextButton(
                      onPressed: () => _openDetail(record),
                      child: Text(record.subject, style: AppTypography.bodyMedium(isDark)),
                    ),
                    Text('${record.registrationNumber ?? "—"} · '
                        '${record.direction == LetterDirection.incoming ? "Surat Masuk" : "Surat Keluar"}',
                        style: AppTypography.caption(isDark)),
                    const Divider(),
                  ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _open(CorrespondenceDashboardDestination.search),
                    child: const Text('Lihat semua surat'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
