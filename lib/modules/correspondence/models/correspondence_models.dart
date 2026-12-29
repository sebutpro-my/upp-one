// UPP ONE — Module 2.3B-1. RPC response models (no database access).
typedef JsonMap = Map<String, Object?>;

class RpcJson {
  RpcJson._();
  static JsonMap object(Object? value) {
    if (value is! Map || value.keys.any((key) => key is! String)) {
      throw const FormatException('Expected JSON object');
    }
    return Map<String, Object?>.from(value);
  }
  static String text(JsonMap json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Invalid field: $key');
    }
    return value;
  }
  static String? optionalText(JsonMap json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is! String) throw FormatException('Invalid field: $key');
    return value;
  }
  static final _uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
  static String uuid(String value) {
    if (!_uuid.hasMatch(value)) throw const FormatException('Invalid UUID');
    return value;
  }
  static String? optionalUuid(JsonMap json, String key) {
    final value = optionalText(json, key);
    return value == null ? null : uuid(value);
  }
  static int version(Object? value) {
    if (value is! int || value < 1 || value > 9007199254740991) {
      throw const FormatException('Invalid or unsafe version');
    }
    return value;
  }
  static bool boolean(JsonMap json, String key) {
    final value = json[key];
    if (value is! bool) throw FormatException('Invalid field: $key');
    return value;
  }
  // Keep dates as calendar strings, never convert through a time zone.
  static String date(String value) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      throw const FormatException('Invalid calendar date');
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null || parsed.year < 1 || parsed.toIso8601String().substring(0, 10) != value) {
      throw const FormatException('Invalid calendar date');
    }
    return value;
  }
  static String? optionalDate(JsonMap json, String key) {
    final value = optionalText(json, key);
    return value == null ? null : date(value);
  }
  // Preserve the original timestamp, including microseconds, for keyset cursors.
  static String timestamp(String value) {
    if (!RegExp(r'(Z|[+-]\d{2}(:?\d{2})?)$', caseSensitive: false).hasMatch(value) || !value.contains('T') && !value.contains(' ') || DateTime.tryParse(value) == null) {
      throw const FormatException('Invalid timestamp');
    }
    return value;
  }
  static String? optionalTimestamp(JsonMap json, String key) {
    final value = optionalText(json, key);
    return value == null ? null : timestamp(value);
  }
  static List<T> list<T>(Object? value, T Function(Object?) parse) {
    if (value is! List) throw const FormatException('Expected JSON array');
    return List<T>.unmodifiable(value.map(parse));
  }
  static T choice<T extends Enum>(Object? value, List<T> values) {
    for (final item in values) {
      if (rpcEnumValue(item) == value) return item;
    }
    throw const FormatException('Unsupported enum value');
  }
}

enum LetterDirection { incoming, outgoing }
enum LetterStatus { registered, awaitingMinutes, awaitingAction, inProgress, completed, cancelled, draft, underReview, returned, awaitingSignature, signed, sent }
enum LetterPriority { normal, urgent, critical }
enum LetterVisibility { normal, restricted }
enum AssignmentStatus { pending, inProgress, completed, revoked }
enum ArchiveFilter { active, archived, all }
enum ReviewDecision { returned, awaitingSignature }

// Keep Dart identifiers separate from PostgreSQL wire values.
String rpcEnumValue(Enum value) => switch (value) {
  LetterStatus.awaitingMinutes => 'awaiting_minutes',
  LetterStatus.awaitingAction => 'awaiting_action',
  LetterStatus.inProgress => 'in_progress',
  LetterStatus.underReview => 'under_review',
  LetterStatus.awaitingSignature => 'awaiting_signature',
  AssignmentStatus.inProgress => 'in_progress',
  ReviewDecision.awaitingSignature => 'awaiting_signature',
  _ => value.name,
};

class CorrespondenceRecord {
  final String id;
  final LetterDirection direction;
  final String? registrationNumber;
  final String? referenceNumber;
  final String? fileReferenceId;
  final String subject;
  final String? letterDate;
  final String? receivedDate;
  final String? outgoingDate;
  final String? category;
  final LetterPriority priority;
  final LetterVisibility visibility;
  final LetterStatus status;
  final String createdAt;
  final String updatedAt;
  final int version;
  final String? archivedAt;
  final String? sender;
  final String? recipient;
  final String? notes;
  final String? createdBy;

