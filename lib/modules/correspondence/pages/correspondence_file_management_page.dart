import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_models.dart';

/// Local synthetic catalogue only. No production data or RPC.
class CorrespondenceFileManagementPage extends StatefulWidget {
  final List<FileReference> records;
  final bool Function() allowsAccess;
  final bool Function() allowsCreate;
  final bool Function() allowsUpdate;
  final VoidCallback onBack;
  final bool startCreating;

  const CorrespondenceFileManagementPage({super.key, required this.records,
    required this.allowsAccess, required this.allowsCreate,
    required this.allowsUpdate, required this.onBack, this.startCreating = false});

  @override
  State<CorrespondenceFileManagementPage> createState() =>
      _CorrespondenceFileManagementPageState();
}

class _CorrespondenceFileManagementPageState extends State<CorrespondenceFileManagementPage> {
  String _query = '';
  String _filter = 'all';
  final _number = TextEditingController();
  final _title = TextEditingController();
  bool _editing = false;
  FileReference? _selected;
  bool _active = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.startCreating && widget.allowsAccess() && widget.allowsCreate()) {
      _editing = true;
    }
  }

  @override
  void dispose() {
    _number.dispose();
    _title.dispose();
    super.dispose();
  }

  void _openEditor(FileReference? record) {
    if (!widget.allowsAccess() || !(record == null ? widget.allowsCreate() : widget.allowsUpdate())) return;
    setState(() {
      _selected = record;
      _number.text = record?.fileNumber ?? '';
      _title.text = record?.title ?? '';
      _active = record?.isActive ?? true;
      _error = null;
      _editing = true;
    });
  }

  void _cancel() {
    setState(() {
      _editing = false;
      _selected = null;
      _number.clear();
      _title.clear();
      _error = null;
    });
  }

  void _save() {
    if (!widget.allowsAccess() || !(_selected == null ? widget.allowsCreate() : widget.allowsUpdate())) return;
    final number = _selected?.fileNumber ?? _number.text.trim();
    final title = _title.text.trim();
    String? error;
    if (number.isEmpty || number.runes.length > 200 || number.runes.any((c) => c < 32 || c == 127)) {
      error = 'Masukkan nombor fail yang sah (maksimum 200 aksara).';
    } else if (title.isEmpty || title.runes.length > 500) {
      error = 'Masukkan tajuk fail (maksimum 500 aksara).';
    } else if (widget.records.any((r) => r.id != _selected?.id && r.fileNumber.toLowerCase() == number.toLowerCase())) {
      error = 'Nombor fail ini sudah wujud.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final old = _selected;
    final index = old == null ? -1 : widget.records.indexWhere((r) => r.id == old.id && r.version == old.version);
    if (old != null && index < 0) {
      setState(() => _error = 'Rekod telah berubah. Buka semula rekod.');
      return;
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final record = FileReference.fromJson(<String, Object?>{
      'id': old?.id ?? '20000000-0000-4000-8000-${(widget.records.length + 1).toString().padLeft(12, '0')}',
      'file_number': number,
      'title': title,
      'is_active': old == null ? true : _active,
      'created_at': old?.createdAt ?? now,
      'updated_at': now,
      'version': (old?.version ?? 0) + 1,
    });
    if (old == null) {
      widget.records.add(record);
    } else {
      widget.records[index] = record;
    }
    _cancel();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) return const Center(child: Text('Akses tidak tersedia.'));
    final dark = Theme.of(context).brightness == Brightness.dark;
    final visible = widget.records.where((r) {
      final q = _query.trim().toLowerCase();
      return (_filter == 'all' || r.isActive == (_filter == 'active')) &&
        (r.fileNumber.toLowerCase().contains(q) || r.title.toLowerCase().contains(q));
    }).toList()..sort((a,b) => a.fileNumber.compareTo(b.fileNumber));
    final canSave = _selected == null ? widget.allowsCreate() : widget.allowsUpdate();
    return ListView(padding: const EdgeInsets.all(20), children: [
      Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _editing ? _cancel : widget.onBack, icon: const Icon(Icons.arrow_back), label: Text(_editing ? 'Kembali ke senarai fail' : 'Kembali ke Surat Menyurat'))),
      Text('Pengurusan Fail', style: AppTypography.headingLarge(dark)),
      const SizedBox(height: 8),
      const Text('MOD SIMULASI — Rekod rekaan dalam memori modul sahaja. Jangan masukkan data rasmi.'),
      const SizedBox(height: 16),
      if (_editing) AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_selected == null ? 'Tambah Nombor Fail' : 'Kemaskini Fail', style: AppTypography.headingSmall(dark)),
        const SizedBox(height: 12),
        TextField(controller: _number, readOnly: _selected != null, enabled: canSave, decoration: const InputDecoration(labelText: 'Nombor fail induk')),
        const SizedBox(height: 12),
        TextField(controller: _title, enabled: canSave, decoration: const InputDecoration(labelText: 'Tajuk fail'), maxLines: 2),
        if (_selected != null) SwitchListTile(title: const Text('Fail aktif'), value: _active, onChanged: canSave ? (v) => setState(() => _active = v) : null),
        if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 12),
        ElevatedButton(onPressed: canSave ? _save : null, child: const Text('Simpan (simulasi)')),
        TextButton(onPressed: _cancel, child: const Text('Batal')),
      ])) else ...[
        Text('Jumlah nombor fail: ${widget.records.length}'),
        const SizedBox(height: 12),
        if (widget.allowsCreate()) OutlinedButton.icon(onPressed: () => _openEditor(null), icon: const Icon(Icons.add), label: const Text('Tambah Nombor Fail')),
        const SizedBox(height: 12),
        TextField(onChanged: (v) => setState(() => _query = v), decoration: const InputDecoration(labelText: 'Cari nombor atau tajuk fail', prefixIcon: Icon(Icons.search))),
        const SizedBox(height: 12),
        DropdownButton<String>(value: _filter, isExpanded: true, items: const [DropdownMenuItem(value: 'all', child: Text('Semua status')), DropdownMenuItem(value: 'active', child: Text('Aktif')), DropdownMenuItem(value: 'inactive', child: Text('Tidak aktif'))], onChanged: (v) { if (v != null) setState(() => _filter = v); }),
        Text('${visible.length} rekod sepadan'),
        if (visible.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Tiada rekod sepadan.')),
        for (final r in visible) Padding(padding: const EdgeInsets.only(top: 8), child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.fileNumber, style: AppTypography.headingSmall(dark)),
          Text(r.title),
          Text(r.isActive ? 'Aktif' : 'Tidak aktif'),
          if (widget.allowsUpdate()) TextButton.icon(onPressed: () => _openEditor(r), icon: const Icon(Icons.edit), label: const Text('Kemaskini')),
        ]))),
      ],
    ]);
  }
}
