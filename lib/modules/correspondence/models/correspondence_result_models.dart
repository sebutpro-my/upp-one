// UPP ONE — Module 2.3B-1. Mutation outcomes and safe error vocabulary.
import 'correspondence_models.dart';

enum CorrespondenceMutationStatus { created, updated, unchanged, conflict }

class CorrespondenceMutationResult {
  final CorrespondenceMutationStatus status;
  final String id;
  final int version;
  final bool? replayed;
  final String? assignmentId;
  final int? assignmentVersion;
  const CorrespondenceMutationResult._({required this.status, required this.id,
    required this.version, this.replayed, this.assignmentId, this.assignmentVersion});
  factory CorrespondenceMutationResult.fromJson(Object? value) {
    final json = RpcJson.object(value);
    final status = RpcJson.choice(json['status'], CorrespondenceMutationStatus.values);
    final replayed = json.containsKey('replayed') ? RpcJson.boolean(json, 'replayed') : null;
    if ((replayed == true && status != CorrespondenceMutationStatus.unchanged) ||
        (replayed == false && status != CorrespondenceMutationStatus.created)) {
      throw const FormatException('Invalid replay result');
    }
    final assignmentId = RpcJson.optionalUuid(json, 'assignment_id');
    final assignmentVersion = json.containsKey('assignment_version')
        ? RpcJson.version(json['assignment_version']) : null;
    if (assignmentId != null && assignmentVersion == null) {
      throw const FormatException('Missing assignment version');
    }
    return CorrespondenceMutationResult._(status: status,
      id: RpcJson.uuid(RpcJson.text(json, 'id')), version: RpcJson.version(json['version']),
      replayed: replayed, assignmentId: assignmentId, assignmentVersion: assignmentVersion);
  }
  bool get isConflict => status == CorrespondenceMutationStatus.conflict;
  bool get isSuccess => !isConflict;
  bool get isReplay => replayed == true;
}

enum CorrespondenceError {
  serviceUnavailable, recoveryRestricted, unauthenticated, sessionChanged,
  accessDenied, invalidInput, duplicate, notFound, invalidData,
  timeout, requestFailed, outcomeUnknown,
}

class CorrespondenceException implements Exception {
  final CorrespondenceError error;
  const CorrespondenceException(this.error);
  // No raw server details, query payloads or identifiers in user-facing errors.
  factory CorrespondenceException.fromSqlState(String? code) {
    return CorrespondenceException(switch (code) {
      '42501' => CorrespondenceError.accessDenied,
      '22023' => CorrespondenceError.invalidInput,
      '23505' => CorrespondenceError.duplicate,
      'P0002' => CorrespondenceError.notFound,
      _ => CorrespondenceError.requestFailed,
    });
  }
  @override
  String toString() => 'CorrespondenceException(${error.name})';
}
