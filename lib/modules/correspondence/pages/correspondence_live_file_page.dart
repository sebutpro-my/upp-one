import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../repositories/supabase_correspondence_repository.dart';

// UPP ONE — Module 3.5C-2B. Live catalogue with read-only editor preview.
// No write RPC is connected to this page.
class CorrespondenceLiveFilePage extends StatefulWidget {
  const CorrespondenceLiveFilePage({
    super.key,
    required this.scope,
    required this.allowsAccess,
    required this.onBack,
    this.allowsCreate,
    this.allowsUpdate,
  });

  final CorrespondenceReadScope scope;
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final bool Function()? allowsCreate;
  final bool Function()? allowsUpdate;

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

  bool get _canCreate => _allowed && widget.allowsCreate?.call() == true;
  bool get _canUpdate => _allowed && widget.allowsUpdate?.call() == true;
  bool get _canEdit => _selected == null ? _canCreate : _canUpdate;

  void _openEditor(FileReference? record) {
    if (record == null ? !_canCreate : !_canUpdate) return;
    if (record != null && !_files.items.any(
        (item) => item.id == record.id && item.version == record.version)) {
      return;
    }
    _debounce?.cancel();
    _debounce = null;
    setState(() {
      _selected = record;
      _editing = true;
    });
  }

  void _closeEditor() {
    if (!mounted) return;
    setState(() {
      _editing = false;
      _selected = null;
    });
    if (_allowed && _waiting) unawaited(_apply());
  }

  bool get _allowed => mounted && widget.allowsAccess() && _files.canRead;

  @override
  void initState() {
    super.initState();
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_allowed) {
        unawaited(_apply());
      }
    });
  }

  @override
  void didUpdateWidget(covariant CorrespondenceLiveFilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.scope, widget.scope) || !_allowed) {
      _debounce?.cancel();
      _files.invalidate();
      _selected = null;
      _editing = false;
    } else if (_editing && !_canEdit) {
      _selected = null;
      _editing = false;
    }
  }

  Future<void> _apply() async {
    _debounce?.cancel();
    _debounce = null;
    if (!_allowed) {
      return;
    }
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
            onPressed: _editing ? _closeEditor : widget.onBack,
            icon: const Icon(Icons.arrow_back),
            label: Text(_editing
                ? 'Kembali ke senarai fail'
                : 'Kembali ke Surat Menyurat'),
          ),
        ),
        Text('Pengurusan Fail', style: AppTypography.headingLarge(dark)),
        const SizedBox(height: 8),
        const Text('MOD BACAAN SEBENAR — Katalog Supabase. '
            'Borang tersedia untuk semakan sahaja; simpanan belum diaktifkan.'),
        const SizedBox(height: 16),
        if (!_allowed)
          const Text('Akses tidak tersedia.')
        else if (_editing) ...[
          if (_canEdit)
            _FileEditorPreview(
              key: ValueKey(_selected?.id ?? 'new-file'),
              record: _selected,
              allowsAccess: () => _editing && _canEdit,
              onCancel: _closeEditor,
            )
          else
            const Text('Akses borang tidak tersedia.'),
        ] else ...[
          if (_canCreate) ...[
            OutlinedButton.icon(
              onPressed: () => _openEditor(null),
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
          if (_canUpdate)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _openEditor(record),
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


/// Memory-only preview. This widget has no transport, storage or save callback.
class _FileEditorPreview extends StatefulWidget {
  const _FileEditorPreview({
    super.key,
    required this.record,
    required this.allowsAccess,
    required this.onCancel,
  });

  final FileReference? record;
  final bool Function() allowsAccess;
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
    _number = TextEditingController(text: widget.record?.fileNumber ?? '');
    _title = TextEditingController(text: widget.record?.title ?? '');
    _active = widget.record?.isActive ?? true;
  }

  bool _validText(String value, int max) {
    final trimmed = value.trim();
    return trimmed.isNotEmpty &&
        trimmed.runes.length <= max &&
        !value.runes.any(
          (code) => code < 32 || (code >= 127 && code <= 159),
        );
  }

  void _inputChanged() {
    if (!mounted || !widget.allowsAccess()) return;
    if (_reviewed || _error != null) {
      setState(() {
        _reviewed = false;
        _error = null;
      });
    }
  }

  void _review() {
    if (!mounted || !widget.allowsAccess()) return;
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
          const Text('Semakan borang sahaja. Gunakan input rekaan. '
              'Tiada perubahan dihantar ke pangkalan data.'),
          const SizedBox(height: 16),
          TextField(
            controller: _number,
            readOnly: record != null,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Nombor fail induk *'),
            onChanged: (_) => _inputChanged(),
          ),
          if (record != null)
            const Text('Nombor fail induk tidak boleh diubah.'),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: 500,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Tajuk fail *'),
            onChanged: (_) => _inputChanged(),
          ),
          if (record != null) ...[
            SwitchListTile(
              title: const Text('Fail aktif'),
              value: _active,
              onChanged: (value) {
                if (!widget.allowsAccess()) return;
                setState(() {
                  _active = value;
                  _reviewed = false;
                  _error = null;
                });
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
            onPressed: _review,
            child: const Text('Semak borang'),
          ),
          const ElevatedButton(
            onPressed: null,
            child: Text('Simpan (belum diaktifkan)'),
          ),
          TextButton(onPressed: widget.onCancel, child: const Text('Batal')),
        ],
      ),
    );
  }
}
