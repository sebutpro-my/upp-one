// UPP ONE — Module 3.5C-3B-2. Live incoming registration, gated writes.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_incoming_transaction_controller.dart';
import '../controllers/correspondence_live_mutation_controller.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_transaction_recovery.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../widgets/correspondence_calendar_field.dart';
import '../repositories/supabase_correspondence_repository.dart';

bool get _writeReleased => correspondenceRegistrationWritesEnabled;

class CorrespondenceLiveIncomingFormPage extends StatefulWidget {
  const CorrespondenceLiveIncomingFormPage({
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
  State<CorrespondenceLiveIncomingFormPage> createState() =>
      _CorrespondenceLiveIncomingFormPageState();
}

class _CorrespondenceLiveIncomingFormPageState
    extends State<CorrespondenceLiveIncomingFormPage> {
  final _form = GlobalKey<FormState>();
  final _registration = TextEditingController();
  final _reference = TextEditingController();
  final _subject = TextEditingController();
  final _sender = TextEditingController();
  final _recipient = TextEditingController();
  final _receivedDate = TextEditingController();
  final _letterDate = TextEditingController();
  final _category = TextEditingController();
  final _notes = TextEditingController();
  final _fileQuery = TextEditingController();
  final _repository = SupabaseCorrespondenceRepository();
  FileReference? _selectedFile;
  List<FileReference> _fileMatches = const [];
  bool _fileSearching = false;
  bool _pickerOpen = false;
  String? _fileMessage;
  int _fileTicket = 0;
  LetterPriority _priority = LetterPriority.normal;
  LetterVisibility _visibility = LetterVisibility.restricted;

  late final CorrespondenceIncomingTransactionController _transaction;
  bool _reviewed = false;
  bool _restored = false;
  bool _busy = false;
  String? _message;
  IncomingRegistrationVerification? _proof;

  bool get _allowed {
    try {
      return mounted && widget.scope.isCurrent &&
          identical(widget.mutation.scope, widget.scope) &&
          widget.mutation.canRead && widget.allowsAccess() &&
          widget.recovery.incomingPageOpen(widget.scope.identity);
    } catch (_) {
      return false;
    }
  }

  bool get _canEdit =>
      _allowed && !_busy && !_transaction.hasPendingTransaction;

  List<TextEditingController> get _fields => [
    _registration, _reference, _subject, _sender, _recipient,
    _receivedDate, _letterDate, _category, _notes, _fileQuery,
  ];

  IncomingRegistrationInput get _input => IncomingRegistrationInput(
    fileReferenceId: _selectedFile?.id,
    registrationNumber: _registration.text,
    referenceNumber: _reference.text,
    subject: _subject.text,
    sender: _sender.text,
    recipient: _recipient.text,
    receivedDate: _receivedDate.text,
    letterDate: _letterDate.text,
    category: _category.text,
    notes: _notes.text,
    priority: _priority,
    visibility: _visibility,
  );

  @override
  void initState() {
    super.initState();
    _transaction = CorrespondenceIncomingTransactionController(
      mutation: widget.mutation,
      repository: SupabaseCorrespondenceRepository(),
      allowsAccess: () => _allowed,
      allowsRegistration: () => _allowed,
    );
    if (!_allowed) {
      return;
    }
    final draft = widget.recovery.incomingDraft(widget.scope.identity);
    if (draft == null) {
      return;
    }
    _selectedFile = draft.selectedFile;
    _registration.text = draft.registrationNumber;
    _reference.text = draft.referenceNumber;
    _subject.text = draft.subject;
    _sender.text = draft.sender;
    _recipient.text = draft.recipient;
    _receivedDate.text = draft.receivedDate;
    _letterDate.text = draft.letterDate;
    _category.text = draft.category;
    _notes.text = draft.notes;
    _priority = draft.priority;
    _visibility = draft.visibility;
    _restored = true;
  }

  void _saveDraft() {
    if (!_canEdit) {
      return;
    }
    widget.recovery.saveIncomingDraft(widget.scope.identity, (
      selectedFile: _selectedFile,
      registrationNumber: _registration.text,
      referenceNumber: _reference.text,
      subject: _subject.text,
      sender: _sender.text,
      recipient: _recipient.text,
      receivedDate: _receivedDate.text,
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
      return 'Pilih tarikh yang sah.';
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
    child: CorrespondenceCalendarField(
      value: controller.text, label: label, requiredField: requiredField,
      canEdit: () => _canEdit,
      validator: (value) => _dateError(value, requiredField),
      onChanged: (value) {
        if (!_canEdit) return;
        controller.text = value;
        _changed();
      },
    ),
  );

  Future<void> _searchFiles() async {
    if (!_canEdit || _fileSearching) return;
    final query = _fileQuery.text.trim();
    if (query.runes.length > 200 || query.runes.any(
        (code) => code < 32 || (code >= 127 && code <= 159))) {
      setState(() => _fileMessage = 'Carian tidak sah.');
      return;
    }
    final ticket = ++_fileTicket;
    setState(() {
      _fileSearching = true;
      _fileMatches = const [];
      _fileMessage = null;
    });
    try {
      final page = await _repository.listFiles(
        CorrespondenceRequest.listFiles(search: query.isEmpty ? null : query,
            activeOnly: true, limit: 30),
        expectedIdentity: widget.scope.identity,
      );
      if (!_canEdit || ticket != _fileTicket) return;
      setState(() {
        _fileMatches = page.items.where((file) => file.isActive).toList();
        _fileMessage = _fileMatches.isEmpty ? 'Tiada fail aktif sepadan.' :
            page.hasMore ? 'Perincikan carian untuk melihat padanan lain.' : null;
      });
    } catch (_) {
      if (_canEdit && ticket == _fileTicket) {
        setState(() => _fileMessage = 'Carian tidak tersedia. Cuba semula.');
      }
    } finally {
      if (mounted && ticket == _fileTicket) {
        setState(() => _fileSearching = false);
      }
    }
  }

  Widget _filePicker() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Fail rujukan (pilihan)'),
      if (_selectedFile != null) ...[
        Text('${_selectedFile!.fileNumber} — ${_selectedFile!.title}'),
        TextButton(onPressed: !_canEdit ? null : () {
          setState(() { _selectedFile = null; _pickerOpen = false; });
          _changed();
        }, child: const Text('Buang pilihan fail')),
      ] else ...[
        OutlinedButton(onPressed: !_canEdit || _fileSearching ? null : () {
          setState(() => _pickerOpen = !_pickerOpen);
          if (_pickerOpen) unawaited(_searchFiles());
        }, child: Text(_pickerOpen ? 'Tutup carian fail' : 'Pilih fail sedia ada')),
        if (_pickerOpen) ...[
          TextField(controller: _fileQuery, maxLength: 200,
            enabled: _canEdit && !_fileSearching,
            decoration: const InputDecoration(labelText: 'Nombor fail / tajuk'),
            onChanged: (_) => setState(() {
              _fileMatches = const []; _fileMessage = null;
            }),
            onSubmitted: (_) => unawaited(_searchFiles())),
          OutlinedButton(onPressed: _canEdit && !_fileSearching ? _searchFiles : null,
            child: const Text('Cari fail')),
          if (_fileSearching) const LinearProgressIndicator(),
          if (_fileMessage != null) Text(_fileMessage!),
          for (final file in _fileMatches)
            TextButton(onPressed: !_canEdit || _fileSearching ? null : () {
              setState(() {
                _selectedFile = file; _pickerOpen = false; _fileMatches = const [];
              });
              _changed();
            }, child: Text('${file.fileNumber} — ${file.title}')),
        ],
      ],
      const SizedBox(height: 12),
    ],
  );

  void _review() {
    if (!_canEdit) {
      return;
    }
    final valid = (_form.currentState?.validate() ?? false) && _input.isValid;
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
    ++_fileTicket;
    widget.recovery.clearIncomingDraft();
    setState(() {
      _selectedFile = null;
      _fileMatches = const [];
      _fileSearching = false;
      _pickerOpen = false;
      _fileMessage = null;
      _priority = LetterPriority.normal;
      _visibility = LetterVisibility.restricted;
      _reviewed = false;
      _restored = false;
      _message = null;
      _proof = null;
    });
  }

  Future<bool> _selectedFileStillAvailable(FileReference file) async {
    CorrespondenceCursor? cursor;
    for (var i = 0; i < 20; i++) {
      final page = await _repository.listFiles(
        CorrespondenceRequest.listFiles(search: file.fileNumber,
            activeOnly: true, limit: 100, cursor: cursor),
        expectedIdentity: widget.scope.identity,
      );
      if (!_allowed || _selectedFile?.id != file.id) return false;
      if (page.items.any((item) => item.id == file.id && item.isActive)) return true;
      cursor = page.nextCursor;
      if (cursor == null) break;
    }
    return false;
  }

  Future<void> _submit() async {
    if (!_canEdit || !_reviewed || !_writeReleased ||
        !_transaction.canRegister || !(_form.currentState?.validate() ?? false) ||
        !_input.isValid) {
      return;
    }
    if (_fileSearching) return;
    final input = _input;
    setState(() {
      _busy = true;
      _proof = null;
      _message = null;
    });
    try {
      final file = _selectedFile;
      if (file != null) {
        bool available = false;
        try {
          available = await _selectedFileStillAvailable(file);
        } catch (_) {
          // A failed catalogue read is not proof of an active selection.
        }
        if (!_allowed) return;
        if (!available) {
          setState(() {
            _reviewed = false;
            _message = 'Fail belum dapat disahkan sebagai aktif. Pilih fail lain atau semak semula.';
          });
          return;
        }
      }
      if (!_allowed) return;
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
        _transaction.incomingPhase != CorrespondenceTransactionPhase.confirmed) {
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

  IncomingRegistrationVerification? get _visibleProof {
    final proof = _proof;
    final snapshot = widget.mutation.incomingTransaction;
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
    final phase = _transaction.incomingPhase;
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
            Text('Nombor pendaftaran: ${proof.record.registrationNumber ?? "—"}'),
            Text('Tajuk: ${proof.record.subject}'),
            Text('Versi rekod: ${proof.record.version}'),
            Text(proof.record.fileReferenceId == null ? 'Tiada fail dipautkan' : 'Fail rujukan dipautkan dan disahkan'),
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
          Text('Daftar Surat Masuk (sebenar)',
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
                _text(_registration, 'Nombor pendaftaran', 200, requiredField: true),
                _text(_reference, 'Nombor rujukan surat', 200),
                _filePicker(),
                _date(_receivedDate, 'Tarikh terima', requiredField: true),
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
                  onPressed: _canEdit && !_fileSearching && _reviewed && _writeReleased &&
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
