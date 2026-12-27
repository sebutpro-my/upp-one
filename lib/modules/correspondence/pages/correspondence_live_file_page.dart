import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_file_transaction_controller.dart';
import '../controllers/correspondence_live_mutation_controller.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_transaction_recovery.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../repositories/supabase_correspondence_repository.dart';

// UPP ONE — Module 3.5C-2C-2. Guarded file editor integration.
// Production dispatch remains disabled by correspondenceFileWritesEnabled.
bool get _writeReleased => correspondenceFileWritesEnabled;

class CorrespondenceLiveFilePage extends StatefulWidget {
  const CorrespondenceLiveFilePage({
    super.key,
    required this.scope,
    required this.allowsAccess,
    required this.onBack,
    this.allowsCreate,
    this.allowsUpdate,
    this.mutation,
    this.recovery,
    this.backLabel = 'Kembali ke Surat Menyurat',
    this.initialSearch = '',
    this.initialActiveOnly = false,
    this.onFilterChanged,
    this.onOpenFile,
  });

  final CorrespondenceReadScope scope;
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final bool Function()? allowsCreate;
  final bool Function()? allowsUpdate;
  final CorrespondenceLiveMutationController? mutation;
  final CorrespondenceTransactionRecovery? recovery;
  final String backLabel;
  final String initialSearch;
  final bool initialActiveOnly;
  final void Function(String, bool)? onFilterChanged;
  final ValueChanged<FileReference>? onOpenFile;

  @override
  State<CorrespondenceLiveFilePage> createState() =>
      _CorrespondenceLiveFilePageState();
}

