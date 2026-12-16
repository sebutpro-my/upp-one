import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_mutation_controller.dart';
import '../repositories/supabase_correspondence_repository.dart';
import '../repositories/correspondence_simulated_registration.dart';
import '../models/correspondence_result_models.dart';
import '../repositories/correspondence_form_recovery.dart';

/// Local registration only. Temporary browser recovery for simulated input.
class CorrespondenceOutgoingFormPage extends StatefulWidget {
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final CorrespondenceReadScope scope;
  final bool Function() allowsRegistration;
  final SimulatedCorrespondenceRegistration registrationStore;
  final List<FileReference> fileReferences;

  const CorrespondenceOutgoingFormPage({
    super.key,
    required this.allowsAccess,
    required this.onBack,
    required this.scope,
    required this.allowsRegistration,
    required this.registrationStore,
    this.fileReferences = const <FileReference>[],
  });

  @override
  State<CorrespondenceOutgoingFormPage> createState() =>
      _CorrespondenceOutgoingFormPageState();
}

class _CorrespondenceOutgoingFormPageState
    extends State<CorrespondenceOutgoingFormPage> {
  final _form = GlobalKey<FormState>();
  final _reference = TextEditingController();
  bool _pickerOpen = false;
  String _fileQuery = '';
  FileReference? _selectedFile;
  final _volume = TextEditingController();
  final _sequence = TextEditingController();
  final _subject = TextEditingController();
  final _sender = TextEditingController();
  final _recipient = TextEditingController();
  final _letterDate = TextEditingController();
  final _category = TextEditingController();
  final _notes = TextEditingController();
  LetterPriority _priority = LetterPriority.normal;
  LetterVisibility _visibility = LetterVisibility.restricted;
  bool _validated = false;
  bool _testing = false;
  bool _saved = false;
  bool _restored = false;
  bool? _recoveryAvailable;
  bool get _locked => _testing || _saved || _mutation.needsReconciliation;
  String? _testMessage;
  late final CorrespondenceMutationController _mutation;

  bool get _canTest => _allowed && widget.scope.isCurrent &&
      widget.allowsRegistration();

  @override
  void initState() {
    super.initState();
    final scope = CorrespondenceReadScope(
      identity: widget.scope.identity,
      currentIdentity: widget.scope.currentIdentity,
      allowsAccess: () => _canTest,
    );
    _mutation = CorrespondenceMutationController(scope,
      SupabaseCorrespondenceRepository.withDependencies(
        isServiceReady: () => true,
        isRecoveryRestricted: () => !scope.isCurrent,
        identityProvider: scope.currentIdentity,
        runRpc: (name, params) => widget.registrationStore.register(
          name, params, allowsAccess: () => scope.isCurrent,
        ),
      ),
    );
    if (widget.scope.isCurrent && _allowed) {
      final data = CorrespondenceFormRecovery.read(widget.scope.identity, outgoing: true);
      if (data != null) {
        final fields = data['fields'] as List;
        for (var i = 0; i < _fields.length; i++) {
          _fields[i].text = fields[i] as String;
        }
        _priority = LetterPriority.values.byName(data['priority'] as String);
        _visibility = LetterVisibility.values.byName(data['visibility'] as String);
        _restored = true;
        _recoveryAvailable = true;
      }
    }
  }

  void _persistInput() {
    if (!_allowed || !widget.scope.isCurrent || _locked) {
      return;
    }
    final fields = _fields.map((field) => field.text).toList();
    if (fields.every((value) => value.isEmpty) &&
        _priority == LetterPriority.normal &&
        _visibility == LetterVisibility.restricted) {
      CorrespondenceFormRecovery.clear(outgoing: true);
      _recoveryAvailable = null;
      return;
    }
    _recoveryAvailable = CorrespondenceFormRecovery.save(
      widget.scope.identity, fields, _priority.name, _visibility.name, outgoing: true,
    );
  }

  String? _optional(TextEditingController field) {
    final value = field.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _testRequest() async {
    if (!_canTest || _testing || _saved ||
        (!_mutation.needsReconciliation && !(_form.currentState?.validate() ?? false))) {
      return;
    }
    setState(() { _testing = true; _testMessage = null; });
    String message;
    try {
      bool accepted;
      if (_mutation.needsReconciliation) {
        accepted = await _mutation.retryCreation();
      } else {
      final request = CorrespondenceRequest.createOutgoing(
        requestId: SimulatedCorrespondenceRegistration.newId(), subject: _subject.text.trim(),
        sender: _sender.text.trim(), recipient: _recipient.text.trim(),
        referenceNumber: _optional(_reference), letterDate: _optional(_letterDate),
        category: _optional(_category), notes: _optional(_notes),
        priority: _priority, visibility: _visibility,
      );
      accepted = await _mutation.submit(request);
      }
      if (accepted && _mutation.phase == CorrespondenceMutationPhase.succeeded) {
        _saved = true;
        if (_canTest) {
          CorrespondenceFormRecovery.clear(outgoing: true);
        }
        message = 'Draf simulasi berjaya disimpan. Status: Draf. Tiada data dihantar ke Supabase.';
      } else if (_mutation.error == CorrespondenceError.duplicate) {
        message = 'Permintaan draf berganda ditolak.';
      } else if (_mutation.needsReconciliation) {
        message = 'Keputusan belum disahkan. Cuba semula permintaan yang sama.';
      } else {
        message = 'Penyimpanan draf simulasi tidak dapat disahkan.';
      }
    } catch (_) {
      message = 'Permintaan tidak sah atau pendaftaran tidak tersedia.';
    }
    if (!mounted) {
      return;
    }
    setState(() { _testing = false; _testMessage = _canTest ? message : null; });
  }

  bool get _allowed => mounted && widget.allowsAccess();

  List<TextEditingController> get _fields => [
    _reference, _subject, _sender, _recipient,
    _letterDate, _category, _notes,
  ];

  @override
  void dispose() {
    _mutation.dispose();
    _volume.dispose();
    _sequence.dispose();
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (_allowed && widget.scope.isCurrent && !_locked) {
      setState(() {
        _validated = false;
        _testMessage = null;
        _persistInput();
      });
    }
  }

  String? _validateText(String? value, int max, bool requiredField) {
    final text = (value ?? '').trim();
    if (requiredField && text.isEmpty) {
      return 'Medan ini wajib diisi.';
    }
    if (text.runes.length > max) {
      return 'Maksimum $max aksara.';
    }
    return null;
  }

  String? _validateDate(String? value, bool requiredField) {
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

  Widget _text(TextEditingController controller, String label, int max,
      {bool requiredField = false, int lines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: !_locked,
      maxLines: lines,
      maxLength: max,
      decoration: InputDecoration(labelText: requiredField ? '$label *' : label,
          border: const OutlineInputBorder()),
      validator: (value) => _validateText(value, max, requiredField),
      onChanged: (_) => _changed(),
    ),
  );

  Widget _date(TextEditingController controller, String label,
      {bool requiredField = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: !_locked,
      maxLength: 10,
      decoration: InputDecoration(labelText: requiredField ? '$label *' : label,
          hintText: 'YYYY-MM-DD', border: const OutlineInputBorder()),
      validator: (value) => _validateDate(value, requiredField),
      onChanged: (_) => _changed(),
    ),
  );

  bool get _canChooseReference => _allowed && widget.scope.isCurrent && !_locked;

  String get _generatedReference {
    final file = _selectedFile;
    if (file == null) return '';
    final volume = _volume.text.trim();
    final sequence = _sequence.text.trim();
    return '${file.fileNumber}${volume.isEmpty ? '' : ' JLD $volume'}'
        '${sequence.isEmpty ? '' : ' ($sequence)'}';
  }

  Widget _referencePicker() {
    final query = _fileQuery.trim().toLowerCase();
    final matches = widget.fileReferences.where((file) => file.isActive &&
        (file.fileNumber.toLowerCase().contains(query) ||
            file.title.toLowerCase().contains(query))).toList()
      ..sort((a, b) => a.fileNumber.compareTo(b.fileNumber));
    final selected = _selectedFile;
    final validSelection = selected != null && widget.fileReferences.any(
        (file) => file.id == selected.id && file.isActive &&
            file.fileNumber == selected.fileNumber);
    final validParts = [_volume.text.trim(), _sequence.text.trim()].every(
        (part) => part.isEmpty || RegExp(r'^[0-9]+$').hasMatch(part));
    final generated = _generatedReference;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      OutlinedButton.icon(
        onPressed: !_canChooseReference ? null : () => setState(() {
          _pickerOpen = !_pickerOpen;
        }),
        icon: const Icon(Icons.search),
        label: Text(_pickerOpen ? 'Tutup carian fail' : 'Cari nombor fail induk'),
      ),
      if (_pickerOpen && _canChooseReference) ...[
        const SizedBox(height: 8),
        if (selected == null) ...[
          TextField(
            decoration: const InputDecoration(labelText: 'Cari nombor atau tajuk fail',
                border: OutlineInputBorder()),
            onChanged: (value) => setState(() => _fileQuery = value),
          ),
          const SizedBox(height: 8),
          if (matches.isEmpty) const Text('Tiada fail aktif sepadan. Isi rujukan secara manual.'),
          for (final file in matches.take(20))
            TextButton(onPressed: () {
              if (!_canChooseReference) return;
              setState(() => _selectedFile = file);
            }, child: Text('${file.fileNumber} — ${file.title}')),
          if (matches.length > 20) const Text('Perincikan carian untuk melihat padanan lain.'),
        ] else ...[
          Text('${selected.fileNumber} — ${selected.title}'),
          TextButton(onPressed: () => setState(() {
            _selectedFile = null;
            _fileQuery = '';
          }), child: const Text('Tukar fail')),
          TextField(controller: _volume, maxLength: 10,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Jilid (pilihan)'),
            onChanged: (_) => setState(() {})),
          TextField(controller: _sequence, maxLength: 10,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'No. turutan (pilihan)'),
            onChanged: (_) => setState(() {})),
          if (!validParts) const Text('Jilid dan turutan mesti dalam angka.'),
          if (generated.runes.length > 200) const Text('Rujukan melebihi 200 aksara.'),
          if (!validSelection) const Text('Fail tidak lagi aktif. Pilih fail lain.'),
          Text('Pratonton: $generated'),
          OutlinedButton(onPressed: !validSelection || !validParts || generated.runes.length > 200
              ? null : () {
            if (!_canChooseReference) return;
            _reference.text = generated;
            _pickerOpen = false;
            _changed();
          }, child: const Text('Gunakan nombor rujukan')),
        ],
      ],
      const Text('Rujukan boleh diisi atau disambung secara manual.'),
      const SizedBox(height: 8),
    ]);
  }

  void _validate() {
    if (!_allowed || _testing) {
      return;
    }
    final valid = _form.currentState?.validate() ?? false;
    setState(() => _validated = valid);
  }

  void _reset() {
    if (!_allowed || _testing || _mutation.needsReconciliation) {
      return;
    }
    _mutation.resetCompleted();
    _form.currentState?.reset();
    for (final field in _fields) {
      field.clear();
    }
    setState(() {
      _pickerOpen = false;
      _fileQuery = '';
      _selectedFile = null;
      _volume.clear();
      _sequence.clear();
      _saved = false;
      _restored = false;
      _recoveryAvailable = null;
      _priority = LetterPriority.normal;
      _visibility = LetterVisibility.restricted;
      _validated = false;
      _testMessage = null;
    });
    CorrespondenceFormRecovery.clear(outgoing: true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_allowed) {
      return const Center(child: Text('Akses pendaftaran tidak tersedia.'));
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          onPressed: _testing ? null : widget.onBack, icon: const Icon(Icons.arrow_back),
          label: const Text('Kembali ke Surat Menyurat'),
        )),
        Text('Daftar Surat Keluar', style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 12),
        AppCard(child: const Text('MOD SIMULASI — Gunakan maklumat rekaan sahaja. '
            'Rekod sementara dalam sesi tab pelayar. Tiada data dihantar.')),
        const SizedBox(height: 16),
        if (!_saved && _recoveryAvailable != null)
          AppCard(child: Text(_recoveryAvailable == false
              ? 'Penyimpanan input sementara tidak tersedia pada pelayar ini.'
              : _restored
                  ? 'Input simulasi dipulihkan. Sila semak sebelum menyimpan draf.'
                  : 'Input simulasi disimpan sementara dalam tab ini (30 minit).')),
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
            const Text('Lampiran dan pautan rekod fail sebenar belum tersedia.'),
            const SizedBox(height: 12),
            DropdownButton<LetterPriority>(
              isExpanded: true, value: _priority,
              items: const [
                DropdownMenuItem(value: LetterPriority.normal, child: Text('Keutamaan: Biasa')),
                DropdownMenuItem(value: LetterPriority.urgent, child: Text('Keutamaan: Segera')),
                DropdownMenuItem(value: LetterPriority.critical, child: Text('Keutamaan: Kritikal')),
              ],
              onChanged: _locked ? null : (value) {
                if (value != null && _allowed) {
                  setState(() { _priority = value; _validated = false; _testMessage = null; _persistInput(); });
                }
              },
            ),
            DropdownButton<LetterVisibility>(
              isExpanded: true, value: _visibility,
              items: const [
                DropdownMenuItem(value: LetterVisibility.restricted, child: Text('Keterlihatan: Terhad')),
                DropdownMenuItem(value: LetterVisibility.normal, child: Text('Keterlihatan: Biasa')),
              ],
              onChanged: _locked ? null : (value) {
                if (value != null && _allowed) {
                  setState(() { _visibility = value; _validated = false; _testMessage = null; _persistInput(); });
                }
              },
            ),
            const SizedBox(height: 12),
            _text(_notes, 'Catatan', 4000, lines: 3),
            const Text('* Medan wajib'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _locked ? null : _validate, child: const Text('Semak borang')),
            OutlinedButton(onPressed: _testing || _mutation.needsReconciliation ? null : _reset, child: Text(_saved ? 'Cipta draf lain' : 'Set semula')),
            OutlinedButton(onPressed: _canTest && !_testing && !_saved ? _testRequest : null,
              child: Text(_testing ? 'Menyimpan...' : _mutation.needsReconciliation
                  ? 'Cuba semula permintaan sama' : 'Simpan draf (simulasi)')),
            if (!_canTest) const Text('Penyimpanan draf memerlukan peranan Pentadbiran atau Pegawai Teknikal serta permission pendaftaran.'),
            if (_canTest && _testMessage != null) Text(_testMessage!),
            if (_validated && !_saved) const Text('Semakan input lulus.'),
          ],
        ))),
      ],
    );
  }
}
