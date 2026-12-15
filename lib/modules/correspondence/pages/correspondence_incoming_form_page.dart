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
class CorrespondenceIncomingFormPage extends StatefulWidget {
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final CorrespondenceReadScope scope;
  final bool Function() allowsRegistration;
  final SimulatedCorrespondenceRegistration registrationStore;

  const CorrespondenceIncomingFormPage({
    super.key,
    required this.allowsAccess,
    required this.onBack,
    required this.scope,
    required this.allowsRegistration,
    required this.registrationStore,
  });

  @override
  State<CorrespondenceIncomingFormPage> createState() =>
      _CorrespondenceIncomingFormPageState();
}

class _CorrespondenceIncomingFormPageState
    extends State<CorrespondenceIncomingFormPage> {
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
      final data = CorrespondenceFormRecovery.read(widget.scope.identity);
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
      CorrespondenceFormRecovery.clear();
      _recoveryAvailable = null;
      return;
    }
    _recoveryAvailable = CorrespondenceFormRecovery.save(
      widget.scope.identity, fields, _priority.name, _visibility.name,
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
      final request = CorrespondenceRequest.registerIncoming(
        requestId: SimulatedCorrespondenceRegistration.newId(), registrationNumber: _registration.text.trim(),
        receivedDate: _receivedDate.text.trim(), subject: _subject.text.trim(),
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
          CorrespondenceFormRecovery.clear();
        }
        message = 'Pendaftaran simulasi berjaya. Status: Berdaftar. Tiada data dihantar ke Supabase.';
      } else if (_mutation.error == CorrespondenceError.duplicate) {
        message = 'Nombor pendaftaran telah digunakan. Masukkan nombor lain.';
      } else if (_mutation.needsReconciliation) {
        message = 'Keputusan belum disahkan. Cuba semula permintaan yang sama.';
      } else {
        message = 'Pendaftaran simulasi tidak dapat disahkan.';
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
    _registration, _reference, _subject, _sender, _recipient,
    _receivedDate, _letterDate, _category, _notes,
  ];

  @override
  void dispose() {
    _mutation.dispose();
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
      _saved = false;
      _restored = false;
      _recoveryAvailable = null;
      _priority = LetterPriority.normal;
      _visibility = LetterVisibility.restricted;
      _validated = false;
      _testMessage = null;
    });
    CorrespondenceFormRecovery.clear();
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
        Text('Daftar Surat Masuk', style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 12),
        AppCard(child: const Text('MOD SIMULASI — Gunakan maklumat rekaan sahaja. '
            'Rekod sementara dalam memori modul. Tiada data dihantar.')),
        const SizedBox(height: 16),
        if (!_saved && _recoveryAvailable != null)
          AppCard(child: Text(_recoveryAvailable == false
              ? 'Penyimpanan input sementara tidak tersedia pada pelayar ini.'
              : _restored
                  ? 'Input simulasi dipulihkan. Sila semak sebelum mendaftar.'
                  : 'Input simulasi disimpan sementara dalam tab ini (30 minit).')),
        AppCard(child: Form(key: _form, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Maklumat surat', style: AppTypography.headingSmall(isDark)),
            const SizedBox(height: 12),
            _text(_registration, 'Nombor pendaftaran', 200, requiredField: true),
            _text(_reference, 'Nombor rujukan surat', 200),
            _date(_receivedDate, 'Tarikh terima', requiredField: true),
            _date(_letterDate, 'Tarikh surat'),
            _text(_subject, 'Tajuk surat', 500, requiredField: true, lines: 2),
            _text(_sender, 'Pengirim', 500, requiredField: true),
            _text(_recipient, 'Penerima', 500, requiredField: true),
            _text(_category, 'Kategori', 100),
            const Text('Nombor fail dan lampiran belum tersedia.'),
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
            OutlinedButton(onPressed: _testing || _mutation.needsReconciliation ? null : _reset, child: Text(_saved ? 'Daftar surat lain' : 'Set semula')),
            OutlinedButton(onPressed: _canTest && !_testing && !_saved ? _testRequest : null,
              child: Text(_testing ? 'Mendaftar...' : _mutation.needsReconciliation
                  ? 'Cuba semula permintaan sama' : 'Daftar surat (simulasi)')),
            if (!_canTest) const Text('Pendaftaran memerlukan peranan Pembantu Tadbir dan permission pendaftaran.'),
            if (_canTest && _testMessage != null) Text(_testMessage!),
            if (_validated && !_saved) const Text('Semakan input lulus.'),
          ],
        ))),
      ],
    );
  }
}
