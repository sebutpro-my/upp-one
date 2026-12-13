import 'package:material_ui/material_ui.dart';

import '../core/models/app_notification.dart';
import '../core/services/notification_service.dart';
import '../core/services/supabase_service.dart';
import '../core/services/supabase_session_identity_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_card.dart';
import '../widgets/app_stat_card.dart';

/// Mount only inside the protected application shell, keyed by session.
class NotificationCentrePage extends StatefulWidget {
  final ValueChanged<NotificationSummary?>? onSummaryChanged;

  const NotificationCentrePage({super.key, this.onSummaryChanged});

  @override
  State<NotificationCentrePage> createState() => _NotificationCentrePageState();
}

class _NotificationCentrePageState extends State<NotificationCentrePage> {
  final _service = const NotificationService();
  late final String? _userId;
  late final String? _sessionId;
  NotificationSummary? _summary;
  List<AppNotification> _items = [];
  NotificationCursor? _cursor;
  NotificationCategory? _category;
  bool _unreadOnly = false;
  bool _busy = false;
  bool _failed = false;
  String? _notice;
  int _generation = 0;

  bool get _sameSession => _userId != null && _sessionId != null &&
      SupabaseService.client.auth.currentUser?.id == _userId &&
      SupabaseSessionIdentityService.currentSessionId == _sessionId &&
      SupabaseSessionIdentityService.sessionExists == true;

  bool _current(int generation) => mounted &&
      generation == _generation && _sameSession;

