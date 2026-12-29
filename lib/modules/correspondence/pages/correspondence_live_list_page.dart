import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_live_mutation_controller.dart';
import '../controllers/correspondence_transaction_recovery.dart';
import '../repositories/supabase_correspondence_repository.dart';
import '../models/correspondence_dashboard_navigation.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import 'correspondence_live_detail_page.dart';

/// Isolated live read-only list. No simulation data or write callbacks.
class CorrespondenceLiveListPage extends StatefulWidget {
  final CorrespondenceDashboardDestination destination;
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final String? initialDetailId;
  final ValueChanged<String?>? onDetailChanged;
  final CorrespondenceReadScope scope;
  final bool Function(String)? allowsLiveWorkflowAction;
  final bool Function(String)? allowsDocumentAction;
  final CorrespondenceLiveMutationController? liveMutation;

  const CorrespondenceLiveListPage({
    super.key,
    required this.destination,
    required this.allowsAccess,
    required this.onBack,
    this.initialDetailId,
    this.onDetailChanged,
    required this.scope,
    this.allowsLiveWorkflowAction,
    this.allowsDocumentAction,
    this.liveMutation,
  });

  @override
  State<CorrespondenceLiveListPage> createState() => _CorrespondenceLiveListPageState();
}

class _CorrespondenceLiveListPageState extends State<CorrespondenceLiveListPage> {
  final _search = TextEditingController();
  String _priority = '';
  String _status = '';
  String? _error;
  String? _detailId;
  Timer? _searchDebounce;
  CorrespondenceRequest? _prepared;
  late final CorrespondenceListController _list;

