import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'package:material_ui/material_ui.dart';

import '../../../core/config/correspondence_release_config.dart';
import '../../../core/config/supabase_config.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_document_access_controller.dart';
import '../controllers/correspondence_history_controller.dart';
import '../controllers/correspondence_pdf_preview_controller.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_live_mutation_controller.dart';
import '../controllers/correspondence_transaction_recovery.dart';
import '../models/correspondence_history_models.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_result_models.dart';
import '../repositories/supabase_correspondence_repository.dart';
import '../services/correspondence_document_access_service.dart';
import '../services/correspondence_pdf_picker_service.dart';
import '../services/correspondence_pdf_upload_service.dart';
import '../widgets/correspondence_document_list_panel.dart';
import '../widgets/correspondence_calendar_field.dart';
import '../widgets/correspondence_pdf_upload_panel.dart';
import 'correspondence_live_workflow_panel.dart';

// UPP ONE — 3.5D-2C/D/E. Authorized live detail, history and action eligibility.
/// Presentation only. The backend must independently enforce every write.
List<String> eligibleLiveWorkflowActions({
  required CorrespondenceRecord record,
  required CorrespondenceWorkflow workflow,
  required String userId,
  required bool Function(String) allowsAction,
}) {
  if (record.id != workflow.id || record.version != workflow.version ||
      record.status != workflow.status || record.isArchived ||
      const [LetterStatus.cancelled, LetterStatus.completed, LetterStatus.sent]
          .contains(record.status)) {
    return const [];
  }
  final owner = record.createdBy?.toLowerCase() == userId.toLowerCase();
  final assignments = workflow.assignments;
  bool active(CorrespondenceAssignment a) =>
      a.status == AssignmentStatus.pending || a.status == AssignmentStatus.inProgress;
  bool own(CorrespondenceAssignment a) =>
      a.assigneeUserId.toLowerCase() == userId.toLowerCase();
  final actions = <String>[];
  void add(String action, bool eligible) {
    if (!eligible) return;
    try {
      if (allowsAction(action)) actions.add(action);
    } catch (_) {
      // A policy failure never grants an action.
    }
  }
  final status = record.status;
  if (record.direction == LetterDirection.incoming) {
    add('updateIncoming', owner && status == LetterStatus.registered);
    add('submitIncoming', owner && status == LetterStatus.registered);
    final activeStage = status == LetterStatus.awaitingAction ||
        status == LetterStatus.inProgress;
    add('assign', status == LetterStatus.awaitingMinutes || activeStage);
    add('revoke', activeStage && assignments.any(active));
    add('start', activeStage && assignments.any(
        (a) => own(a) && a.status == AssignmentStatus.pending));
    add('finish', activeStage && assignments.any(
        (a) => own(a) && a.status == AssignmentStatus.inProgress));
    add('close', status == LetterStatus.inProgress &&
        !assignments.any(active) &&
        assignments.any((a) => a.status == AssignmentStatus.completed));
  } else {
    final editable = status == LetterStatus.draft || status == LetterStatus.returned;
    add('updateOutgoing', owner && editable);
    add('submitOutgoing', owner && editable);
    final review = status == LetterStatus.underReview &&
        record.createdBy != null && !owner;
    add('return', review);
    add('approve', review);
    add('sign', status == LetterStatus.awaitingSignature);
    add('registerSigned', status == LetterStatus.signed &&
        record.registrationNumber == null);
    add('dispatch', status == LetterStatus.registered &&
        record.registrationNumber != null);
  }
  return List<String>.unmodifiable(actions);
}

class CorrespondenceLiveDetailPage extends StatefulWidget {
  final String recordId;
  final CorrespondenceReadScope scope;
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final bool Function(String)? allowsLiveWorkflowAction;
  final bool Function(String)? allowsDocumentAction;
  final CorrespondenceLiveMutationController? liveMutation;

