import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_mutation_controller.dart';
import '../repositories/supabase_correspondence_repository.dart';

/// Local request rehearsal only. No persistence or network mutation.
class CorrespondenceIncomingFormPage extends StatefulWidget {
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final CorrespondenceReadScope scope;
  final bool Function() allowsRegistration;

  const CorrespondenceIncomingFormPage({
    super.key,
    required this.allowsAccess,
    required this.onBack,
    required this.scope,
    required this.allowsRegistration,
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
        runRpc: (name, params) async {
          if (!scope.isCurrent || name != 'register_incoming_correspondence') {
            throw StateError('Local rehearsal unavailable.');
          }
          return <String, Object?>{
            'id': params['p_request_id'], 'version': 1,
            'status': 'created', 'replayed': false,
          };
        },
      ),
    );
  }

  String _requestId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  String? _optional(TextEditingController field) {
    final value = field.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _testRequest() async {
    if (!_canTest || _testing || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    setState(() { _testing = true; _testMessage = null; });
    String message;
    try {
      final request = CorrespondenceRequest.registerIncoming(
        requestId: _requestId(), registrationNumber: _registration.text.trim(),
        receivedDate: _receivedDate.text.trim(), subject: _subject.text.trim(),
        sender: _sender.text.trim(), recipient: _recipient.text.trim(),
        referenceNumber: _optional(_reference), letterDate: _optional(_letterDate),
        category: _optional(_category), notes: _optional(_notes),
        priority: _priority, visibility: _visibility,
      );
      final accepted = await _mutation.submit(request);
      message = accepted && _mutation.phase == CorrespondenceMutationPhase.succeeded
          ? 'Ujian kontrak lulus. Tiada rekod disimpan atau dihantar.'
          : 'Ujian tidak dapat disahkan. Tiada rekod disimpan.';
    } catch (_) {
      message = 'Permintaan tidak sah atau ujian tidak tersedia.';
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
    if (mounted && (_validated || _testMessage != null)) {
      setState(() { _validated = false; _testMessage = null; });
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
      enabled: !_testing,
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
      enabled: !_testing,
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
    if (!_allowed || _testing) {
      return;
    }
    _form.currentState?.reset();
    for (final field in _fields) {
      field.clear();
    }
    setState(() {
      _priority = LetterPriority.normal;
      _visibility = LetterVisibility.restricted;
      _validated = false;
      _testMessage = null;
    });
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
          onPressed: widget.onBack, icon: const Icon(Icons.arrow_back),
          label: const Text('Kembali ke Surat Menyurat'),
        )),
        Text('Daftar Surat Masuk', style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 12),
        AppCard(child: const Text('MOD SIMULASI — Pratonton borang sahaja. '
            'Gunakan maklumat rekaan. Tiada rekod disimpan atau dihantar.')),
        const SizedBox(height: 16),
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
              onChanged: _testing ? null : (value) {
                if (value != null && _allowed) {
                  setState(() { _priority = value; _validated = false; _testMessage = null; });
                }
              },
            ),
            DropdownButton<LetterVisibility>(
              isExpanded: true, value: _visibility,
              items: const [
                DropdownMenuItem(value: LetterVisibility.restricted, child: Text('Keterlihatan: Terhad')),
                DropdownMenuItem(value: LetterVisibility.normal, child: Text('Keterlihatan: Biasa')),
              ],
              onChanged: _testing ? null : (value) {
                if (value != null && _allowed) {
                  setState(() { _visibility = value; _validated = false; _testMessage = null; });
                }
              },
            ),
            const SizedBox(height: 12),
            _text(_notes, 'Catatan', 4000, lines: 3),
            const Text('* Medan wajib'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _testing ? null : _validate, child: const Text('Semak borang')),
            OutlinedButton(onPressed: _testing ? null : _reset, child: const Text('Set semula')),
            OutlinedButton(onPressed: _canTest && !_testing ? _testRequest : null,
              child: Text(_testing ? 'Menguji...' : 'Uji permintaan simulasi')),
            if (!_canTest) const Text('Ujian memerlukan peranan Pembantu Tadbir dan permission pendaftaran.'),
            if (_canTest && _testMessage != null) Text(_testMessage!),
            const OutlinedButton(onPressed: null, child: Text('Daftar surat — belum aktif')),
            if (_validated) const Text('Semakan input lulus. Tiada rekod disimpan.'),
          ],
        ))),
      ],
    );
  }
}
