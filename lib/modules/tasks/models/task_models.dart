// UPP ONE — Fasa 4. Task RPC models, form draft and safe error vocabulary.
import '../../correspondence/models/correspondence_models.dart';

enum TaskStatus {
  assigned('assigned', 'Belum mula'),
  inProgress('in_progress', 'Dalam tindakan'),
  submitted('submitted', 'Menunggu pengesahan'),
  returned('returned', 'Dikembalikan'),
  completed('completed', 'Selesai'),
  cancelled('cancelled', 'Dibatalkan');

  final String code;
  final String label;
  const TaskStatus(this.code, this.label);

  static TaskStatus fromCode(Object? value) {
    for (final item in values) {
      if (item.code == value) return item;
    }
    throw const FormatException('Invalid task status');
  }
}

enum TaskPriority {
  normal('normal', 'Biasa'),
  urgent('urgent', 'Segera'),
  critical('critical', 'Kritikal');

  final String code;
  final String label;
  const TaskPriority(this.code, this.label);

  static TaskPriority fromCode(Object? value) {
    for (final item in values) {
      if (item.code == value) return item;
    }
    throw const FormatException('Invalid task priority');
  }
}

/// Actions are calculated by the server for the current user and record.
enum TaskAction {
  progress, submit, approve, returnTask, edit, reassign, note, cancel;

  static TaskAction? fromCode(Object? value) => switch (value) {
    'progress' => TaskAction.progress,
    'submit' => TaskAction.submit,
    'approve' => TaskAction.approve,
    'return' => TaskAction.returnTask,
    'edit' => TaskAction.edit,
    'reassign' => TaskAction.reassign,
    'note' => TaskAction.note,
    'cancel' => TaskAction.cancel,
    _ => null,
  };
}

/// One list filter covers scope, status and lateness.
enum TaskFilter {
  active('Semua yang aktif', scope: 'open'),
  overdue('Lewat', scope: 'open', overdueOnly: true),
  assigned('Belum mula', status: TaskStatus.assigned),
  inProgress('Dalam tindakan', status: TaskStatus.inProgress),
  submitted('Menunggu pengesahan', status: TaskStatus.submitted),
  returned('Dikembalikan', status: TaskStatus.returned),
  completed('Selesai', status: TaskStatus.completed),
  cancelled('Dibatalkan', status: TaskStatus.cancelled),
  all('Semua rekod');

  final String label;
  final String scope;
  final TaskStatus? status;
  final bool overdueOnly;
  const TaskFilter(this.label,
      {this.scope = 'all', this.status, this.overdueOnly = false});
}

int _count(JsonMap json, String key, {int? maximum}) {
  final value = json[key];
  if (value is! int || value < 0 || (maximum != null && value > maximum)) {
    throw FormatException('Invalid field: $key');
  }
  return value;
}

class TaskRecord {
  final String id;
  final String title;
  final TaskPriority priority;
  final TaskStatus status;
  final int progress;
  final String dueDate;
  final bool isOverdue;
  final String assigneeUserId;
  final String assigneeName;
  final bool isMine;
  final String createdAt;
  final String? closedAt;
  final int version;

  TaskRecord._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        title = RpcJson.text(json, 'title'),
        priority = TaskPriority.fromCode(json['priority']),
        status = TaskStatus.fromCode(json['status']),
        progress = _count(json, 'progress', maximum: 100),
        dueDate = RpcJson.date(RpcJson.text(json, 'due_date')),
        isOverdue = RpcJson.boolean(json, 'is_overdue'),
        assigneeUserId = RpcJson.uuid(RpcJson.text(json, 'assignee_user_id')),
        assigneeName = RpcJson.text(json, 'assignee_name'),
        isMine = RpcJson.boolean(json, 'is_mine'),
        createdAt = RpcJson.timestamp(RpcJson.text(json, 'created_at')),
        closedAt = RpcJson.optionalTimestamp(json, 'closed_at'),
        version = RpcJson.version(json['version']);

  factory TaskRecord.fromJson(Object? value) =>
      TaskRecord._(RpcJson.object(value));
}

class TaskEvent {
  final String id;
  final String event;
  final String actorName;
  final int progress;
  final String? note;
  final String createdAt;

  TaskEvent._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        event = RpcJson.text(json, 'event'),
        actorName = RpcJson.text(json, 'actor_name'),
        progress = _count(json, 'progress', maximum: 100),
        note = RpcJson.optionalText(json, 'note'),
        createdAt = RpcJson.timestamp(RpcJson.text(json, 'created_at'));

  factory TaskEvent.fromJson(Object? value) =>
      TaskEvent._(RpcJson.object(value));

  String get label => switch (event) {
    'created' => 'Tugasan dicipta',
    'updated' => 'Butiran dikemas kini',
    'reassigned' => 'Diserahkan kepada PIC lain',
    'progress' => 'Kemajuan dikemas kini: $progress%',
    'note' => 'Catatan',
    'submitted' => 'Dihantar untuk pengesahan',
    'returned' => 'Dikembalikan kepada PIC',
    'completed' => 'Disahkan selesai',
    'cancelled' => 'Dibatalkan',
    _ => 'Kemas kini',
  };
}

class TaskDetail {
  final TaskRecord record;
  final String? description;
  final String createdByName;
  final Set<TaskAction> actions;
  final List<TaskEvent> events;
  final int eventsTotal;

  TaskDetail._(this.record, this.description, this.createdByName,
      this.actions, this.events, this.eventsTotal);

