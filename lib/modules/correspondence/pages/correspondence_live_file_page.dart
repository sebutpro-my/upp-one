import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../repositories/supabase_correspondence_repository.dart';

// UPP ONE — Module 3.5B-4. Isolated, read-only live file catalogue.
class CorrespondenceLiveFilePage extends StatefulWidget {
  const CorrespondenceLiveFilePage({
    super.key,
    required this.scope,
    required this.allowsAccess,
    required this.onBack,
  });

  final CorrespondenceReadScope scope;
  final bool Function() allowsAccess;
  final VoidCallback onBack;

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
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Kembali ke Surat Menyurat'),
          ),
        ),
        Text('Pengurusan Fail', style: AppTypography.headingLarge(dark)),
        const SizedBox(height: 8),
        const Text('MOD BACAAN SEBENAR — Katalog Supabase. '
            'Pendaftaran dan pengemaskinian belum diaktifkan.'),
        const SizedBox(height: 16),
        if (!_allowed)
          const Text('Akses tidak tersedia.')
        else ...[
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
