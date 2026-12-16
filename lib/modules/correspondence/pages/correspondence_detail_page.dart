import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_models.dart';
import '../../../core/services/supabase_access_profile_service.dart';
import '../repositories/correspondence_form_recovery.dart';

/// Read-only synthetic detail view. No live RPC or fabricated audit events.
class CorrespondenceDetailPage extends StatelessWidget {
  final CorrespondenceRecord? record;
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final AccessSessionIdentity? identity;
  final bool Function()? allowsAssignment;
  final List<JsonMap> minutes;
  final String? Function(int, String, List<String>, String)? onAssign;

  const CorrespondenceDetailPage({super.key, required this.record,
    required this.allowsAccess, required this.onBack,
    this.identity, this.allowsAssignment, this.minutes = const [], this.onAssign});

  String _status(LetterStatus value) => switch (value) {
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

  Widget _field(String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label),
      SelectableText(value == null || value.trim().isEmpty ? 'Tidak tersedia' : value),
    ]),
  );

  Widget _section(String title, List<Widget> children) => AppCard(
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title), const Divider(), ...children,
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final r = record;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final back = Align(alignment: Alignment.centerLeft, child: TextButton.icon(
      onPressed: onBack, icon: const Icon(Icons.arrow_back),
      label: const Text('Kembali'),
    ));
    if (r == null || !allowsAccess()) {
      return Column(children: [back, const Text('Rekod atau akses tidak tersedia.')]);
    }
    return ListView(padding: const EdgeInsets.all(20), children: [
      back,
      Text('Butiran Surat', style: AppTypography.headingLarge(isDark)),
      const Text('MOD SIMULASI — tiada RPC sebenar.'),
      const SizedBox(height: 16),
      _section('Maklumat surat', [
        Text(r.subject, style: AppTypography.headingSmall(isDark)),
        const SizedBox(height: 12),
        _field('Jenis surat', r.direction == LetterDirection.incoming ? 'Surat Masuk' : 'Surat Keluar'),
        _field('Status', _status(r.status)),
        _field('Nombor pendaftaran', r.registrationNumber),
        _field('Nombor rujukan', r.referenceNumber),
        _field('Tarikh surat', r.letterDate),
        if (r.direction == LetterDirection.incoming) _field('Tarikh terima', r.receivedDate),
        if (r.direction == LetterDirection.outgoing) _field('Tarikh keluar', r.outgoingDate),
        _field('Pengirim', r.sender),
        _field('Penerima', r.recipient),
        _field('Kategori', r.category),
        _field('Keutamaan', switch (r.priority) {
          LetterPriority.normal => 'Biasa', LetterPriority.urgent => 'Segera',
          LetterPriority.critical => 'Kritikal',
        }),
        _field('Keterlihatan', r.visibility == LetterVisibility.restricted ? 'Terhad' : 'Biasa'),
        _field('Catatan', r.notes),
      ]),
      const SizedBox(height: 12),
      _section('Lampiran dokumen', [const Text('Belum tersedia — Fasa 3.')]),
      const SizedBox(height: 12),
      _section('Minit & PIC', [
        if (allowsAssignment?.call() == true)
          for (final minute in minutes) ...[
            _field('Arahan minit', minute['instruction'] as String),
            _field('PIC', (minute['pics'] as List).join(', ')),
            _field('Tarikh sasaran', minute['due'] as String?),
            _field('Masa penetapan (UTC)', minute['created_at'] as String),
            const Divider(),
          ],
        if (identity != null && allowsAssignment?.call() == true &&
            r.direction == LetterDirection.incoming &&
            const [LetterStatus.awaitingMinutes, LetterStatus.awaitingAction,
              LetterStatus.inProgress].contains(r.status))
          _AssignmentPreview(
            key: ValueKey(r.id), recordId: r.id, identity: identity!,
            version: r.version, onAssign: onAssign,
            assigned: minutes.expand((m) => (m['pics'] as List).whereType<String>()).toSet(),
            allowsAccess: () => allowsAccess() &&
                allowsAssignment?.call() == true,
          )
        else
          const Text('Penetapan PIC tidak tersedia untuk peranan atau status surat ini.'),
      ]),
      const SizedBox(height: 12),
      _section('Sejarah rekod', [
        _field('Rekod diwujudkan (UTC)', r.createdAt),
        _field('Kemas kini terakhir (UTC)', r.updatedAt),
        _field('Versi rekod', r.version.toString()),
        const Text('Maklumat masa daripada rekod simulasi. Sejarah audit penuh belum tersedia.'),
      ]),
    ]);
  }
}


/// Synthetic form only; no live assignment RPC.
class _AssignmentPreview extends StatefulWidget {
  final String recordId;
  final int version;
  final Set<String> assigned;
  final String? Function(int, String, List<String>, String)? onAssign;
  final AccessSessionIdentity identity;
  final bool Function() allowsAccess;

  const _AssignmentPreview({super.key, required this.recordId,
    required this.identity, required this.allowsAccess, required this.version,
    required this.assigned, this.onAssign});