  CorrespondenceRecord._({
    required this.id,
    required this.direction,
    required this.registrationNumber,
    required this.referenceNumber,
    required this.fileReferenceId,
    required this.subject,
    required this.letterDate,
    required this.receivedDate,
    required this.outgoingDate,
    required this.category,
    required this.priority,
    required this.visibility,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
    required this.archivedAt,
    required this.sender,
    required this.recipient,
    required this.notes,
    required this.createdBy,
  });

  factory CorrespondenceRecord.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return CorrespondenceRecord._(
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
      direction: RpcJson.choice(json['direction'], LetterDirection.values),
      registrationNumber: RpcJson.optionalText(json, 'registration_number'),
      referenceNumber: RpcJson.optionalText(json, 'reference_number'),
      fileReferenceId: RpcJson.optionalUuid(json, 'file_reference_id'),
      subject: RpcJson.text(json, 'subject'),
      letterDate: RpcJson.optionalDate(json, 'letter_date'),
      receivedDate: RpcJson.optionalDate(json, 'received_date'),
      outgoingDate: RpcJson.optionalDate(json, 'outgoing_date'),
      category: RpcJson.optionalText(json, 'category'),
      priority: RpcJson.choice(json['priority'], LetterPriority.values),
      visibility: RpcJson.choice(json['visibility'], LetterVisibility.values),
      status: RpcJson.choice(json['status'], LetterStatus.values),
      createdAt: RpcJson.timestamp(RpcJson.text(json, 'created_at')),
      updatedAt: RpcJson.timestamp(RpcJson.text(json, 'updated_at')),
      version: RpcJson.version(json['version']),
      archivedAt: RpcJson.optionalTimestamp(json, 'archived_at'),
      sender: RpcJson.optionalText(json, 'sender'),
      recipient: RpcJson.optionalText(json, 'recipient'),
      notes: RpcJson.optionalText(json, 'notes'),
      createdBy: RpcJson.optionalUuid(json, 'created_by'),
    );
  }
  bool get isArchived => archivedAt != null;
  bool get hasDetailAccess => createdBy != null;
}

class FileReference {
  final String id;
  final String fileNumber;
  final String title;
  final bool isActive;
  final String createdAt;
  final String updatedAt;
  final int version;

  FileReference._({
    required this.id,
    required this.fileNumber,
    required this.title,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
  });

  factory FileReference.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return FileReference._(
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
      fileNumber: RpcJson.text(json, 'file_number'),
      title: RpcJson.text(json, 'title'),
      isActive: RpcJson.boolean(json, 'is_active'),
      createdAt: RpcJson.timestamp(RpcJson.text(json, 'created_at')),
      updatedAt: RpcJson.timestamp(RpcJson.text(json, 'updated_at')),
      version: RpcJson.version(json['version']),
    );
  }
}

class CorrespondenceMinute {
  final String id;
  final String instruction;
  final String createdAt;

  CorrespondenceMinute._({
    required this.id,
    required this.instruction,
    required this.createdAt,
  });

  factory CorrespondenceMinute.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return CorrespondenceMinute._(
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
      instruction: RpcJson.text(json, 'instruction'),
      createdAt: RpcJson.timestamp(RpcJson.text(json, 'created_at')),
    );
  }
}

class CorrespondenceAssignment {
  final String id;
  final String? minuteId;
  final String assigneeUserId;
  final String instruction;
  final AssignmentStatus status;
  final String? dueDate;
  final String? resolutionNotes;
  final int version;
  final String? closedAt;

  CorrespondenceAssignment._({
    required this.id,
    required this.minuteId,
    required this.assigneeUserId,
    required this.instruction,
    required this.status,
    required this.dueDate,
    required this.resolutionNotes,
    required this.version,
    required this.closedAt,
  });