  factory TaskDetail.fromJson(Object? value) {
    final json = RpcJson.object(value);
    final rawActions = json['actions'];
    if (rawActions is! List) {
      throw const FormatException('Invalid task actions');
    }
    return TaskDetail._(
      TaskRecord._(json),
      RpcJson.optionalText(json, 'description'),
      RpcJson.text(json, 'created_by_name'),
      Set<TaskAction>.unmodifiable(
          rawActions.map(TaskAction.fromCode).whereType<TaskAction>()),
      RpcJson.list(json['events'], TaskEvent.fromJson),
      _count(json, 'events_total'),
    );
  }
}

class TaskSummary {
  final int open;
  final int overdue;
  final int submitted;
  final int completed;

  TaskSummary._(JsonMap json)
      : open = _count(json, 'open'),
        overdue = _count(json, 'overdue'),
        submitted = _count(json, 'submitted'),
        completed = _count(json, 'completed');

  factory TaskSummary.fromJson(Object? value) =>
      TaskSummary._(RpcJson.object(value));
}

class TaskAssignee {
  final String userId;
  final String fullName;
  final String positionLabel;

  TaskAssignee._(JsonMap json)
      : userId = RpcJson.uuid(RpcJson.text(json, 'user_id')),
        fullName = RpcJson.text(json, 'full_name'),
        positionLabel = RpcJson.text(json, 'position_label');

  factory TaskAssignee.fromJson(Object? value) =>
      TaskAssignee._(RpcJson.object(value));
}

class TaskQuery {
  final String search;
  final TaskFilter filter;
  final TaskPriority? priority;

  const TaskQuery({
    this.search = '',
    this.filter = TaskFilter.active,
    this.priority,
  });

  JsonMap toParams({int limit = 20, CorrespondenceCursor? cursor}) => {
    'p_search': search.trim().isEmpty ? null : search.trim(),
    'p_scope': filter.scope,
    'p_status': filter.status?.code,
    'p_priority': priority?.code,
    'p_overdue_only': filter.overdueOnly,
    'p_limit': limit,
    'p_before_created_at': cursor?.createdAt,
    'p_before_id': cursor?.id,
  };
}

String taskTimeLabel(String timestamp) {
  final time = DateTime.parse(timestamp).toUtc().add(const Duration(hours: 8));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.day)}/${two(time.month)}/${time.year} '
      '${two(time.hour)}:${two(time.minute)}';
}

String taskToday([DateTime? now]) => (now ?? DateTime.now())
    .toUtc()
    .add(const Duration(hours: 8))
    .toIso8601String()
    .substring(0, 10);

/// Unsent form input, held in memory by the managed session only.
class TaskDraft {
  final String requestId;
  String title = '';
  String description = '';
  String? assigneeUserId;
  TaskPriority priority = TaskPriority.normal;
  String dueDate = '';

  /// A create request whose result is unknown must be repeated unchanged.
  bool outcomeUnknown = false;

  TaskDraft(String requestId) : requestId = RpcJson.uuid(requestId);

  JsonMap toCreatePayload() => {
    'title': title.trim(),
    'description': description.trim().isEmpty ? null : description.trim(),
    'assignee_user_id': assigneeUserId,
    'priority': priority.code,
    'due_date': dueDate,
  };
}

/// Survives access revalidation; cleared when leaving the module or session.
class TaskModuleNavigation {
  String? openTaskId;
  TaskDraft? draft;
  TaskFilter filter = TaskFilter.active;

  /// Scroll to the list once, after a count card chose the filter.
  bool revealResults = false;

  void clear() {
    filter = TaskFilter.active;
    revealResults = false;
    openTaskId = null;
    draft = null;
  }
}

enum TaskMutationStatus { created, updated, unchanged, conflict }

class TaskMutationResult {
  final TaskMutationStatus status;
  final String id;
  final int version;

  TaskMutationResult._(JsonMap json)
      : status = RpcJson.choice(json['status'], TaskMutationStatus.values),
        id = RpcJson.uuid(RpcJson.text(json, 'id')),
        version = RpcJson.version(json['version']);

  factory TaskMutationResult.fromJson(Object? value) =>
      TaskMutationResult._(RpcJson.object(value));

  bool get isConflict => status == TaskMutationStatus.conflict;
}

enum TaskError {
  serviceUnavailable('Perkhidmatan belum tersedia. Sila cuba semula.'),
  sessionChanged('Sesi anda telah berubah. Sila log masuk semula.'),
  accessDenied('Tindakan ini tidak dibenarkan untuk akaun anda.'),
  invalidInput('Maklumat tidak diterima. Sila semak semula borang.'),
  notFound('Tugasan tidak dijumpai atau tidak lagi boleh diakses.'),
  requestFailed('Maklumat gagal dimuatkan. Sila cuba semula.'),
  outcomeUnknown('Keputusan simpanan tidak dapat dipastikan. '
      'Muat semula dan semak rekod sebelum mencuba lagi.');

  final String message;
  const TaskError(this.message);
}

class TaskException implements Exception {
  final TaskError error;
  const TaskException(this.error);

  // Raw server details are never shown to the user.
  static TaskError? fromSqlState(String? code) => switch (code) {
    '42501' => TaskError.accessDenied,
    '22023' => TaskError.invalidInput,
    'P0002' => TaskError.notFound,
    _ => null,
  };

  @override
  String toString() => 'TaskException(${error.name})';
}
