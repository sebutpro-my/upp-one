// UPP ONE — Module 3.5D-2B-1. Sanitized history metadata only.
import 'correspondence_models.dart';

abstract class CorrespondenceHistoryEvent {
  String get id;
  String get createdAt;
}

class CorrespondenceStatusEvent implements CorrespondenceHistoryEvent {
  @override
  final String id;
  final LetterStatus? oldStatus;
  final LetterStatus newStatus;
  final int recordVersion;
  final String? actorUserId;
  @override
  final String createdAt;

  const CorrespondenceStatusEvent._({
    required this.id,
    required this.oldStatus,
    required this.newStatus,
    required this.recordVersion,
    required this.actorUserId,
    required this.createdAt,
  });

  factory CorrespondenceStatusEvent.fromJson(Object? value) {
    final json = RpcJson.object(value);
    final old = json['old_status'] == null ? null :
        RpcJson.choice(json['old_status'], LetterStatus.values);
    final next = RpcJson.choice(json['new_status'], LetterStatus.values);
    if (old == next) {
      throw const FormatException('Invalid status event');
    }
    return CorrespondenceStatusEvent._(
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
      oldStatus: old,
      newStatus: next,
      recordVersion: RpcJson.version(json['record_version']),
      actorUserId: RpcJson.optionalUuid(json, 'actor_user_id'),
      createdAt: RpcJson.timestamp(RpcJson.text(json, 'created_at')),
    );
  }
}

class CorrespondenceAuditEvent implements CorrespondenceHistoryEvent {
  @override
  final String id;
  final String entityTable;
  final String operation;
  final String? actorUserId;
  @override
  final String createdAt;

  const CorrespondenceAuditEvent._({
    required this.id,
    required this.entityTable,
    required this.operation,
    required this.actorUserId,
    required this.createdAt,
  });

  factory CorrespondenceAuditEvent.fromJson(Object? value) {
    final json = RpcJson.object(value);
    const entities = {
      'correspondence', 'correspondence_minutes',
      'correspondence_assignments', 'correspondence_dispatches',
    };
    const operations = {'INSERT', 'UPDATE'};
    final entity = RpcJson.text(json, 'entity_table');
    final operation = RpcJson.text(json, 'operation');
    if (!entities.contains(entity) ||
        !operations.contains(operation)) {
      throw const FormatException('Invalid audit event');
    }
    return CorrespondenceAuditEvent._(
      id: RpcJson.uuid(RpcJson.text(json, 'id')),
      entityTable: entity,
      operation: operation,
      actorUserId: RpcJson.optionalUuid(json, 'actor_user_id'),
      createdAt: RpcJson.timestamp(RpcJson.text(json, 'created_at')),
    );
  }
}