  @override
  void initState() {
    super.initState();
    _userId = SupabaseService.client.auth.currentUser?.id;
    _sessionId = SupabaseSessionIdentityService.currentSessionId;
    _load(notifyLoading: false);
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  void _clear() {
    _summary = null;
    _items = [];
    _cursor = null;
  }

  void _fail(int generation, {String? notice}) {
    if (!mounted || generation != _generation) return;
    setState(() {
      _clear();
      _busy = false;
      _failed = true;
      _notice = notice;
    });
    widget.onSummaryChanged?.call(null);
  }

  Future<void> _load({bool append = false, String? notice, bool notifyLoading = true}) async {
    if (!mounted || _busy || !_sameSession) return;
    final cursor = append ? _cursor : null;
    if (append && cursor == null) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _failed = false;
      _notice = notice;
      if (!append) _clear();
    });
    if (notifyLoading) widget.onSummaryChanged?.call(null);
    await _fetch(generation, cursor: cursor, append: append);
  }

  Future<void> _fetch(int generation, {
    NotificationCursor? cursor,
    bool append = false,
  }) async {
    try {
      if (!_current(generation)) return;
      final summary = await _service.fetchSummary();
      if (!_current(generation)) {
        _fail(generation);
        return;
      }
      final page = await _service.fetchNotifications(
        unreadOnly: _unreadOnly,
        category: _category,
        cursor: cursor,
      );
      if (!_current(generation)) {
        _fail(generation);
        return;
      }
      final existing = append ? _items : <AppNotification>[];
      final ids = existing.map((item) => item.id).toSet();
      if (page.items.any((item) => !ids.add(item.id))) {
        throw const FormatException('Duplicate notification page.');
      }
      setState(() {
        _summary = summary;
        _items = [...existing, ...page.items];
        _cursor = page.nextCursor;
        _busy = false;
        _failed = false;
      });
      widget.onSummaryChanged?.call(summary);
    } catch (_) {
      _fail(generation);
    }
  }

  Future<void> _mark({String? id}) async {
    if (_busy || !_sameSession || _failed) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _notice = null;
    });
    widget.onSummaryChanged?.call(null);
    try {
      if (id == null) {
        await _service.markAllAsRead();
      } else {
        await _service.markAsRead(id);
      }
      if (!_current(generation)) {
        _fail(generation);
        return;
      }
    } catch (_) {
      _fail(generation, notice: 'Status tindakan belum dapat disahkan. Muat semula untuk menyemak status terkini.');
      return;
    }
    setState(() {
      _clear();
      _notice = 'Status bacaan telah dikemas kini.';
    });
    await _fetch(generation);
  }

  String _date(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year}  '
        '${two(local.hour)}:${two(local.minute)}';
  }

  String _priority(NotificationPriority value) => switch (value) {
    NotificationPriority.low => 'Rendah',
    NotificationPriority.normal => 'Biasa',
    NotificationPriority.high => 'Tinggi',
    NotificationPriority.critical => 'Kritikal',
  };

  Widget _notification(AppNotification item, bool dark) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(item.isRead ? Icons.notifications_none : Icons.notifications_active,
                color: AppColors.primary(dark)),
            const SizedBox(width: 12),
            Expanded(child: Text(item.title, style: AppTypography.headingSmall(dark))),
          ],
        ),
        const SizedBox(height: 8),
        Text('${item.category.label} • ${_priority(item.priority)} • '
            '${item.isRead ? 'Dibaca' : 'Belum dibaca'}',
            style: AppTypography.label(dark)),
        const SizedBox(height: 8),
        Text(item.message, style: AppTypography.bodyMedium(dark)),
        const SizedBox(height: 8),
        Text(_date(item.createdAt), style: AppTypography.caption(dark)),
        if (item.sourceRecordId != null) ...[
          const SizedBox(height: 8),
          Text('Pautan rekod asal belum tersedia.', style: AppTypography.caption(dark)),
        ],
        if (!item.isRead) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: ValueKey('notification_read_${item.id}'),
            onPressed: _busy ? null : () => _mark(id: item.id),
            child: const Text('Tanda dibaca'),
          ),
        ],
      ],
    ),
  );

  Widget _stateCard(bool dark, IconData icon, String title, String message,
      {bool retry = false}) => AppCard(
    child: Column(
      children: [
        Icon(icon, size: 40, color: AppColors.secondaryText(dark)),
        const SizedBox(height: 12),
        Text(title, style: AppTypography.headingSmall(dark), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(message, style: AppTypography.bodyMedium(dark), textAlign: TextAlign.center),
        if (retry) ...[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _busy ? null : () => _load(), child: const Text('Cuba semula')),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (!_sameSession) return const SizedBox.shrink();
    return SingleChildScrollView(
      key: const Key('notification_centre'),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Utama / Notifikasi', style: AppTypography.caption(dark)),
              const SizedBox(height: 8),
              Text('Pusat Notifikasi', style: AppTypography.headingLarge(dark)),
              const SizedBox(height: 8),
              Text('Makluman, tugasan dan perkembangan terkini anda.',
                  style: AppTypography.bodyMedium(dark)),
              const SizedBox(height: 16),
              LayoutBuilder(builder: (context, constraints) {
                final width = constraints.maxWidth;
                final cardWidth = width >= 340 ? (width - 12) / 2 : width;
                return Wrap(spacing: 12, runSpacing: 12, children: [
                  SizedBox(width: cardWidth, child: AppStatCard(
                    title: 'Jumlah Notifikasi', value: _summary?.totalCount.toString() ?? '—',
                    icon: Icons.notifications_none,
                  )),
                  SizedBox(width: cardWidth, child: AppStatCard(
                    title: 'Belum Dibaca', value: _summary?.unreadCount.toString() ?? '—',
                    icon: Icons.mark_email_unread,
                  )),
                ]);
              }),
              const SizedBox(height: 16),
              AppCard(child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final unread in [false, true])
                      ChoiceChip(label: Text(unread ? 'Belum dibaca' : 'Semua'),
                        selected: _unreadOnly == unread,
                        onSelected: _busy ? null : (selected) {
                          if (!selected || !_sameSession || _unreadOnly == unread) return;
                          setState(() => _unreadOnly = unread);
                          _load();
                        }),
                  ]),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _category?.code ?? '',
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kategori'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Semua kategori')),
                      for (final category in NotificationCategory.values)
                        DropdownMenuItem(value: category.code, child: Text(category.label)),
                    ],
                    onChanged: _busy ? null : (value) {
                      if (value == null || !_sameSession) return;
                      setState(() => _category = value.isEmpty ? null : NotificationCategory.fromCode(value));
                      _load();
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(onPressed: _busy ? null : () => _load(),
                      icon: const Icon(Icons.refresh), label: const Text('Muat semula')),
                    OutlinedButton(onPressed: _busy || (_summary?.unreadCount ?? 0) == 0
                        ? null : () => _mark(), child: const Text('Tanda semua dibaca')),
                  ]),
                  const SizedBox(height: 8),
                  Text('Tanda semua dibaca meliputi semua kategori.', style: AppTypography.caption(dark)),
                ],
              )),
              const SizedBox(height: 16),
              if (_notice != null) ...[
                Text(_notice!, style: AppTypography.bodyMedium(dark)),
                const SizedBox(height: 12),
              ],
              if (_busy) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
              ],
              if (_failed)
                _stateCard(dark, Icons.error_outline, 'Notifikasi tidak dapat dimuatkan',
                    'Semak sambungan dan sesi anda.', retry: true)
              else if (!_busy && _items.isEmpty)
                _stateCard(dark, Icons.notifications_none, 'Tiada notifikasi',
                    'Tiada notifikasi untuk penapis semasa.')
              else ...[
                for (final item in _items) ...[
                  _notification(item, dark),
                  const SizedBox(height: 12),
                ],
                if (_cursor != null)
                  OutlinedButton(onPressed: _busy ? null : () => _load(append: true),
                      child: const Text('Muat lebih banyak')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
