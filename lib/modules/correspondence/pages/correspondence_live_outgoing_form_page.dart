// UPP ONE — Module 3.5C-3C-2. Live outgoing registration, gated writes.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_outgoing_transaction_controller.dart';
import '../controllers/correspondence_incoming_transaction_controller.dart'
    show correspondenceRegistrationWritesEnabled;
import '../models/correspondence_request_models.dart';
import '../controllers/correspondence_live_mutation_controller.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_transaction_recovery.dart';
import '../models/correspondence_models.dart';
import '../repositories/supabase_correspondence_repository.dart';

bool get _writeReleased => correspondenceRegistrationWritesEnabled;

class CorrespondenceLiveOutgoingFormPage extends StatefulWidget {
  const CorrespondenceLiveOutgoingFormPage({
    super.key,
    required this.scope,
    required this.mutation,
    required this.recovery,
    required this.allowsAccess,
    required this.onBack,
  });

  final CorrespondenceReadScope scope;
  final CorrespondenceLiveMutationController mutation;
  final CorrespondenceTransactionRecovery recovery;
  final bool Function() allowsAccess;
  final VoidCallback onBack;

  @override
  State<CorrespondenceLiveOutgoingFormPage> createState() =>
      _CorrespondenceLiveOutgoingFormPageState();
}