class _CorrespondenceLiveFilePageState
    extends State<CorrespondenceLiveFilePage> {
  final _search = TextEditingController();
  late final FileReferenceController _files;
  Timer? _debounce;
  bool _activeOnly = false;
  bool _waiting = true;
  String? _inputError;
  bool _editing = false;
  FileReference? _selected;
  LiveFileEditorDraft? _restoredDraft;
  bool _restoringDraft = true;
  CorrespondenceFileTransactionController? _transactions;
  CorrespondenceLiveMutationController? _boundMutation;
  FileReferenceVerification? _proof;
  String? _transactionMessage;
  bool _transactionBusy = false;
  bool _mutationRefreshScheduled = false;

  bool get _pending => _transactions?.hasPendingTransaction == true;

  bool get _canSave => _editing && _canEdit && !_transactionBusy &&
      _writeReleased &&
      (_selected == null
          ? _transactions?.canCreate == true
          : _transactions?.canUpdate == true);

  FileReferenceVerification? get _visibleProof {
    final proof = _proof;
    final transaction = _transactions;
    final snapshot = _boundMutation?.fileTransaction;
    if (!_allowed || proof == null || transaction == null ||
        snapshot == null || snapshot.generation != proof.generation ||
        transaction.filePhase != proof.phase) {
      return null;
    }
    return proof;
  }

  void _bindTransactions() {
    _boundMutation?.removeListener(_onMutationChanged);
    _transactions?.dispose();
    _boundMutation = widget.mutation;
    _transactions = null;
    _proof = null;
    _transactionMessage = null;
    _transactionBusy = false;
    final mutation = _boundMutation;
    if (mutation == null || !identical(mutation.scope, widget.scope)) return;
    _transactions = CorrespondenceFileTransactionController(
      mutation: mutation,
      repository: SupabaseCorrespondenceRepository(),
      allowsAccess: () => _allowed && identical(widget.mutation, mutation),
      allowsCreate: () => _canCreate,
      allowsUpdate: () => _canUpdate,
    );
    mutation.addListener(_onMutationChanged);
  }

  void _onMutationChanged() {
    if (!mounted || _mutationRefreshScheduled) return;
    _mutationRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mutationRefreshScheduled = false;
      if (!mounted) return;
      setState(() {
        if (_visibleProof == null) _proof = null;
      });
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool _sameTransactionController(CorrespondenceFileTransactionController tx) =>
      mounted && identical(_transactions, tx);

  Future<void> _submitEditor(String number, String title, bool active) async {
    final tx = _transactions;
    if (!_canSave || tx == null) return;
    final record = _selected;
    setState(() {
      _transactionBusy = true;
      _proof = null;
      _transactionMessage = null;
    });
    try {
      final accepted = record == null
          ? await tx.create(fileNumber: number, title: title)
          : await tx.update(original: record, title: title, isActive: active);
      if (!_sameTransactionController(tx) || !_allowed) return;
      setState(() {
        if (tx.hasPendingTransaction) {
          _editing = false;
          _selected = null;
        } else if (!accepted) {
          _transactionMessage = 'Transaksi tidak tersedia. Semak akses dan sesi.';
        } else {
          _editing = false;
          _selected = null;
          _transactionMessage =
              'Keputusan transaksi tidak tersedia. Jangan anggap rekod disimpan.';
        }
      });
    } catch (_) {
      if (_sameTransactionController(tx) && _allowed) {
        setState(() {
          if (tx.hasPendingTransaction) {
            _editing = false;
            _selected = null;
          }
          _transactionMessage = 'Keputusan tidak dapat dipastikan. Semak transaksi.';
        });
      }
    } finally {
      if (_sameTransactionController(tx)) {
        setState(() => _transactionBusy = false);
      }
    }
  }

  Future<void> _retryCreation() async {
    final tx = _transactions;
    if (!_allowed || _transactionBusy || tx == null ||
        !_writeReleased || !tx.canRetryCreation) {
      return;
    }
    setState(() {
      _transactionBusy = true;
      _proof = null;
      _transactionMessage = null;
    });
    try {
      final accepted = await tx.retryCreation();
      if (_sameTransactionController(tx) && _allowed && !accepted) {
        setState(() => _transactionMessage =
            'Percubaan semula tidak diterima. Semak akses dan transaksi.');
      }
    } catch (_) {
      if (_sameTransactionController(tx) && _allowed) {
        setState(() => _transactionMessage = 'Keputusan belum dapat dipastikan.');
      }
    } finally {
      if (_sameTransactionController(tx)) {
        setState(() => _transactionBusy = false);
      }
    }
  }

  Future<void> _verifyTransaction() async {
    final tx = _transactions;
    final phase = tx?.filePhase;
    if (!_allowed || _transactionBusy || tx == null ||
        phase == null || phase == CorrespondenceTransactionPhase.dispatched) {
      return;
    }
    setState(() {
      _transactionBusy = true;
      _proof = null;
      _transactionMessage = null;
    });
    try {
      final proof = await tx.verify();
      if (!_sameTransactionController(tx) || !_allowed) return;
      setState(() {
        _proof = proof;
        if (proof == null) {
          _transactionMessage =
              'Bukti rekod belum mencukupi. Transaksi kekal belum selesai.';
        }
      });
    } catch (_) {
      if (_sameTransactionController(tx) && _allowed) {
        setState(() => _transactionMessage =
            'Semakan rekod gagal. Transaksi dikekalkan.');
      }
    } finally {
      if (_sameTransactionController(tx)) {
        setState(() => _transactionBusy = false);
      }
    }
  }

  void _acknowledgeVerification() {
    final tx = _transactions;
    final proof = _visibleProof;
    if (!_allowed || _transactionBusy || tx == null || proof == null) return;
    if (!tx.acknowledgeVerified(proof)) {
      setState(() {
        _proof = null;
        _transactionMessage = 'Bukti telah berubah. Semak semula transaksi.';
      });
      return;
    }
    setState(() {
      _proof = null;
      _transactionMessage = 'Semakan rekod selesai. Senarai dimuat semula.';
    });
    unawaited(_apply());
  }

  Widget _buildTransactionPanel() {
    final tx = _transactions;
    if (tx == null || !_pending) return const SizedBox.shrink();
    final phase = tx.filePhase;
    final proof = _visibleProof;
    final record = proof?.record;
    final status = switch (phase) {
      CorrespondenceTransactionPhase.dispatched =>
        'Transaksi sedang diproses. Jangan hantar semula.',
      CorrespondenceTransactionPhase.confirmed =>
        'Backend mengesahkan transaksi. Semak rekod semasa.',
      CorrespondenceTransactionPhase.conflict =>
        'Versi rekod telah berubah. Semak rekod sebelum meneruskan.',
      CorrespondenceTransactionPhase.rejected =>
        'Backend menolak transaksi. Semak rekod semasa.',
      CorrespondenceTransactionPhase.outcomeUnknown =>
        'Keputusan belum diketahui. Jangan cipta transaksi baharu.',
      _ => 'Transaksi lain masih belum selesai atau akses terhad.',
    };
    final unknownCreation = phase == CorrespondenceTransactionPhase.outcomeUnknown &&
        _boundMutation?.fileTransaction?.request.rpcName == 'create_file_reference';
    final canVerify = phase != null && !unknownCreation &&
        phase != CorrespondenceTransactionPhase.dispatched &&
        phase != CorrespondenceTransactionPhase.idle;
    return AppCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(status),
        if (unknownCreation)
          const Text('Pendaftaran belum pasti perlu diulang dengan UUID asal.'),
        if (record != null) ...[
          const Divider(),
          Text(record.fileNumber),
          Text(record.title),
          Text(record.isActive ? 'Aktif' : 'Tidak aktif'),
          Text('Versi semasa: ${record.version}'),
        ] else if (proof != null)
          const Text('Tiada rekod sepadan daripada semakan yang lengkap.'),
        if (proof != null &&
            phase == CorrespondenceTransactionPhase.outcomeUnknown)
          const Text('Rekod semasa tidak membuktikan transaksi asal berjaya.'),
        if (_transactionBusy || phase == CorrespondenceTransactionPhase.dispatched)
          const Center(child: CircularProgressIndicator()),
        if (tx.canRetryCreation)
          OutlinedButton(
            onPressed: _transactionBusy ? null : _retryCreation,
            child: const Text('Cuba semula transaksi asal'),
          ),
        if (canVerify)
          OutlinedButton(
            onPressed: _transactionBusy ? null : _verifyTransaction,
            child: const Text('Semak rekod daripada backend'),
          ),
        if (proof != null)
          ElevatedButton(
            onPressed: _transactionBusy ? null : _acknowledgeVerification,
            child: const Text('Sahkan semakan rekod'),
          ),
      ],
    ));
  }

  bool get _canCreate => _allowed && widget.allowsCreate?.call() == true;
  bool get _canUpdate => _allowed && widget.allowsUpdate?.call() == true;
  bool get _canEdit => _selected == null ? _canCreate : _canUpdate;

  void _saveDraft(String number, String title, bool active) {
    if (!_editing || !_canEdit || _transactionBusy) {
      return;
    }
    widget.recovery?.saveFileDraft(widget.scope.identity, (
      original: _selected,
      number: number,
      title: title,
      active: active,
    ));
  }

  // Restore only after the Foundation scope and current operation are valid.
  // An existing record must still have the same authoritative version.
  Future<void> _restoreDraftOrLoad() async {
    if (!_allowed) {
      return;
    }
    final recovery = widget.recovery;
    final identity = widget.scope.identity;
    final draft = recovery?.fileDraft(identity);
    if (draft == null || _pending) {
      setState(() => _restoringDraft = false);
      await _apply();
      return;
    }
    final original = draft.original;
    FileReference? fresh;
    if (original != null && _canUpdate) {
      try {
        final repository = SupabaseCorrespondenceRepository();
        CorrespondenceCursor? cursor;
        for (var pageIndex = 0; pageIndex < 20; pageIndex++) {
          if (!_allowed || !_canUpdate ||
              !identical(widget.recovery, recovery)) {
            return;
          }
          final page = await repository.listFiles(
            CorrespondenceRequest.listFiles(
              search: original.fileNumber, activeOnly: false,
              limit: 100, cursor: cursor,
            ),
            expectedIdentity: identity,
          );
          if (!_allowed || !_canUpdate ||
              !identical(widget.recovery, recovery)) {
            return;
          }
          for (final item in page.items) {
            if (item.id == original.id) {
              fresh = item;
              break;
            }
          }
          cursor = page.nextCursor;
          if (fresh != null || cursor == null) {
            break;
          }
        }
      } catch (_) {
        // Never use an unverified cached record for updating.
      }
    }
    if (!_allowed || !identical(widget.recovery, recovery) ||
        recovery?.fileDraft(identity) != draft) {
      if (_allowed && mounted) {
        setState(() => _restoringDraft = false);
        await _apply();
      }
      return;
    }
    final canRestore = original == null ? _canCreate :
        _canUpdate && fresh != null && fresh.version == original.version &&
            fresh.fileNumber == original.fileNumber;
    if (canRestore) {
      setState(() {
        _selected = fresh;
        _restoredDraft = draft;
        _editing = true;
        _restoringDraft = false;
      });
      return;
    }
    recovery?.clearFileDraft();
    setState(() {
      _restoringDraft = false;
      _transactionMessage = 'Draf tidak dapat disahkan. Buka semula rekod.';
    });
    await _apply();
  }

  void _openEditor(FileReference? record) {
    if (_transactionBusy || _pending ||
        (record == null ? !_canCreate : !_canUpdate)) {
      return;
    }
    if (record != null && !_files.items.any(
        (item) => item.id == record.id && item.version == record.version)) {
      return;
    }
    _debounce?.cancel();
    _debounce = null;
    setState(() {
      _selected = record;
      _restoredDraft = null;
      _editing = true;
    });
    _saveDraft(record?.fileNumber ?? '', record?.title ?? '',
        record?.isActive ?? true);
  }

  void _closeEditor() {
    if (!mounted || _transactionBusy) return;
    widget.recovery?.clearFileDraft();
    setState(() {
      _editing = false;
      _selected = null;
      _restoredDraft = null;
      _transactionMessage = null;
    });
    if (_allowed && _waiting) unawaited(_apply());
  }

  bool get _allowed => mounted && widget.allowsAccess() && _files.canRead;

  @override
  void initState() {
    super.initState();
    _search.text = widget.initialSearch;
    _activeOnly = widget.initialActiveOnly;
    final bound = widget.scope;
    _files = FileReferenceController(
      CorrespondenceReadScope(
        identity: bound.identity,
        currentIdentity: bound.currentIdentity,
        allowsAccess: () => mounted && identical(widget.scope, bound) &&
            bound.isCurrent && widget.allowsAccess(),
      ),
      SupabaseCorrespondenceRepository(),
    );
    _bindTransactions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_allowed) {
        unawaited(_restoreDraftOrLoad());
      }
    });
  }

  @override
  void didUpdateWidget(covariant CorrespondenceLiveFilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.mutation, widget.mutation) ||
        !identical(oldWidget.scope, widget.scope)) {
      _bindTransactions();
      _editing = false;
      _selected = null;
      _restoredDraft = null;
    }
    if (!identical(oldWidget.scope, widget.scope) || !_allowed) {
      _debounce?.cancel();
      _files.invalidate();
      _proof = null;
      _transactionMessage = null;
      _selected = null;
      _editing = false;
      _restoredDraft = null;
    } else if (_editing && !_canEdit) {
      _selected = null;
      _editing = false;
      _restoredDraft = null;
    }
  }

  Future<void> _apply() async {
    _debounce?.cancel();
    _debounce = null;
    if (!_allowed) {
      return;
    }
    widget.onFilterChanged?.call(_search.text, _activeOnly);
    final query = _search.text.trim();
    if (query.runes.length > 200 || query.runes.any(
        (code) => code < 32 || (code >= 127 && code <= 159))) {
      _files.beginRequest();
      _files.clearState();
      setState(() {
        _waiting = false;
        _inputError = 'Carian maksimum 200 aksara tanpa aksara kawalan.';
      });
      return;
    }
    final activeOnly = _activeOnly;
    setState(() {
      _waiting = false;
      _inputError = null;
    });
    await _files.search((cursor) => CorrespondenceRequest.listFiles(
      search: query.isEmpty ? null : query,
      activeOnly: activeOnly,
      cursor: cursor,
    ));
  }

  void _scheduleSearch() {
    _debounce?.cancel();
    if (!_allowed) {
      return;
    }
    widget.onFilterChanged?.call(_search.text, _activeOnly);
    _files.beginRequest();
    _files.clearState();
    setState(() {
      _waiting = true;
      _inputError = null;
    });
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (_allowed) {
        unawaited(_apply());
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _boundMutation?.removeListener(_onMutationChanged);
    _transactions?.dispose();
    _files.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _transactionBusy
                ? null
                : (_editing ? _closeEditor : widget.onBack),
            icon: const Icon(Icons.arrow_back),
            label: Text(_editing
                ? 'Kembali ke senarai fail'
                : widget.backLabel),
          ),
        ),
        Text('Pengurusan Fail', style: AppTypography.headingLarge(dark)),
        const SizedBox(height: 8),
        Text(_writeReleased
            ? (_canCreate || _canUpdate
                ? 'Katalog Supabase — urus nombor fail melalui transaksi selamat.'
                : 'Katalog Supabase — baca sahaja mengikut akses.')
            : 'MOD BACAAN SEBENAR — Katalog Supabase. '
                'Borang tersedia untuk semakan sahaja; simpanan belum diaktifkan.'),
        const SizedBox(height: 16),
        if (!_allowed)
          const Text('Akses tidak tersedia.')
        else ...[
          if (_transactionMessage != null) ...[
            Text(_transactionMessage!),
            const SizedBox(height: 12),
          ],
          if (_pending && !_editing) ...[
            _buildTransactionPanel(),
            const SizedBox(height: 12),
          ],
          if (_restoringDraft)
            const Center(child: CircularProgressIndicator())
          else if (_editing) ...[
            if (_canEdit)
              _FileEditorPreview(
                key: ValueKey(_selected?.id ?? 'new-file'),
                record: _selected,
                initialDraft: _restoredDraft,
                onDraftChanged: _saveDraft,
                allowsAccess: () => _editing && _canEdit,
                canSave: () => _canSave,
                isBusy: _transactionBusy,
                onSave: _submitEditor,
                onCancel: _closeEditor,
              )
            else
              const Text('Akses borang tidak tersedia.'),
          ] else ...[
            if (_canCreate) ...[
              OutlinedButton.icon(
                onPressed: _pending || _transactionBusy
                    ? null : () => _openEditor(null),
                icon: const Icon(Icons.add),
                label: const Text('Daftar Nombor Fail'),
              ),
              const SizedBox(height: 12),
            ],
            AppCard(child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _search,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Cari nombor atau tajuk fail',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => _scheduleSearch(),
                  onSubmitted: (_) => unawaited(_apply()),
                ),
                DropdownButton<bool>(
                  isExpanded: true,
                  value: _activeOnly,
                  items: const [
                    DropdownMenuItem(value: false, child: Text('Semua status')),
                    DropdownMenuItem(value: true, child: Text('Aktif sahaja')),
                  ],
                  onChanged: (value) {
                    if (value == null || !_allowed) {
                      return;
                    }
                    setState(() => _activeOnly = value);
                    unawaited(_apply());
                  },
                ),
                TextButton(
                  onPressed: () {
                    if (!_allowed) {
                      return;
                    }
                    _search.clear();
                    setState(() => _activeOnly = false);
                    unawaited(_apply());
                  },
                  child: const Text('Set semula'),
                ),
                if (_inputError != null) Text(_inputError!),
              ],
            )),
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: _files,
              builder: (context, _) => _buildResults(dark),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildResults(bool dark) {
    if (!_allowed) {
      return const Text('Akses tidak tersedia. Kembali dan buka semula modul.');
    }
    if (_inputError != null) {
      return const Text('Betulkan input carian untuk meneruskan.');
    }
    if (_waiting || _files.phase == CorrespondenceReadPhase.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_files.phase == CorrespondenceReadPhase.failed) {
      return Column(children: [
        const Text('Senarai fail tidak dapat dimuatkan.'),
        OutlinedButton(onPressed: _files.refresh,
          child: const Text('Cuba semula')),
      ]);
    }
    final records = _files.items;
    return AppCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Nombor fail berdaftar', style: AppTypography.headingSmall(dark)),
        Text('Rekod dimuat: ${records.length}'),
        OutlinedButton.icon(
          onPressed: _files.loadingMore ? null : _files.refresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Muat semula'),
        ),
        if (records.isEmpty) const Text('Tiada rekod sepadan.'),
        for (final FileReference record in records) ...[
          const Divider(),
          Text(record.fileNumber, style: AppTypography.bodyMedium(dark)),
          Text(record.title),
          Text(record.isActive ? 'Aktif' : 'Tidak aktif'),
          if (widget.onOpenFile != null)
            TextButton.icon(
              onPressed: _pending || _transactionBusy ? null : () {
                if (_allowed && _files.canRead &&
                    _files.items.contains(record)) {
                  widget.onOpenFile?.call(record);
                }
              },
              icon: const Icon(Icons.folder_open),
              label: const Text('Buka kandungan fail'),
            ),
          if (_canUpdate)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _pending || _transactionBusy
                    ? null : () => _openEditor(record),
                icon: const Icon(Icons.edit),
                label: const Text('Kemaskini'),
              ),
            ),
        ],
        if (_files.error != null)
          const Text('Halaman tambahan gagal dimuatkan. Sila cuba semula.'),
        if (_files.loadingMore)
          const Center(child: CircularProgressIndicator())
        else if (_files.hasMore)
          OutlinedButton(onPressed: _files.loadMore,
            child: const Text('Muat lagi')),
      ],
    ));
  }
}