  @override
  State<_AssignmentPreview> createState() => _AssignmentPreviewState();
}

class _AssignmentPreviewState extends State<_AssignmentPreview> {
  static const _names = ['Pegawai Simulasi A', 'Pegawai Simulasi B',
    'Pegawai Simulasi C'];
  final _instruction = TextEditingController();
  final _due = TextEditingController();
  final Set<String> _selected = {};
  String _message = '';
  bool _saved = true;

  @override
  void initState() {
    super.initState();
    if (!widget.allowsAccess()) return;
    final draft = FileManagementRecovery.read(
      FileManagementRecovery.assignmentDraft, widget.identity);
    if (draft == null || draft['record_id'] != widget.recordId) return;
    final instruction = draft['instruction'];
    final due = draft['due'];
    final selected = draft['selected'];
    if (instruction is String && instruction.runes.length <= 4000 &&
        due is String && due.length <= 10 && selected is List) {
      _instruction.text = instruction;
      _due.text = due;
      _selected.addAll(selected.whereType<String>().where(_names.contains)
          .where((name) => !widget.assigned.contains(name)));
    }
  }

  void _save() {
    if (!mounted || !widget.allowsAccess()) return;
    final saved = FileManagementRecovery.save(
      FileManagementRecovery.assignmentDraft, widget.identity, {
        'record_id': widget.recordId,
        'instruction': _instruction.text,
        'due': _due.text,
        'selected': _selected.toList(),
      });
    setState(() { _saved = saved; _message = ''; });
  }

  bool _validDate(String value) {
    if (value.isEmpty) return true;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
    final parsed = DateTime.tryParse(value);
    return parsed != null && parsed.year >= 1 &&
        parsed.toIso8601String().substring(0, 10) == value;
  }

  void _review({bool submit = false}) {
    if (!widget.allowsAccess()) return;
    final instruction = _instruction.text.trim();
    final due = _due.text.trim();
    setState(() {
      if (instruction.isEmpty || instruction.runes.length > 4000) {
        _message = 'Masukkan arahan minit (maksimum 4000 aksara).';
      } else if (_selected.isEmpty) {
        _message = 'Pilih sekurang-kurangnya seorang PIC.';
      } else if (!_validDate(due)) {
        _message = 'Tarikh sasaran tidak sah. Gunakan YYYY-MM-DD.';
      } else {
        if (!submit) {
          _message = 'Borang sah. Sedia untuk disimpan.';
          return;
        }
        final save = widget.onAssign;
        if (save == null) {
          _message = 'Fungsi simpan tidak tersedia.';
          return;
        }
        final error = save(widget.version, instruction, _selected.toList(), due);
        if (error != null) {
          _message = error;
          return;
        }
        _instruction.clear();
        _due.clear();
        _selected.clear();
        FileManagementRecovery.clear(FileManagementRecovery.assignmentDraft);
        _saved = true;
        _message = 'Minit dan PIC simulasi berjaya disimpan.';
      }
    });
  }

  void _reset() {
    if (!widget.allowsAccess()) return;
    _instruction.clear();
    _due.clear();
    _selected.clear();
    FileManagementRecovery.clear(FileManagementRecovery.assignmentDraft);
    setState(() { _message = ''; _saved = true; });
  }

  @override
  void dispose() {
    _instruction.dispose();
    _due.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Text('Akses penetapan tidak tersedia.');
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Borang minit simulasi — gunakan data rekaan sahaja.'),
      const SizedBox(height: 12),
      TextField(controller: _instruction, maxLength: 4000, maxLines: 4,
        decoration: const InputDecoration(labelText: 'Minit / arahan *'),
        onChanged: (_) => _save()),
      const Text('Pilih PIC * (boleh lebih daripada seorang)'),
      for (final name in _names)
        CheckboxListTile(
          title: Text(widget.assigned.contains(name) ? '$name (sudah ditetapkan)' : name),
          value: _selected.contains(name),
          onChanged: widget.assigned.contains(name) ? null : (value) {
            if (!widget.allowsAccess()) return;
            if (value == true) {
              _selected.add(name);
            } else {
              _selected.remove(name);
            }
            _save();
          }),
      TextField(controller: _due, maxLength: 10,
        decoration: const InputDecoration(labelText: 'Tarikh sasaran (pilihan)',
          hintText: 'YYYY-MM-DD'), onChanged: (_) => _save()),
      Text(_saved ? 'Input sementara dipulihkan dalam sesi yang sama (30 minit).'
          : 'Input sementara tidak dapat disimpan dalam pelayar.'),
      if (_message.isNotEmpty) Text(_message),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => _review(), child: const Text('Semak borang')),
      TextButton(onPressed: _reset, child: const Text('Set semula')),
      ElevatedButton(onPressed: widget.onAssign == null ? null : () => _review(submit: true),
          child: const Text('Simpan minit & PIC (simulasi)')),
    ]);
  }
}