class _CorrespondenceLiveOutgoingFormPageState
    extends State<CorrespondenceLiveOutgoingFormPage> {
  final _form = GlobalKey<FormState>();
  final _fileQuery = TextEditingController();
  final _volume = TextEditingController();
  final _sequence = TextEditingController();
  FileReference? _selectedFile;
  bool _pickerOpen = false;
  bool _fileVerified = false;
  bool _searching = false;
  int _searchTicket = 0;
  Timer? _searchDebounce;
  List<FileReference> _matches = [];
  String? _fileMessage;
  late final SupabaseCorrespondenceRepository _repository;
  final _reference = TextEditingController();
  final _subject = TextEditingController();
  final _sender = TextEditingController();
  final _recipient = TextEditingController();
  final _letterDate = TextEditingController();
  final _category = TextEditingController();
  final _notes = TextEditingController();
  LetterPriority _priority = LetterPriority.normal;
  LetterVisibility _visibility = LetterVisibility.restricted;

  late final CorrespondenceOutgoingTransactionController _transaction;
  bool _reviewed = false;
  bool _restored = false;
  bool _busy = false;
  String? _message;
  OutgoingRegistrationVerification? _proof;

  bool get _allowed {
    try {
      return mounted && widget.scope.isCurrent &&
          identical(widget.mutation.scope, widget.scope) &&
          widget.mutation.canRead && widget.allowsAccess() &&
          widget.recovery.outgoingPageOpen(widget.scope.identity);
    } catch (_) {
      return false;
    }
  }

  bool get _canEdit =>
      _allowed && !_busy && !_transaction.hasPendingTransaction;

  List<TextEditingController> get _fields => [
    _fileQuery, _volume, _sequence, _reference, _subject, _sender, _recipient,
    _letterDate, _category, _notes,
  ];

  OutgoingRegistrationInput get _input => OutgoingRegistrationInput(
    fileReferenceId: _selectedFile?.id,
    referenceNumber: _reference.text,
    subject: _subject.text,
    sender: _sender.text,
    recipient: _recipient.text,
    letterDate: _letterDate.text,
    category: _category.text,
    notes: _notes.text,
    priority: _priority,
    visibility: _visibility,
  );

  @override
  void initState() {
    super.initState();
    _repository = SupabaseCorrespondenceRepository();
    _transaction = CorrespondenceOutgoingTransactionController(
      mutation: widget.mutation,
      repository: _repository,
      allowsAccess: () => _allowed,
      allowsRegistration: () => _allowed,
    );
    if (!_allowed) {
      return;
    }
    final draft = widget.recovery.outgoingDraft(widget.scope.identity);
    if (draft == null) {
      return;
    }
    _selectedFile = draft.selectedFile;
    _fileQuery.text = draft.fileQuery;
    _volume.text = draft.volume;
    _sequence.text = draft.sequence;
    _pickerOpen = draft.pickerOpen;
    _reference.text = draft.referenceNumber;
    _subject.text = draft.subject;
    _sender.text = draft.sender;
    _recipient.text = draft.recipient;
    _letterDate.text = draft.letterDate;
    _category.text = draft.category;
    _notes.text = draft.notes;
    _priority = draft.priority;
    _visibility = draft.visibility;
    _restored = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_canEdit && _selectedFile != null) {
        unawaited(_recheckFile());
      } else if (_canEdit && _pickerOpen) {
        unawaited(_searchFiles());
      }
    });
  }

  void _saveDraft() {
    if (!_canEdit) {
      return;
    }
    widget.recovery.saveOutgoingDraft(widget.scope.identity, (
      selectedFile: _selectedFile,
      fileQuery: _fileQuery.text,
      volume: _volume.text,
      sequence: _sequence.text,
      pickerOpen: _pickerOpen,
      referenceNumber: _reference.text,
      subject: _subject.text,
      sender: _sender.text,
      recipient: _recipient.text,
      letterDate: _letterDate.text,
      category: _category.text,
      notes: _notes.text,
      priority: _priority,
      visibility: _visibility,
    ));
  }

  void _changed() {
    if (!_canEdit) {
      return;
    }
    _saveDraft();
    setState(() {
      _reviewed = false;
      _message = null;
    });
  }

  String? _textError(String? value, int max, bool requiredField, bool multiline) {
    final raw = value ?? '';
    final text = raw.trim();
    if (requiredField && text.isEmpty) {
      return 'Medan ini wajib diisi.';
    }
    if (text.runes.length > max) {
      return 'Maksimum $max aksara.';
    }
    if (multiline ? raw.contains('\u0000') : raw.runes.any(
        (code) => code < 32 || (code >= 127 && code <= 159))) {
      return 'Medan mengandungi aksara tidak sah.';
    }
    return null;
  }

  String? _dateError(String? value, bool requiredField) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return requiredField ? 'Tarikh wajib diisi.' : null;
    }
    try {
      RpcJson.date(text);
      return null;
    } catch (_) {
      return 'Masukkan tarikh sah (YYYY-MM-DD).';
    }
  }

  Widget _text(
    TextEditingController controller, String label, int max, {
    bool requiredField = false,
    int lines = 1,
    bool multiline = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: _canEdit,
      maxLines: lines,
      maxLength: max,
      decoration: InputDecoration(
        labelText: requiredField ? '$label *' : label,
        border: const OutlineInputBorder(),
      ),
      validator: (value) => _textError(value, max, requiredField, multiline),
      onChanged: (_) => _changed(),
    ),
  );

  Widget _date(
    TextEditingController controller, String label, {
    bool requiredField = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: _canEdit,
      maxLength: 10,
      decoration: InputDecoration(
        labelText: requiredField ? '$label *' : label,
        hintText: 'YYYY-MM-DD',
        border: const OutlineInputBorder(),
      ),
      validator: (value) => _dateError(value, requiredField),
      onChanged: (_) => _changed(),
    ),
  );

  String get _generatedReference {
    final file = _selectedFile;
    if (file == null) {
      return '';
    }
    final volume = _volume.text.trim();
    final sequence = _sequence.text.trim();
    return '${file.fileNumber}${volume.isEmpty ? '' : ' JLD $volume'}'
        '${sequence.isEmpty ? '' : ' ($sequence)'}';
  }

  bool get _validParts => [_volume.text.trim(), _sequence.text.trim()].every(
    (part) => part.isEmpty || RegExp(r'^[0-9]{1,10}$').hasMatch(part),
  );

  bool get _referenceReady => _selectedFile == null ||
      (_fileVerified && _validParts && _generatedReference.runes.length <= 200 &&
          _reference.text.trim() == _generatedReference);

  void _scheduleSearch() {
    _searchDebounce?.cancel();
    ++_searchTicket;
    setState(() {
      _matches = [];
      _searching = true;
      _fileMessage = null;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (_canEdit && _pickerOpen) {
        unawaited(_searchFiles());
      }
    });
  }

  Future<void> _searchFiles() async {
    _searchDebounce?.cancel();
    if (!_canEdit || _selectedFile != null) {
      return;
    }
    final ticket = ++_searchTicket;
    final query = _fileQuery.text.trim();
    if (query.runes.length > 200 || query.runes.any(
        (code) => code < 32 || (code >= 127 && code <= 159))) {
      setState(() {
        _matches = [];
        _searching = false;
        _fileMessage = 'Carian tidak sah.';
      });
      return;
    }
    setState(() {
      _searching = true;
      _matches = [];
      _fileMessage = null;
    });
    try {
      final page = await _repository.listFiles(
        CorrespondenceRequest.listFiles(search: query.isEmpty ? null : query,
            activeOnly: true, limit: 20),
        expectedIdentity: widget.scope.identity,
      );
      if (!_canEdit || ticket != _searchTicket) {
        return;
      }
      setState(() {
        _matches = page.items.where((file) => file.isActive).toList();
        _fileMessage = _matches.isEmpty ? 'Tiada fail aktif sepadan.' :
            page.nextCursor != null ? 'Perincikan carian untuk padanan lain.' : null;
      });
    } catch (_) {
      if (_canEdit && ticket == _searchTicket) {
        setState(() => _fileMessage = 'Carian tidak tersedia. Cuba semula.');
      }
    } finally {
      if (_canEdit && ticket == _searchTicket) {
        setState(() => _searching = false);
      }
    }
  }

  Future<bool> _recheckFile() async {
    final original = _selectedFile;
    if (!_canEdit || original == null) {
      return false;
    }
    final ticket = ++_searchTicket;
    setState(() {
      _searching = true;
      _fileVerified = false;
      _fileMessage = null;
    });
    FileReference? fresh;
    try {
      CorrespondenceCursor? cursor;
      for (var i = 0; i < 20; i++) {
        final page = await _repository.listFiles(
          CorrespondenceRequest.listFiles(search: original.fileNumber,
              activeOnly: true, limit: 100, cursor: cursor),
          expectedIdentity: widget.scope.identity,
        );
        if (!_canEdit || ticket != _searchTicket) {
          return false;
        }
        for (final item in page.items) {
          if (item.id == original.id && item.isActive &&
              item.fileNumber == original.fileNumber) {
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
      // An unavailable read cannot authorize a cached file selection.
    }
    if (!_canEdit || ticket != _searchTicket) {
      return false;
    }
    setState(() {
      _searching = false;
      _fileVerified = fresh != null;
      if (fresh != null) {
        _selectedFile = fresh;
      }
      _fileMessage = fresh == null ? 'Fail belum dapat disahkan. Semak semula atau tukar fail.' : null;
    });
    _saveDraft();
    return fresh != null;
  }

  Widget _referencePicker() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        onPressed: !_canEdit ? null : () {
          _pickerOpen = !_pickerOpen;
          if (!_pickerOpen && _selectedFile == null) {
            _searchDebounce?.cancel();
            ++_searchTicket;
            _matches = [];
            _searching = false;
            _fileMessage = null;
          }
          _changed();
          if (_pickerOpen && _selectedFile == null) {
            unawaited(_searchFiles());
          }
        },
        icon: const Icon(Icons.search),
        label: Text(_pickerOpen ? 'Tutup carian fail' : 'Cari nombor fail induk'),
      ),
      if (_selectedFile != null) ...[
        if (_fileVerified) Text('${_selectedFile!.fileNumber} — ${_selectedFile!.title}'),
        Text(_fileVerified ? 'Fail aktif disahkan' : 'Fail belum disahkan'),
        TextButton(onPressed: !_canEdit || _searching ? null : () => unawaited(_recheckFile()),
            child: const Text('Semak semula fail')),
        TextButton(onPressed: !_canEdit ? null : () {
          ++_searchTicket;
          _selectedFile = null;
          _fileVerified = false;
          _searching = false;
          _matches = [];
          _fileMessage = null;
          _volume.clear();
          _sequence.clear();
          _reference.clear();
          _pickerOpen = true;
          _changed();
          unawaited(_searchFiles());
        }, child: const Text('Tukar / buang pautan fail')),
        _text(_volume, 'Jilid (pilihan)', 10),
        _text(_sequence, 'No. turutan (pilihan)', 10),
        if (_fileVerified) Text('Pratonton: $_generatedReference'),
        if (!_validParts) const Text('Jilid dan turutan mesti dalam angka.'),
        OutlinedButton(onPressed: !_canEdit || !_fileVerified || !_validParts ||
            _generatedReference.runes.length > 200 ? null : () {
          _reference.text = _generatedReference;
          _pickerOpen = false;
          _changed();
        }, child: const Text('Gunakan nombor rujukan')),
        if (!_referenceReady) const Text('Sahkan fail dan gunakan nombor rujukan yang dijana.'),
      ] else if (_pickerOpen) ...[
        TextField(controller: _fileQuery, maxLength: 200, enabled: _canEdit,
          decoration: const InputDecoration(labelText: 'Cari nombor atau tajuk fail'),
          onChanged: (_) {
            _changed();
            _scheduleSearch();
          }),
        for (final file in _matches)
          TextButton(onPressed: !_canEdit || _searching ? null : () {
            _selectedFile = file;
            _fileVerified = false;
            _reference.clear();
            _changed();
            unawaited(_recheckFile());
          }, child: Text('${file.fileNumber} — ${file.title}')),
      ],
      if (_searching) const Center(child: CircularProgressIndicator()),
      if (_fileMessage != null) Text(_fileMessage!),
      if (_selectedFile == null) const Text('Rujukan manual dibenarkan tanpa pautan fail.'),
      const SizedBox(height: 12),
    ],
  );

  void _review() {
    if (!_canEdit) {
      return;
    }
    final valid = (_form.currentState?.validate() ?? false) && _input.isValid &&
        _referenceReady;
    setState(() {
      _reviewed = valid;
      _message = valid ? null : 'Sila semak medan yang tidak sah.';
    });
  }

  void _reset() {
    if (!_canEdit) {
      return;
    }
    _form.currentState?.reset();
    for (final field in _fields) {
      field.clear();
    }
    _searchDebounce?.cancel();
    ++_searchTicket;
    _selectedFile = null;
    _fileVerified = false;
    _pickerOpen = false;
    _searching = false;
    _matches = [];
    _fileMessage = null;
    widget.recovery.clearOutgoingDraft();
    setState(() {
      _priority = LetterPriority.normal;
      _visibility = LetterVisibility.restricted;
      _reviewed = false;
      _restored = false;
      _message = null;
      _proof = null;
    });
  }

  Future<void> _submit() async {
    if (!_canEdit || !_reviewed || !_writeReleased ||
        !_transaction.canRegister || !(_form.currentState?.validate() ?? false) ||
        !_input.isValid || !_referenceReady) {
      return;
    }
    if (_selectedFile != null && !await _recheckFile()) {
      return;
    }
    if (!_canEdit || !_reviewed || !_referenceReady) {
      return;
    }
    final input = _input;
    setState(() {
      _busy = true;
      _proof = null;
      _message = null;
    });
    try {
      final accepted = await _transaction.register(input);
      if (_allowed && !accepted && !_transaction.hasPendingTransaction) {
        _message = 'Permintaan tidak tersedia. Sila semak akses dan sesi.';
      }
    } catch (_) {
      if (_allowed) {
        _message = 'Keputusan belum disahkan. Semak status transaksi.';
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _retry() async {
    if (!_allowed || _busy || !_writeReleased ||
        !_transaction.canRetryCreation) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _proof = null;
    });
    try {
      await _transaction.retryCreation();
    } catch (_) {
      if (_allowed) {
        _message = 'Keputusan belum disahkan.';
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _verify() async {
    if (!_allowed || _busy ||
        _transaction.outgoingPhase != CorrespondenceTransactionPhase.confirmed) {
      return;
    }
    setState(() {
      _busy = true;
      _proof = null;
      _message = null;
    });
    try {
      final proof = await _transaction.verify();
      if (_allowed) {
        _proof = proof;
        if (proof == null) {
          _message = 'Rekod belum dapat disahkan. Cuba semak semula.';
        }
      }
    } catch (_) {
      if (_allowed) {
        _message = 'Rekod belum dapat disahkan.';
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  OutgoingRegistrationVerification? get _visibleProof {
    final proof = _proof;
    final snapshot = widget.mutation.outgoingTransaction;
    if (!_allowed || proof == null || snapshot == null ||
        snapshot.generation != proof.generation ||
        snapshot.phase != CorrespondenceTransactionPhase.confirmed) {
      return null;
    }
    return proof;
  }

  void _acknowledgeVerified() {
    final proof = _visibleProof;
    if (_busy || proof == null) {
      return;
    }
    if (_transaction.acknowledgeVerified(proof)) {
      _reset();
      setState(() => _message = 'Pendaftaran telah disahkan melalui rekod sebenar.');
    }
  }

  void _acknowledgeRejected() {
    if (!_allowed || _busy) {
      return;
    }
    if (_transaction.acknowledgeRejected()) {
      _reset();
      setState(() => _message = 'Pendaftaran ditolak. Sila isi dan semak semula.');
    }
  }

  Widget _transactionPanel() {
    final phase = _transaction.outgoingPhase;
    final proof = _visibleProof;
    return AppCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Status transaksi'),
        const SizedBox(height: 8),
        Text(switch (phase) {
          null => 'Transaksi lain belum diselesaikan. Kembali ke fungsi asal.',
          CorrespondenceTransactionPhase.idle => 'Tiada transaksi.',
          CorrespondenceTransactionPhase.dispatched => 'Permintaan sedang diproses.',
          CorrespondenceTransactionPhase.outcomeUnknown =>
            'Keputusan tidak diketahui. Jangan daftar semula dengan permintaan baharu.',
          CorrespondenceTransactionPhase.confirmed =>
            'Respons diterima. Sahkan rekod sebenar sebelum meneruskan.',
          CorrespondenceTransactionPhase.rejected =>
            'Permintaan ditolak. Akui penolakan sebelum mengisi semula.',
          CorrespondenceTransactionPhase.conflict =>
            'Konflik transaksi. Rujuk pentadbir sebelum meneruskan.',
        }),
        if (phase == CorrespondenceTransactionPhase.outcomeUnknown)
          OutlinedButton(
            onPressed: !_busy && _writeReleased && _transaction.canRetryCreation
                ? () => unawaited(_retry()) : null,
            child: const Text('Cuba semula permintaan sama'),
          ),
        if (phase == CorrespondenceTransactionPhase.confirmed) ...[
          OutlinedButton(
            onPressed: _busy ? null : () => unawaited(_verify()),
            child: const Text('Semak rekod sebenar'),
          ),
          if (proof != null) ...[
            Text('Nombor rujukan: ${proof.record.referenceNumber ?? "—"}'),
            Text('Tajuk: ${proof.record.subject}'),
            Text('Versi rekod: ${proof.record.version}'),
            OutlinedButton(
              onPressed: _busy ? null : _acknowledgeVerified,
              child: const Text('Akui rekod disahkan'),
            ),
          ],
        ],
        if (phase == CorrespondenceTransactionPhase.rejected)
          OutlinedButton(
            onPressed: _busy ? null : _acknowledgeRejected,
            child: const Text('Akui penolakan'),
          ),
      ],
    ));
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    ++_searchTicket;
    _transaction.dispose();
    for (final field in _fields) {
      field.dispose();
    }
    // The session owner retains or clears the draft, never this widget.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.mutation,
    builder: (context, _) {
      if (!_allowed) {
        return const Center(child: Text('Akses pendaftaran tidak tersedia.'));
      }
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : widget.onBack,
              icon: const Icon(Icons.arrow_back),
              label: const Text('Kembali ke Surat Menyurat'),
            ),
          ),
          Text('Daftar Surat Keluar (sebenar)',
              style: AppTypography.headingLarge(isDark)),
          const SizedBox(height: 12),
          AppCard(child: Text(_writeReleased
              ? 'Pendaftaran melalui RPC Supabase.'
              : 'MOD SEMAKAN — Gunakan data rekaan. Simpan belum diaktifkan.')),
          const SizedBox(height: 12),
          if (_message != null) ...[
            Text(_message!),
            const SizedBox(height: 12),
          ],
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (_transaction.hasPendingTransaction)
            _transactionPanel()
          else ...[
            if (_restored)
              const Text('Input dipulihkan daripada sesi ini. Sila semak semula.'),
            AppCard(child: Form(key: _form, child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Maklumat surat', style: AppTypography.headingSmall(isDark)),
                const SizedBox(height: 12),
                _referencePicker(),
                _text(_reference, 'Nombor rujukan surat', 200),
                _date(_letterDate, 'Tarikh surat'),
                _text(_subject, 'Tajuk surat', 500, requiredField: true, lines: 2),
                _text(_sender, 'Pengirim', 500, requiredField: true),
                _text(_recipient, 'Penerima', 500, requiredField: true),
                _text(_category, 'Kategori', 100),
                DropdownButton<LetterPriority>(
                  isExpanded: true,
                  value: _priority,
                  items: const [
                    DropdownMenuItem(value: LetterPriority.normal, child: Text('Keutamaan: Biasa')),
                    DropdownMenuItem(value: LetterPriority.urgent, child: Text('Keutamaan: Segera')),
                    DropdownMenuItem(value: LetterPriority.critical, child: Text('Keutamaan: Kritikal')),
                  ],
                  onChanged: !_canEdit ? null : (value) {
                    if (value != null && _canEdit) {
                      _priority = value;
                      _changed();
                    }
                  },
                ),
                DropdownButton<LetterVisibility>(
                  isExpanded: true,
                  value: _visibility,
                  items: const [
                    DropdownMenuItem(value: LetterVisibility.restricted, child: Text('Keterlihatan: Terhad')),
                    DropdownMenuItem(value: LetterVisibility.normal, child: Text('Keterlihatan: Biasa')),
                  ],
                  onChanged: !_canEdit ? null : (value) {
                    if (value != null && _canEdit) {
                      _visibility = value;
                      _changed();
                    }
                  },
                ),
                const SizedBox(height: 12),
                _text(_notes, 'Catatan', 4000, lines: 3, multiline: true),
                const Text('* Medan wajib'),
                const SizedBox(height: 12),
                if (_reviewed)
                  Text(_writeReleased
                      ? 'Semakan input lulus.'
                      : 'Semakan input lulus. Tiada rekod disimpan.'),
                OutlinedButton(
                  onPressed: _canEdit ? _review : null,
                  child: const Text('Semak borang'),
                ),
                ElevatedButton(
                  onPressed: _canEdit && _reviewed && _writeReleased &&
                          _transaction.canRegister
                      ? () => unawaited(_submit()) : null,
                  child: Text(_writeReleased ? 'Simpan' : 'Simpan (belum diaktifkan)'),
                ),
                TextButton(
                  onPressed: _canEdit ? _reset : null,
                  child: const Text('Set semula'),
                ),
                TextButton(
                  onPressed: _canEdit ? widget.onBack : null,
                  child: const Text('Batal'),
                ),
              ],
            ))),
          ],
        ],
      );
    },
  );
}
