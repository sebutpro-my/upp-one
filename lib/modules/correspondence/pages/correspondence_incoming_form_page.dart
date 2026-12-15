import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_models.dart';

/// Local form preview only. No repository, persistence or mutation.
class CorrespondenceIncomingFormPage extends StatefulWidget {
  final bool Function() allowsAccess;
  final VoidCallback onBack;

  const CorrespondenceIncomingFormPage({
    super.key,
    required this.allowsAccess,
    required this.onBack,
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

  bool get _allowed => mounted && widget.allowsAccess();

  List<TextEditingController> get _fields => [
    _registration, _reference, _subject, _sender, _recipient,
    _receivedDate, _letterDate, _category, _notes,
  ];

  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  void _changed() {
    if (_validated && mounted) {
      setState(() => _validated = false);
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
      decoration: InputDecoration(labelText: requiredField ? '$label *' : label,
          hintText: 'YYYY-MM-DD', border: const OutlineInputBorder()),
      validator: (value) => _validateDate(value, requiredField),
      onChanged: (_) => _changed(),
    ),
  );

  void _validate() {
    if (!_allowed) {
      return;
    }
    final valid = _form.currentState?.validate() ?? false;
    setState(() => _validated = valid);
  }

  void _reset() {
    if (!_allowed) {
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
              onChanged: (value) {
                if (value != null && _allowed) {
                  setState(() { _priority = value; _validated = false; });
                }
              },
            ),
            DropdownButton<LetterVisibility>(
              isExpanded: true, value: _visibility,
              items: const [
                DropdownMenuItem(value: LetterVisibility.restricted, child: Text('Keterlihatan: Terhad')),
                DropdownMenuItem(value: LetterVisibility.normal, child: Text('Keterlihatan: Biasa')),
              ],
              onChanged: (value) {
                if (value != null && _allowed) {
                  setState(() { _visibility = value; _validated = false; });
                }
              },
            ),
            const SizedBox(height: 12),
            _text(_notes, 'Catatan', 4000, lines: 3),
            const Text('* Medan wajib'),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _validate, child: const Text('Semak borang')),
            OutlinedButton(onPressed: _reset, child: const Text('Set semula')),
            const OutlinedButton(onPressed: null, child: Text('Daftar surat — belum aktif')),
            if (_validated) const Text('Semakan input lulus. Tiada rekod disimpan.'),
          ],
        ))),
      ],
    );
  }
}