/// Memory-only form. Dispatch is delegated to the guarded page controller.
class _FileEditorPreview extends StatefulWidget {
  const _FileEditorPreview({
    super.key,
    required this.record,
    required this.initialDraft,
    required this.onDraftChanged,
    required this.allowsAccess,
    required this.canSave,
    required this.isBusy,
    required this.onSave,
    required this.onCancel,
  });

  final FileReference? record;
  final LiveFileEditorDraft? initialDraft;
  final void Function(String, String, bool) onDraftChanged;
  final bool Function() allowsAccess;
  final bool Function() canSave;
  final bool isBusy;
  final Future<void> Function(String, String, bool) onSave;
  final VoidCallback onCancel;

  @override
  State<_FileEditorPreview> createState() => _FileEditorPreviewState();
}

class _FileEditorPreviewState extends State<_FileEditorPreview> {
  late final TextEditingController _number;
  late final TextEditingController _title;
  late bool _active;
  bool _reviewed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final draft = widget.initialDraft;
    _number = TextEditingController(
      text: draft?.number ?? widget.record?.fileNumber ?? '',
    );
    _title = TextEditingController(
      text: draft?.title ?? widget.record?.title ?? '',
    );
    _active = draft?.active ?? widget.record?.isActive ?? true;
  }

  bool _validText(String value, int max) =>
      CorrespondenceFileTransactionController.validText(value, max);

  void _inputChanged() {
    if (!mounted || !widget.allowsAccess()) return;
    widget.onDraftChanged(_number.text, _title.text, _active);
    if (_reviewed || _error != null) {
      setState(() {
        _reviewed = false;
        _error = null;
      });
    }
  }

  void _review() {
    if (!mounted || !widget.allowsAccess() || widget.isBusy) return;
    String? error;
    if (!_validText(_number.text, 200)) {
      error = 'Masukkan nombor fail yang sah (maksimum 200 aksara).';
    } else if (!_validText(_title.text, 500)) {
      error = 'Masukkan tajuk fail yang sah (maksimum 500 aksara).';
    }
    setState(() {
      _error = error;
      _reviewed = error == null;
    });
  }

  @override
  void dispose() {
    _number.dispose();
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Text('Akses borang tidak tersedia.');
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final record = widget.record;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            record == null ? 'Daftar Nombor Fail' : 'Kemaskini Fail',
            style: AppTypography.headingSmall(isDark),
          ),
          const SizedBox(height: 8),
          Text(_writeReleased
              ? 'Semak maklumat sebelum menghantar transaksi.'
              : 'Semakan borang sahaja. Gunakan input rekaan. '
                  'Tiada perubahan dihantar ke pangkalan data.'),
          const SizedBox(height: 16),
          TextField(
            controller: _number,
            readOnly: record != null,
            enabled: !widget.isBusy,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Nombor fail induk *'),
            onChanged: (_) => _inputChanged(),
          ),
          if (record != null)
            const Text('Nombor fail induk tidak boleh diubah.'),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            enabled: !widget.isBusy,
            maxLength: 500,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Tajuk fail *'),
            onChanged: (_) => _inputChanged(),
          ),
          if (record != null) ...[
            SwitchListTile(
              title: const Text('Fail aktif'),
              value: _active,
              onChanged: widget.isBusy ? null : (value) {
                if (!widget.allowsAccess()) return;
                setState(() {
                  _active = value;
                  _reviewed = false;
                  _error = null;
                });
                widget.onDraftChanged(_number.text, _title.text, _active);
              },
            ),
            Text('Versi rekod: ${record.version}'),
          ],
          if (_error != null)
            Text(_error!, style: TextStyle(
              color: Theme.of(context).colorScheme.error,
            )),
          if (_reviewed) ...[
            const SizedBox(height: 12),
            const Text('Borang sah untuk semakan. Tiada rekod disimpan.'),
            if (record != null)
              Text('Status fail: ${_active ? "Aktif" : "Tidak aktif"}'),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: widget.isBusy ? null : _review,
            child: const Text('Semak borang'),
          ),
          ElevatedButton(
            onPressed: !_reviewed || widget.isBusy || !widget.canSave()
                ? null
                : () {
                    if (!widget.allowsAccess() || !widget.canSave()) return;
                    unawaited(widget.onSave(_number.text, _title.text, _active));
                  },
            child: Text(_writeReleased
                ? 'Simpan' : 'Simpan (belum diaktifkan)'),
          ),
          if (widget.isBusy)
            const Center(child: CircularProgressIndicator()),
          TextButton(
            onPressed: widget.isBusy ? null : widget.onCancel,
            child: const Text('Batal'),
          ),
        ],
      ),
    );
  }
}