  factory CorrespondenceAssignment.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return CorrespondenceAssignment._(
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
      minuteId: RpcJson.optionalUuid(json, 'minute_id'),
      assigneeUserId: RpcJson.uuid(RpcJson.text(json, 'assignee_user_id')),
      instruction: RpcJson.text(json, 'instruction'),
      status: RpcJson.choice(json['status'], AssignmentStatus.values),
      dueDate: RpcJson.optionalDate(json, 'due_date'),
      resolutionNotes: RpcJson.optionalText(json, 'resolution_notes'),
      version: RpcJson.version(json['version']),
      closedAt: RpcJson.optionalTimestamp(json, 'closed_at'),
    );
  }
}

class CorrespondenceAssignee {
  final String userId;
  final String fullName;
  final String positionCode;
  final String positionLabel;

  CorrespondenceAssignee._({
    required this.userId,
    required this.fullName,
    required this.positionCode,
    required this.positionLabel,
  });

  factory CorrespondenceAssignee.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return CorrespondenceAssignee._(
      userId: RpcJson.uuid(RpcJson.text(json, 'user_id')),
      fullName: RpcJson.text(json, 'full_name'),
      positionCode: RpcJson.text(json, 'position_code'),
      positionLabel: RpcJson.text(json, 'position_label'),
    );
  }
}

class CorrespondenceWorkflow {
  final String id;
  final int version;
  final LetterStatus status;
  final List<CorrespondenceMinute> minutes;
  final List<CorrespondenceAssignment> assignments;

  CorrespondenceWorkflow._({
    required this.id,
    required this.version,
    required this.status,
    required this.minutes,
    required this.assignments,
  });

  factory CorrespondenceWorkflow.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return CorrespondenceWorkflow._(
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
      version: RpcJson.version(json['version']),
      status: RpcJson.choice(json['status'], LetterStatus.values),
      minutes: RpcJson.list(json['minutes'], CorrespondenceMinute.fromJson),
      assignments: RpcJson.list(json['assignments'], CorrespondenceAssignment.fromJson),
    );
  }
}

class CorrespondenceCursor {
  final String createdAt;
  final String id;

  CorrespondenceCursor._({
    required this.createdAt,
    required this.id,
  });

  factory CorrespondenceCursor.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return CorrespondenceCursor._(
      createdAt: RpcJson.timestamp(RpcJson.text(json, 'created_at')),
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
    );
  }
}

class CorrespondencePage<T> {
  final List<T> items;
  final bool hasMore;
  final CorrespondenceCursor? nextCursor;
  CorrespondencePage._(this.items, this.hasMore, this.nextCursor);
  factory CorrespondencePage.fromJson(Object? value, T Function(Object?) parse) {
    final json = RpcJson.object(value);
    final items = RpcJson.list(json['items'], parse);
    final more = RpcJson.boolean(json, 'has_more');
    final cursor = json['next_cursor'] == null ? null : CorrespondenceCursor.fromJson(json['next_cursor']);
    if (more != (cursor != null) || (more && items.isEmpty)) {
      throw const FormatException('Invalid pagination response');
    }
    return CorrespondencePage._(items, more, cursor);
  }
}

/// A receipt for one's own completed assignment, never a full letter.
class OwnCompletedAssignment {
  const OwnCompletedAssignment._({
    required this.assignmentId, required this.assignedAt,
    required this.completedAt, this.dueDate, this.resolutionNotes,
  });
  final String assignmentId;
  final String assignedAt;
  final String completedAt;
  final String? dueDate;
  final String? resolutionNotes;

  factory OwnCompletedAssignment.fromJson(Object? value) {
    final row = RpcJson.object(value);
    const allowed = {'assignment_id', 'assigned_at', 'completed_at',
      'due_date', 'resolution_notes'};
    if (row.keys.any((key) => !allowed.contains(key))) {
      throw const FormatException('Unexpected assignment history fields');
    }
    return OwnCompletedAssignment._(
      assignmentId: RpcJson.uuid(RpcJson.text(row, 'assignment_id')),
      assignedAt: RpcJson.timestamp(RpcJson.text(row, 'assigned_at')),
      completedAt: RpcJson.timestamp(RpcJson.text(row, 'completed_at')),
      dueDate: RpcJson.optionalDate(row, 'due_date'),
      resolutionNotes: RpcJson.optionalText(row, 'resolution_notes'),
    );
  }
}
