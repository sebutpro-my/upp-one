// UPP ONE — Fasa 4. Secure RPC transport; no direct table access.
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../correspondence/models/correspondence_models.dart';
import '../models/task_models.dart';

typedef TaskRpcRunner = Future<Object?> Function(String name, JsonMap params);

class TasksRepository {
  final AccessSessionIdentity identity;
  final AccessSessionIdentity? Function() _currentIdentity;
  final bool Function() _isAvailable;
  final TaskRpcRunner _runRpc;
  final Duration _timeout;

  TasksRepository(AccessSessionIdentity identity)
      : this.withDependencies(
          identity: identity,
          currentIdentity: SupabaseAccessProfileService.currentIdentity,
          isAvailable: () => SupabaseService.isInitialized &&
              !SupabaseService.recoverySession.blocksNormalAccess,
          runRpc: (name, params) async =>
              await SupabaseService.client.rpc(name, params: params),
        );

  TasksRepository.withDependencies({
    required AccessSessionIdentity identity,
    required AccessSessionIdentity? Function() currentIdentity,
    required bool Function() isAvailable,
    required TaskRpcRunner runRpc,
    Duration timeout = const Duration(seconds: 15),
  }) : this._(identity, currentIdentity, isAvailable, runRpc, timeout);

  TasksRepository._(this.identity, this._currentIdentity, this._isAvailable,
      this._runRpc, this._timeout);

  // Checked before sending and again before any response is exposed.
  void _checkSession() {
    if (!_isAvailable()) {
      throw const TaskException(TaskError.serviceUnavailable);
    }
    if (!identity.isValid || !identity.matches(_currentIdentity())) {
      throw const TaskException(TaskError.sessionChanged);
    }
  }

  Future<T> _call<T>(String name, JsonMap params, T Function(Object?) parse,
      {bool mutation = false}) async {
    final fallback =
        mutation ? TaskError.outcomeUnknown : TaskError.requestFailed;
    _checkSession();
    Object? data;
    TaskError? failure;
    try {
      data = await _runRpc(name, params).timeout(_timeout);
    } on PostgrestException catch (error) {
      failure = TaskException.fromSqlState(error.code) ?? fallback;
    } catch (_) {
      failure = fallback;
    }
    _checkSession();
    if (failure != null) throw TaskException(failure);
    try {
      return parse(data);
    } on FormatException {
      throw TaskException(fallback);
    }
  }

  Future<CorrespondencePage<TaskRecord>> list(TaskQuery query,
          {CorrespondenceCursor? cursor}) =>
      _call('list_tasks', query.toParams(cursor: cursor), (value) =>
          CorrespondencePage<TaskRecord>.fromJson(value, TaskRecord.fromJson));

  Future<TaskSummary> summary() =>
      _call('get_task_summary', const {}, TaskSummary.fromJson);

  Future<TaskDetail> get(String id) => _call('get_task',
      {'p_id': RpcJson.uuid(id)}, (value) {
        final detail = TaskDetail.fromJson(value);
        _sameRecord(id, detail.record.id);
        return detail;
      });

  Future<List<TaskAssignee>> assignees() => _call('list_task_assignees',
      const {}, (value) => RpcJson.list(value, TaskAssignee.fromJson));

  Future<TaskMutationResult> create(TaskDraft draft) => _call('create_task', {
        'p_request_id': draft.requestId,
        'p_data': draft.toCreatePayload(),
      }, TaskMutationResult.fromJson, mutation: true);

  Future<TaskMutationResult> _change(
          String name, TaskRecord task, JsonMap params) =>
      _call(name, {
        'p_id': task.id,
        'p_expected_version': task.version,
        ...params,
      }, (value) {
        final result = TaskMutationResult.fromJson(value);
        _sameRecord(task.id, result.id);
        return result;
      }, mutation: true);

  Future<TaskMutationResult> update(TaskRecord task, JsonMap data) =>
      _change('update_task', task, {'p_data': data});

  Future<TaskMutationResult> reassign(
          TaskRecord task, String assigneeUserId, String note) =>
      _change('reassign_task', task, {
        'p_assignee_user_id': RpcJson.uuid(assigneeUserId),
        'p_note': _optional(note),
      });

  Future<TaskMutationResult> progress(
          TaskRecord task, int progress, String note) =>
      _change('update_task_progress', task,
          {'p_progress': progress, 'p_note': _optional(note)});

  Future<TaskMutationResult> submit(TaskRecord task, String note) =>
      _change('submit_task', task, {'p_note': note.trim()});

  Future<TaskMutationResult> review(
          TaskRecord task, {required bool approve, required String note}) =>
      _change('review_task', task, {
        'p_decision': approve ? 'approve' : 'return',
        'p_note': _optional(note),
      });

  Future<TaskMutationResult> cancel(TaskRecord task, String note) =>
      _change('cancel_task', task, {'p_note': note.trim()});

  Future<TaskMutationResult> addNote(TaskRecord task, String note) =>
      _change('add_task_note', task, {'p_note': note.trim()});

  static String? _optional(String value) =>
      value.trim().isEmpty ? null : value.trim();

  static void _sameRecord(String expected, String actual) {
    if (expected.toLowerCase() != actual.toLowerCase()) {
      throw const FormatException('Task identity mismatch');
    }
  }
}
