/// Data contract for the four authenticated notification RPCs.
/// No recipient, actor, or deduplication key is exposed to the client.
enum NotificationCategory {
  correspondence('correspondence', 'Surat Menyurat'),
  delivery('delivery', 'Penghantaran Surat'),
  workOrder('work_order', 'Inden Kerja'),
  eft('eft', 'EFT Bayaran'),
  task('task', 'Tugasan'),
  project('project', 'Projek'),
  finance('finance', 'Kewangan'),
  approval('approval', 'Kelulusan'),
  emergency('emergency', 'Kecemasan'),
  system('system', 'Sistem');

  final String code;
  final String label;

  const NotificationCategory(this.code, this.label);

  static NotificationCategory fromCode(Object? value) {
    for (final category in values) {
      if (category.code == value) return category;
    }
    throw const FormatException('Invalid notification category.');
  }
}

enum NotificationPriority {
  low, normal, high, critical;

  static NotificationPriority fromCode(Object? value) {
    for (final priority in values) {
      if (priority.name == value) return priority;
    }
    throw const FormatException('Invalid notification priority.');
  }
}

final _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

String _uuid(Object? value) {
  if (value is! String || !_uuidPattern.hasMatch(value) || value.length != 36) {
    throw const FormatException('Invalid notification identifier.');
  }
  return value;
}

String _string(Object? value, int maximum) {
  if (value is! String || value.trim().isEmpty || value.runes.length > maximum) {
    throw const FormatException('Invalid notification text.');
  }
  return value;
}

int _count(Object? value) {
  if (value is! int || value < 0) {
    throw const FormatException('Invalid notification count.');
  }
  return value;
}

DateTime _timestamp(Object? value) {
  if (value is! String) {
    throw const FormatException('Invalid notification timestamp.');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null || !parsed.isUtc) {
    throw const FormatException('Invalid notification timestamp.');
  }
  return parsed;
}

class NotificationCursor {
  final String createdAtRaw;
  final String id;

  NotificationCursor({required this.createdAtRaw, required this.id}) {
    _timestamp(createdAtRaw);
    _uuid(id);
  }
}

class AppNotification {
  final String id;
  final NotificationCategory category;
  final String eventCode;
  final String title;
  final String message;
  final NotificationPriority priority;
  final String? sourceModule;
  final String? sourceRecordId;
  final DateTime createdAt;
  final String createdAtRaw;
  final DateTime? readAt;

  const AppNotification._({
    required this.id,
    required this.category,
    required this.eventCode,
    required this.title,
    required this.message,
    required this.priority,
    required this.sourceModule,
    required this.sourceRecordId,
    required this.createdAt,
    required this.createdAtRaw,
    required this.readAt,
  });

  bool get isRead => readAt != null;

  // Preserve PostgreSQL timestamp precision, including on Flutter Web.
  NotificationCursor get cursor => NotificationCursor(
    createdAtRaw: createdAtRaw,
    id: id,
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final sourceModule = json['source_module'];
    final sourceId = json['source_record_id'];
    const modules = {
      'correspondence', 'documents', 'tasks', 'projects', 'finance',
      'activities', 'reports', 'accounts', 'settings', 'audit',
    };
    if ((sourceModule == null) != (sourceId == null) ||
        (sourceModule != null && !modules.contains(sourceModule))) {
      throw const FormatException('Invalid notification source.');
    }
    final eventCode = _string(json['event_code'], 80);
    if (!RegExp(r'^[a-z][a-z0-9_]{0,79}$').hasMatch(eventCode)) {
      throw const FormatException('Invalid notification event.');
    }
    final createdAt = _timestamp(json['created_at']);
    final readAt = json['read_at'] == null ? null : _timestamp(json['read_at']);
    if (readAt != null && readAt.isBefore(createdAt)) {
      throw const FormatException('Invalid notification read time.');
    }
    return AppNotification._(
      id: _uuid(json['id']),
      category: NotificationCategory.fromCode(json['category']),
      eventCode: eventCode,
      title: _string(json['title'], 160),
      message: _string(json['message'], 1000),
      priority: NotificationPriority.fromCode(json['priority']),
      sourceModule: sourceModule as String?,
      sourceRecordId: sourceId == null ? null : _uuid(sourceId),
      createdAt: createdAt,
      createdAtRaw: json['created_at'] as String,
      readAt: readAt,
    );
  }
}

class NotificationSummary {
  final int totalCount;
  final int unreadCount;

  const NotificationSummary._(this.totalCount, this.unreadCount);

  factory NotificationSummary.fromJson(Map<String, dynamic> json) {
    final total = _count(json['total_count']);
    final unread = _count(json['unread_count']);
    if (unread > total) {
      throw const FormatException('Invalid notification summary.');
    }
    return NotificationSummary._(total, unread);
  }
}

class NotificationPageResult {
  final List<AppNotification> items;
  final bool hasMore;

  NotificationPageResult._(List<AppNotification> items, this.hasMore)
      : items = List.unmodifiable(items);

  NotificationCursor? get nextCursor =>
      hasMore && items.isNotEmpty ? items.last.cursor : null;

  factory NotificationPageResult.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final hasMore = json['has_more'];
    if (rawItems is! List || hasMore is! bool || rawItems.length > 100 ||
        (hasMore && rawItems.isEmpty)) {
      throw const FormatException('Invalid notification page.');
    }
    final items = <AppNotification>[];
    final ids = <String>{};
    for (final raw in rawItems) {
      if (raw is! Map) {
        throw const FormatException('Invalid notification item.');
      }
      final item = AppNotification.fromJson(Map<String, dynamic>.from(raw));
      if (!ids.add(item.id)) {
        throw const FormatException('Duplicate notification item.');
      }
      items.add(item);
    }
    return NotificationPageResult._(items, hasMore);
  }
}

enum NotificationReadStatus {
  updated, unchanged;

  static NotificationReadStatus fromCode(Object? value) => switch (value) {
    'updated' => NotificationReadStatus.updated,
    'unchanged' => NotificationReadStatus.unchanged,
    _ => throw const FormatException('Invalid notification update status.'),
  };
}

class NotificationReadResult {
  final NotificationReadStatus status;
  final String id;
  final DateTime readAt;

  const NotificationReadResult._(this.status, this.id, this.readAt);

  factory NotificationReadResult.fromJson(Map<String, dynamic> json) =>
      NotificationReadResult._(
        NotificationReadStatus.fromCode(json['status']),
        _uuid(json['id']),
        _timestamp(json['read_at']),
      );
}

class NotificationBulkReadResult {
  final NotificationReadStatus status;
  final int updatedCount;

  const NotificationBulkReadResult._(this.status, this.updatedCount);

  factory NotificationBulkReadResult.fromJson(Map<String, dynamic> json) {
    final status = NotificationReadStatus.fromCode(json['status']);
    final count = _count(json['updated_count']);
    if ((status == NotificationReadStatus.updated) != (count > 0)) {
      throw const FormatException('Invalid notification bulk update.');
    }
    return NotificationBulkReadResult._(status, count);
  }
}