  const CorrespondenceLiveDetailPage({
    super.key,
    required this.recordId,
    required this.scope,
    required this.allowsAccess,
    required this.onBack,
    this.allowsLiveWorkflowAction,
    this.allowsDocumentAction,
    this.liveMutation,
  });

  @override
  State<CorrespondenceLiveDetailPage> createState() =>
      _CorrespondenceLiveDetailPageState();
}

class _CorrespondenceLiveDetailPageState
    extends State<CorrespondenceLiveDetailPage> {
  late final CorrespondenceDetailController _detail;
  late final CorrespondenceStatusHistoryController _statusHistory;
  late final CorrespondenceAuditHistoryController _auditHistory;
  late final Listenable _changes;

  bool _allowsAction(String action) {
    try {
      return mounted && _detail.canRead &&
          widget.allowsLiveWorkflowAction?.call(action) == true;
    } catch (_) {
      return false;
    }
  }

  bool _sameRecord(CorrespondenceRecord record) {
    final current = _detail.record;
    final workflow = _detail.workflow;
    return mounted && _detail.canRead &&
        _detail.phase == CorrespondenceReadPhase.ready &&
        current != null && workflow != null &&
        current.id == record.id && current.version == record.version &&
        current.status == record.status && workflow.id == current.id &&
        workflow.status == current.status && workflow.version == current.version;
  }

  bool _allowsDocument(CorrespondenceRecord record, String permission) {
    try {
      return _sameRecord(record) &&
          widget.allowsDocumentAction?.call(permission) == true;
    } catch (_) {
      return false;
    }
  }

  bool _canAttach(CorrespondenceRecord record) {
    if (!_allowsDocument(record, 'documents.view') ||
        !_allowsDocument(record, 'documents.create') ||
        !_allowsDocument(record, 'correspondence.update') ||
        record.isArchived ||
        const [LetterStatus.cancelled, LetterStatus.completed, LetterStatus.sent]
            .contains(record.status)) {
      return false;
    }
    final actor = widget.scope.identity.userId.toLowerCase();
    return record.createdBy?.toLowerCase() == actor ||
        (_detail.workflow?.assignments.any((assignment) =>
          assignment.assigneeUserId.toLowerCase() == actor &&
          (assignment.status == AssignmentStatus.pending ||
           assignment.status == AssignmentStatus.inProgress)) ?? false);
  }

  @override
  void initState() {
    super.initState();
    final boundScope = widget.scope;
    final boundId = widget.recordId;
    final repository = SupabaseCorrespondenceRepository();
    _detail = CorrespondenceDetailController(
      CorrespondenceReadScope(
        identity: boundScope.identity,
        currentIdentity: boundScope.currentIdentity,
        allowsAccess: () => mounted &&
            identical(widget.scope, boundScope) &&
            widget.recordId == boundId &&
            boundScope.isCurrent && widget.allowsAccess(),
      ),
      repository,
    );
    _statusHistory = CorrespondenceStatusHistoryController(
      _detail, repository, allowsActor: () => _allowsAction('audit'),
    );
    _auditHistory = CorrespondenceAuditHistoryController(
      _detail, repository, allowsAudit: () => _allowsAction('audit'),
    );
    _changes = Listenable.merge([
      _detail, _statusHistory, _auditHistory, widget.liveMutation,
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _detail.canRead) {
        unawaited(_reload());
      }
    });
  }

  @override
  void didUpdateWidget(covariant CorrespondenceLiveDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.scope, widget.scope) ||
        oldWidget.recordId != widget.recordId || !_detail.canRead) {
      _detail.invalidate();
      _statusHistory.invalidate();
      _auditHistory.invalidate();
    } else {
      _statusHistory.synchronizeAccess();
      _auditHistory.synchronizeAccess();
    }
  }

  Future<void> _reload() async {
    if (!mounted || !_detail.canRead ||
        _detail.phase == CorrespondenceReadPhase.loading) {
      return;
    }
    await _detail.open(widget.recordId);
    if (mounted && _detail.canRead &&
        _detail.phase == CorrespondenceReadPhase.ready) {
      await _statusHistory.open();
    }
  }

  @override
  void dispose() {
    _auditHistory.dispose();
    _statusHistory.dispose();
    _detail.dispose();
    super.dispose();
  }

  static String _status(LetterStatus status) => switch (status) {
    LetterStatus.registered => 'Berdaftar',
    LetterStatus.awaitingMinutes => 'Menunggu minit',
    LetterStatus.awaitingAction => 'Menunggu tindakan',
    LetterStatus.inProgress => 'Dalam tindakan',
    LetterStatus.completed => 'Selesai',
    LetterStatus.cancelled => 'Dibatalkan',
    LetterStatus.draft => 'Draf',
    LetterStatus.underReview => 'Dalam semakan',
    LetterStatus.returned => 'Dikembalikan',
    LetterStatus.awaitingSignature => 'Menunggu tandatangan',
    LetterStatus.signed => 'Ditandatangani',
    LetterStatus.sent => 'Dihantar',
  };

  static String _assignmentStatus(AssignmentStatus status) => switch (status) {
    AssignmentStatus.pending => 'Menunggu tindakan',
    AssignmentStatus.inProgress => 'Dalam tindakan',
    AssignmentStatus.completed => 'Selesai',
    AssignmentStatus.revoked => 'Ditarik balik',
  };

  String _errorMessage(CorrespondenceError? error) => switch (error) {
    CorrespondenceError.accessDenied || CorrespondenceError.notFound =>
      'Rekod atau akses tidak tersedia.',
    CorrespondenceError.sessionChanged || CorrespondenceError.unauthenticated ||
      CorrespondenceError.recoveryRestricted => 'Sesi tidak dapat disahkan.',
    CorrespondenceError.timeout => 'Permintaan tamat masa. Sila cuba semula.',
    _ => 'Butiran surat tidak dapat dimuatkan. Sila cuba semula.',
  };

  Widget _field(String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        SelectableText(value == null || value.trim().isEmpty
            ? 'Tidak tersedia' : value),
      ],
    ),
  );

  Widget _section(String title, List<Widget> children) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [Text(title), const Divider(), ...children],
    ),
  );

  static const _actionLabels = <String, String>{
    'updateIncoming': 'Kemas kini surat masuk',
    'submitIncoming': 'Hantar untuk minit',
    'assign': 'Tetapkan PIC',
    'revoke': 'Tarik balik penetapan',
    'start': 'Mula tindakan PIC',
    'finish': 'Selesaikan tindakan PIC',
    'close': 'Tutup surat masuk',
    'updateOutgoing': 'Kemas kini draf surat keluar',
    'submitOutgoing': 'Hantar untuk semakan',
    'return': 'Kembalikan draf',
    'approve': 'Lulus untuk tandatangan',
    'sign': 'Sahkan tandatangan',
    'registerSigned': 'Daftar surat ditandatangani',
    'dispatch': 'Rekod penghantaran',
  };

  Widget _actions(CorrespondenceRecord record, CorrespondenceWorkflow workflow) =>
      CorrespondenceLiveWorkflowPanel(
        key: ValueKey((record.id, record.version, widget.scope)),
        record: record, workflow: workflow, scope: _detail.scope,
        mutation: widget.liveMutation, allowsAction: _allowsAction,
        eligibleActions: () => eligibleLiveWorkflowActions(
          record: record, workflow: workflow, userId: widget.scope.identity.userId,
          allowsAction: _allowsAction,
        ),
        labels: _actionLabels, onReload: _reload,
      );

  Widget _history<T extends CorrespondenceHistoryEvent>(
    String title, CorrespondenceHistoryController<T> controller,
    Widget Function(T) row,
  ) {
    final phase = controller.phase;
    return _section(title, [
      if (phase == CorrespondenceReadPhase.idle)
        OutlinedButton(onPressed: controller.open, child: const Text('Muat sejarah'))
      else if (phase == CorrespondenceReadPhase.loading)
        const Center(child: CircularProgressIndicator())
      else if (phase == CorrespondenceReadPhase.failed) ...[
        const Text('Sejarah tidak dapat dimuatkan atau akses tidak tersedia.'),
        OutlinedButton(onPressed: controller.open, child: const Text('Cuba semula')),
      ] else ...[
        if (controller.items.isEmpty) const Text('Tiada sejarah tersedia.'),
        for (final event in controller.items) row(event),
        if (controller.loadingMore)
          const Center(child: CircularProgressIndicator())
        else ...[
          if (controller.hasMore)
            OutlinedButton(onPressed: controller.loadMore, child: const Text('Muat lagi')),
          TextButton(onPressed: controller.open, child: const Text('Muat semula sejarah')),
        ],
      ],
    ]);
  }

  Widget _statusEvent(CorrespondenceStatusEvent event) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(event.oldStatus == null ? _status(event.newStatus) :
          '${_status(event.oldStatus!)} → ${_status(event.newStatus)}'),
      _field('Versi rekod', event.recordVersion.toString()),
      _field('Masa rekod', event.createdAt),
      if (_allowsAction('audit') && event.actorUserId != null)
        _field('ID pelaksana', event.actorUserId),
      const Divider(),
    ],
  );

  Widget _auditEvent(CorrespondenceAuditEvent event) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(switch (event.entityTable) {
        'correspondence' => 'Surat',
        'correspondence_minutes' => 'Minit',
        'correspondence_assignments' => 'Penetapan PIC',
        'correspondence_dispatches' => 'Penghantaran',
        _ => 'Rekod',
      }),
      _field('Operasi', event.operation == 'INSERT' ? 'Cipta' : 'Kemas kini'),
      _field('Masa rekod', event.createdAt),
      if (event.actorUserId != null) _field('ID pelaksana', event.actorUserId),
      const Divider(),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _changes,
      builder: (context, _) {
        final active = widget.allowsAccess() && _detail.canRead;
        final snapshot = active && _allowsAction('finish')
            ? widget.liveMutation?.workflowTransaction(widget.recordId) : null;
        if (snapshot != null && isPicCompletion(snapshot) &&
            (snapshot.phase == CorrespondenceTransactionPhase.confirmed ||
             snapshot.phase == CorrespondenceTransactionPhase.outcomeUnknown)) {
          final confirmed = snapshot.phase == CorrespondenceTransactionPhase.confirmed;
          return ListView(padding: const EdgeInsets.all(20), children: [
            AppCard(child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(confirmed ? Icons.check_circle_outline : Icons.info_outline, size: 44),
                Text(confirmed ? 'Tugasan PIC berjaya diselesaikan'
                    : 'Keputusan penyelesaian belum dapat disahkan.'),
                Text(confirmed
                    ? 'Catatan tindakan telah disimpan. Akses surat terhad tamat apabila penugasan selesai. Semak Sejarah Tugasan Saya di Dashboard Surat Menyurat.'
                    : 'Jangan ulang tindakan. Semak Sejarah Tugasan Saya dan rujuk pentadbir untuk pengesahan transaksi.'),
                OutlinedButton(onPressed: () {
                  if (!_allowsAction('finish')) return;
                  if (confirmed && widget.liveMutation?.acknowledgeWorkflow(
                      widget.recordId, snapshot.generation, conflictRead: false) != true) {
                    return;
                  }
                  widget.onBack();
                }, child: Text(confirmed ? 'Akui dan kembali ke senarai' : 'Kembali ke senarai')),
              ],
            )),
          ]);
        }
        final record = active ? _detail.record : null;
        final workflow = active ? _detail.workflow : null;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Kembali ke senarai surat'),
              ),
            ),
            Text('Butiran Surat', style: AppTypography.headingLarge(dark)),
            const SizedBox(height: 8),
            Text(correspondenceWorkflowWritesEnabled ? 'REKOD SEBENAR — tindakan mengikut akses.' : 'MOD BACAAN SEBENAR — tiada perubahan data.'),
            const SizedBox(height: 12),
            if (!active)
              const Text('Rekod atau akses tidak tersedia.')
            else if (_detail.phase == CorrespondenceReadPhase.loading ||
                _detail.phase == CorrespondenceReadPhase.idle)
              const Center(child: CircularProgressIndicator())
            else if (_detail.phase != CorrespondenceReadPhase.ready ||
                record == null || workflow == null ||
                record.id != widget.recordId || workflow.id != record.id ||
                workflow.version != record.version || workflow.status != record.status) ...[
              Text(_errorMessage(_detail.error)),
              OutlinedButton(onPressed: _reload, child: const Text('Cuba semula')),
            ] else ...[
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Muat semula'),
              ),
              _section('Maklumat surat', [
                _field('Tajuk', record.subject),
                _field('Jenis surat', record.direction == LetterDirection.incoming
                    ? 'Surat Masuk' : 'Surat Keluar'),
                _field('Status', _status(record.status)),
                _field('Nombor pendaftaran', record.registrationNumber),
                _field('Nombor rujukan', record.referenceNumber),
                _field('Tarikh surat', correspondenceDateDisplay(record.letterDate ?? '')),
                if (record.direction == LetterDirection.incoming)
                  _field('Tarikh terima', correspondenceDateDisplay(record.receivedDate ?? '')),
                if (record.direction == LetterDirection.outgoing)
                  _field('Tarikh keluar', correspondenceDateDisplay(record.outgoingDate ?? '')),
                _field('Kategori', record.category),
                _field('Keutamaan', switch (record.priority) {
                  LetterPriority.normal => 'Biasa',
                  LetterPriority.urgent => 'Segera',
                  LetterPriority.critical => 'Kritikal',
                }),
                _field('Keterlihatan', record.visibility == LetterVisibility.restricted
                    ? 'Terhad' : 'Biasa'),
                if (record.hasDetailAccess) ...[
                  _field('Pengirim', record.sender),
                  _field('Penerima', record.recipient),
                  _field('Catatan', record.notes),
                ] else
                  const Text('Maklumat terperinci tidak tersedia untuk akses ini.'),
                _field('Arkib', record.isArchived ? 'Ya' : 'Tidak'),
                _field('Versi rekod', record.version.toString()),
                _field('Kemas kini (UTC)', record.updatedAt),
              ]),
              const SizedBox(height: 12),
              if (record.hasDetailAccess) ...[
                _section('Minit yang tersedia', [
                  if (workflow.minutes.isEmpty) const Text('Tiada minit tersedia.'),
                  for (final minute in workflow.minutes) ...[
                    _field('Arahan minit', minute.instruction),
                    _field('Masa rekod (UTC)', minute.createdAt),
                    const Divider(),
                  ],
                ]),
                const SizedBox(height: 12),
                _section('Penetapan PIC yang tersedia', [
                  if (workflow.assignments.isEmpty)
                    const Text('Tiada penetapan tersedia.'),
                  for (final assignment in workflow.assignments) ...[
                    _field('ID pengguna PIC', assignment.assigneeUserId),
                    _field('Arahan', assignment.instruction),
                    _field('Status tindakan', _assignmentStatus(assignment.status)),
                    _field('Tarikh sasaran', correspondenceDateDisplay(assignment.dueDate ?? '')),
                    _field('Catatan tindakan', assignment.resolutionNotes),
                    _field('Versi penetapan', assignment.version.toString()),
                    const Divider(),
                  ],
                ]),
              ] else
                const Text('Maklumat minit dan PIC tidak dipaparkan untuk akses ini.'),
              const SizedBox(height: 12),
              _actions(record, workflow),
              const SizedBox(height: 12),
              _history('Sejarah status', _statusHistory, _statusEvent),
              if (_allowsAction('audit')) ...[
                const SizedBox(height: 12),
                _history('Sejarah audit', _auditHistory, _auditEvent),
              ],
              const SizedBox(height: 12),
              if (_allowsDocument(record, 'documents.view'))
                AppCard(
                  child: _LiveDocumentsPanel(
                    key: ValueKey((record.id, record.version, widget.scope)),
                    recordId: record.id,
                    scope: _detail.scope,
                    isContextActive: () => _sameRecord(record),
                    allowsView: () => _allowsDocument(record, 'documents.view'),
                    allowsDownload: () => _allowsDocument(record, 'documents.export'),
                    allowsUpload: () => _canAttach(record),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

// Client gates are deliberately independent of the Edge Function gates.
// Metadata listing is available through the existing authorized RPC.
bool get correspondencePdfAccessEnabled => correspondenceReleaseEnabled;
bool get correspondencePdfUploadEnabled => correspondenceReleaseEnabled;

/// Content-bound request ID: identical intentional retries produce the same
/// key even after navigation, browser reload or a new session for this actor.
/// A different actor, parent, kind, title, name or PDF produces a new key.
String correspondencePdfRequestId({
  required String actorId,
  required String correspondenceId,
  required CorrespondenceDocumentKind kind,
  required String title,
  required String fileName,
  required List<int> bytes,
}) {
  final contentHash = sha256.convert(bytes).toString();
  final seed = jsonEncode([
    'upp-one-pdf-upload-request-v1',
    actorId.toLowerCase(),
    correspondenceId.toLowerCase(),
    kind.name,
    title.trim(),
    fileName,
    contentHash,
  ]);
  final digest = sha256.convert(utf8.encode(seed)).bytes.take(16).toList();
  digest[6] = (digest[6] & 15) | 128;
  digest[8] = (digest[8] & 63) | 128;
  final hex = digest.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Owns only the live document controller and temporary PDF selection.
/// None of this state is written to the simulation or browser storage.
class _LiveDocumentsPanel extends StatefulWidget {
  final String recordId;
  final CorrespondenceReadScope scope;
  final bool Function() isContextActive;
  final bool Function() allowsView;
  final bool Function() allowsDownload;
  final bool Function() allowsUpload;

  const _LiveDocumentsPanel({
    super.key,
    required this.recordId,
    required this.scope,
    required this.isContextActive,
    required this.allowsView,
    required this.allowsDownload,
    required this.allowsUpload,
  });

  @override
  State<_LiveDocumentsPanel> createState() => _LiveDocumentsPanelState();
}

class _LiveDocumentsPanelState extends State<_LiveDocumentsPanel> {
  CorrespondenceDocumentAccessController? _documents;
  CorrespondencePdfPreviewController? _preview;
  CorrespondencePdfUploadService? _uploadService;
  late final String _boundId;
  late final CorrespondenceReadScope _boundScope;
  bool _invalidated = false;

  bool get _active {
    try {
      return mounted && !_invalidated &&
          widget.recordId == _boundId &&
          identical(widget.scope, _boundScope) &&
          _boundScope.isCurrent && widget.isContextActive() &&
          SupabaseService.isInitialized &&
          !SupabaseService.recoverySession.blocksNormalAccess;
    } catch (_) {
      return false;
    }
  }

  bool get _canView {
    try {
      return _active && widget.allowsView();
    } catch (_) {
      return false;
    }
  }

  bool get _canDownload {
    try {
      return _canView && correspondencePdfAccessEnabled &&
          widget.allowsDownload();
    } catch (_) {
      return false;
    }
  }

  bool get _eligibleUpload {
    try {
      return _canView && widget.allowsUpload();
    } catch (_) {
      return false;
    }
  }

  bool get _canUpload => _eligibleUpload && correspondencePdfUploadEnabled;

  @override
  void initState() {
    super.initState();
    _boundId = widget.recordId;
    _boundScope = widget.scope;
    if (!_canView) {
      return;
    }
    try {
      final origin = Uri.parse(SupabaseConfig.url);
      final client = SupabaseService.client;
      final service = CorrespondenceDocumentAccessService(
        client: client,
        storageOrigin: origin,
        isSessionActive: () => _active,
        canViewDocuments: () => _canView,
        canDownloadDocuments: () => _canDownload,
      );
      _documents = CorrespondenceDocumentAccessController(
        service: service,
        isContextActive: () => _active,
        canViewDocuments: () => _canView,
        canDownloadDocuments: () => _canDownload,
      )..selectCorrespondence(_boundId);
      _preview = CorrespondencePdfPreviewController(
        isSameSession: () => _canUpload,
      );
      _uploadService = CorrespondencePdfUploadService(
        endpoint: origin.resolve('/functions/v1/${CorrespondencePdfUploadService.functionName}'),
        apiKey: SupabaseConfig.publishableKey,
        accessTokenProvider: () => _canUpload
            ? client.auth.currentSession?.accessToken : null,
        allowsUpload: () => _canUpload,
        isLiveCorrespondence: () => _active,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_canView) {
          final documents = _documents;
          if (documents != null) {
            unawaited(documents.loadDocuments());
          }
        }
      });
    } catch (_) {
      _documents?.dispose();
      _preview?.dispose();
      _documents = null;
      _preview = null;
      _uploadService = null;
    }
  }

  @override
  void didUpdateWidget(covariant _LiveDocumentsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canView) {
      _invalidated = true;
      _documents?.clearContext();
      _preview?.clear();
    } else {
      _documents?.synchronizeAccess();
      if (!_canUpload) {
        _preview?.clear();
      }
    }
  }

  Future<void> _upload(
    CorrespondenceSelectedPdf pdf,
    CorrespondenceDocumentKind kind,
    String title,
  ) async {
    final service = _uploadService;
    if (!_canUpload || service == null) {
      throw const CorrespondencePdfUploadException('Muat naik tidak dibenarkan.');
    }
    final id = correspondencePdfRequestId(
      actorId: _boundScope.identity.userId,
      correspondenceId: _boundId,
      kind: kind,
      title: title,
      fileName: pdf.fileName,
      bytes: pdf.bytes,
    );
    if (!_canUpload) {
      throw const CorrespondencePdfUploadException('Akses atau sesi telah berubah.');
    }
    final result = await service.upload(
      correspondenceId: _boundId,
      requestId: id,
      documentKind: kind,
      title: title,
      pdf: pdf,
    );
    if (!_canUpload || result.title != title.trim()) {
      throw const CorrespondencePdfUploadException(
        'Status muat naik perlu disemak dalam senarai dokumen.',
      );
    }
    final documents = _documents;
    if (documents != null) {
      await documents.refresh();
    }
  }

  @override
  void dispose() {
    _invalidated = true;
    _documents?.dispose();
    _preview?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final documents = _documents;
    if (!_canView || documents == null) {
      return const Text('Akses dokumen tidak tersedia.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CorrespondenceDocumentListPanel(
          controller: documents,
          isContextActive: () => _canView,
          allowsDocumentAccess: correspondencePdfAccessEnabled,
        ),
        if (_eligibleUpload) ...[
          const Divider(),
          if (_canUpload && _preview != null && _uploadService != null)
            CorrespondencePdfUploadPanel(
              recordId: _boundId,
              previewController: _preview,
              isSimulation: false,
              allowsAccess: () => _canUpload,
              allowsUpload: () => _canUpload,
              onUpload: _upload,
            )
          else
            const Text('Muat naik PDF belum diaktifkan.'),
        ],
      ],
    );
  }
}