  @override
  void initState() {
    super.initState();
    _detailId = widget.initialDetailId;
    final boundScope = widget.scope;
    final boundDestination = widget.destination;
    _list = CorrespondenceListController(
      CorrespondenceReadScope(
        identity: boundScope.identity,
        currentIdentity: boundScope.currentIdentity,
        allowsAccess: () => mounted &&
            identical(widget.scope, boundScope) &&
            widget.destination == boundDestination &&
            boundDestination != CorrespondenceDashboardDestination.dashboard &&
            boundDestination != CorrespondenceDashboardDestination.files &&
            boundScope.isCurrent && widget.allowsAccess(),
      ),
      SupabaseCorrespondenceRepository(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _detailId == null) unawaited(_apply());
    });
  }

  @override
  void didUpdateWidget(covariant CorrespondenceLiveListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.scope, widget.scope) ||
        oldWidget.destination != widget.destination || !_list.canRead) {
      _searchDebounce?.cancel();
      _detailId = null;
      _list.invalidate();
    }
  }

  bool get _fixedCompleted =>
      widget.destination == CorrespondenceDashboardDestination.completed;

  bool get _dispatchQueue =>
      widget.destination == CorrespondenceDashboardDestination.dispatchQueue;

  static const _statusLabels = <LetterStatus, String>{
    LetterStatus.registered: 'Berdaftar',
    LetterStatus.awaitingMinutes: 'Menunggu minit',
    LetterStatus.awaitingAction: 'Menunggu tindakan',
    LetterStatus.inProgress: 'Dalam tindakan',
    LetterStatus.completed: 'Selesai',
    LetterStatus.cancelled: 'Dibatalkan',
    LetterStatus.draft: 'Draf',
    LetterStatus.underReview: 'Dalam semakan',
    LetterStatus.returned: 'Dikembalikan',
    LetterStatus.awaitingSignature: 'Menunggu tandatangan',
    LetterStatus.signed: 'Ditandatangani',
    LetterStatus.sent: 'Dihantar',
  };

  Future<void> _apply() async {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    if (!mounted || !widget.allowsAccess() || !_list.canRead) return;
    final search = _search.text.trim();
    if (search.runes.length > 200 ||
        search.runes.any((code) => code < 32 || (code >= 127 && code <= 159))) {
      _list.beginRequest();
      _list.clearState();
      setState(() {
        _prepared = null;
        _error = 'Carian mesti tidak melebihi 200 aksara dan tanpa aksara kawalan.';
      });
      return;
    }
    final direction = switch (widget.destination) {
      CorrespondenceDashboardDestination.incoming => LetterDirection.incoming,
      CorrespondenceDashboardDestination.outgoing ||
      CorrespondenceDashboardDestination.dispatchQueue => LetterDirection.outgoing,
      _ => null,
    };
    final status = _dispatchQueue ? LetterStatus.registered :
        _fixedCompleted ? LetterStatus.completed :
        (_status.isEmpty ? null : LetterStatus.values.byName(_status));
    final priority = _priority.isEmpty ? null : LetterPriority.values.byName(_priority);
    final assigned = widget.destination == CorrespondenceDashboardDestination.myActions;
    CorrespondenceRequest requestFor(CorrespondenceCursor? cursor) => CorrespondenceRequest.list(
      search: search.isEmpty ? null : search,
      direction: direction,
      status: status, priority: priority, assignedToMe: assigned,
      cursor: cursor,
    );
    setState(() {
      _error = null;
      _prepared = requestFor(null);
    });
    await _list.search(requestFor);
  }

  void _clear() {
    if (!widget.allowsAccess() || !_list.canRead) return;
    _search.clear();
    setState(() {
      _priority = '';
      _status = '';
      _error = null;
      _prepared = null;
    });
    unawaited(_apply());
  }

  void _scheduleSearch() {
    _searchDebounce?.cancel();
    if (!mounted || !widget.allowsAccess() || !_list.canRead) return;
    // Reject pending responses immediately, before the debounce expires.
    _list.beginRequest();
    _list.clearState();
    setState(() {
      _prepared = null;
      _error = null;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted && widget.allowsAccess() && _list.canRead) {
        unawaited(_apply());
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _list.dispose();
    _search.dispose();
    super.dispose();
  }

  void _openDetail(CorrespondenceRecord record) {
    if (!mounted || !widget.allowsAccess() || !_list.canRead ||
        _list.phase != CorrespondenceReadPhase.ready ||
        !_list.items.any((item) => item.id == record.id)) {
      return;
    }
    _searchDebounce?.cancel();
    setState(() => _detailId = record.id);
    widget.onDetailChanged?.call(record.id);
  }

  void _closeDetail() {
    if (!mounted) {
      return;
    }
    setState(() => _detailId = null);
    widget.onDetailChanged?.call(null);
    if (widget.allowsAccess() && _list.canRead) {
      unawaited(_apply());
    }
  }

  Widget _choice(String label, String value, Map<String, String> options,
      ValueChanged<String?>? onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        DropdownButton<String>(
          isExpanded: true,
          value: value,
          items: [
            for (final entry in options.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess() || !_list.canRead) {
      return const Center(child: Text('Akses surat menyurat tidak tersedia.'));
    }
    final detailId = _detailId;
    if (detailId != null) {
      return CorrespondenceLiveDetailPage(
        key: ValueKey(detailId),
        recordId: detailId,
        scope: widget.scope,
        liveMutation: widget.liveMutation,
        allowsAccess: () => mounted && _detailId == detailId &&
            widget.allowsAccess() && _list.canRead,
        allowsDocumentAction: (permission) => mounted &&
            _detailId == detailId && widget.allowsAccess() && _list.canRead &&
            widget.allowsDocumentAction?.call(permission) == true,
        allowsLiveWorkflowAction: (action) => mounted &&
            _detailId == detailId && widget.allowsAccess() && _list.canRead &&
            widget.allowsLiveWorkflowAction?.call(action) == true,
        onBack: _closeDetail,
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
        Text(widget.destination.label, style: AppTypography.headingLarge(isDark)),
        const SizedBox(height: 12),
        Text(correspondenceWorkflowWritesEnabled ? 'Rekod Supabase mengikut akses akaun anda.' : 'MOD BACAAN SEBENAR — rekod Supabase yang dibenarkan sahaja. Butiran dan sejarah tersedia. Perubahan data tidak diaktifkan dalam paparan ini.'),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Carian & penapisan', style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Tajuk atau nombor rujukan / pendaftaran',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => _scheduleSearch(),
                onSubmitted: (_) => unawaited(_apply()),
              ),
              const SizedBox(height: 12),
              _choice('Keutamaan', _priority, const {
                '': 'Semua keutamaan',
                'normal': 'Biasa',
                'urgent': 'Segera',
                'critical': 'Kritikal',
              }, (value) {
                if (value == null || !widget.allowsAccess()) return;
                setState(() => _priority = value);
                unawaited(_apply());
              }),
              const SizedBox(height: 12),
              _choice('Status', _dispatchQueue ? 'registered' : _fixedCompleted ? 'completed' : _status, {
                '': 'Semua status',
                for (final entry in _statusLabels.entries) entry.key.name: entry.value,
              }, _fixedCompleted || _dispatchQueue ? null : (value) {
                if (value == null || !widget.allowsAccess()) return;
                setState(() => _status = value);
                unawaited(_apply());
              }),
              if (_dispatchQueue)
                const Text('Pilih surat keluar berdaftar dan tekan Rekod penghantaran. Hanya surat yang belum dihantar dipaparkan.'),
              if (widget.destination == CorrespondenceDashboardDestination.myActions)
                const Text('Skop tetap: tugasan aktif yang ditetapkan kepada saya.'),
              if (_error != null) Text(_error!),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  const Text('Carian dan penapis digunakan secara automatik.'),
                  TextButton(onPressed: _clear, child: const Text('Set semula')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Senarai surat', style: AppTypography.headingSmall(isDark)),
              const SizedBox(height: 8),
              AnimatedBuilder(
                animation: _list,
                builder: (context, _) {
                  if (!widget.allowsAccess() || !_list.canRead) {
                    return const Text('Akses tidak tersedia.');
                  }
                  if (_prepared == null) {
                    return _error != null
                        ? const Text('Betulkan input carian untuk meneruskan.')
                        : const Text('Menyediakan carian...');
                  }
                  if (_list.phase == CorrespondenceReadPhase.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (_list.phase == CorrespondenceReadPhase.failed) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Carian rekod gagal. Sila cuba semula.'),
                        OutlinedButton(
                          onPressed: _list.refresh,
                          child: const Text('Cuba semula'),
                        ),
                      ],
                    );
                  }
                  final items = _list.items;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Rekod dimuat: ${items.length}'),
                      OutlinedButton.icon(
                        onPressed: _list.loadingMore ? null : _list.refresh,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Muat semula'),
                      ),
                      if (items.isEmpty) const Text('Tiada rekod sepadan.'),
                      for (final record in items) ...[
                        const Divider(),
                        Text(record.subject, style: AppTypography.bodyMedium(isDark)),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => _openDetail(record),
                            child: const Text('Lihat butiran'),
                          ),
                        ),
                        Text('${record.registrationNumber ?? "—"} · ${record.referenceNumber ?? "—"}'),
                        Text('${record.direction == LetterDirection.incoming ? "Surat masuk" : "Surat keluar"} · ${_statusLabels[record.status] ?? record.status.name}'),
                        Text('Keutamaan: ${switch (record.priority) { LetterPriority.normal => "Biasa", LetterPriority.urgent => "Segera", LetterPriority.critical => "Kritikal" }}'),
                      ],
                      if (_list.error != null)
                        const Text('Halaman tambahan gagal dimuatkan. Rekod sedia ada dikekalkan.'),
                      if (_list.loadingMore)
                        const Center(child: CircularProgressIndicator())
                      else if (_list.hasMore)
                        OutlinedButton(
                          onPressed: _list.loadMore,
                          child: Text(_list.error == null
                              ? 'Muat lagi' : 'Cuba muat lagi'),
                        )
                      else if (items.isNotEmpty)
                        const Text('Semua rekod sepadan telah dimuatkan.'),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
