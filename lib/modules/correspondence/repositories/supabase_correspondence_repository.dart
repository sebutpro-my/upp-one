// UPP ONE — Module 2.3B-2. Secure RPC transport; no direct table access.
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/services/supabase_service.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../models/correspondence_result_models.dart';
import 'correspondence_repository.dart';

typedef CorrespondenceRpcRunner = Future<Object?> Function(
  String name, JsonMap params,
);

class SupabaseCorrespondenceRepository implements CorrespondenceRepository {
  static const Duration requestTimeout = Duration(seconds: 15);
  static const _creationNames = {
    'create_file_reference',
    'register_incoming_correspondence',
    'create_outgoing_correspondence',
  };
  static const _mutationNames = {
    ..._creationNames,
    'update_correspondence',
    'update_file_reference',
    'submit_correspondence',
    'review_correspondence',
    'assign_correspondence',
    'revoke_correspondence_assignment',
    'update_correspondence_assignment',
    'complete_correspondence',
  };
  static const _assignmentNames = {
    'revoke_correspondence_assignment',
    'update_correspondence_assignment',
  };

  final bool Function() _isServiceReady;
  final bool Function() _isRecoveryRestricted;
  final AccessSessionIdentity? Function() _identityProvider;
  final CorrespondenceRpcRunner _runRpc;
  final Duration _timeout;

  SupabaseCorrespondenceRepository({Duration timeout = requestTimeout})
      : this.withDependencies(
          isServiceReady: () => SupabaseService.isInitialized,
          isRecoveryRestricted: () =>
              SupabaseService.recoverySession.blocksNormalAccess,
          identityProvider: SupabaseAccessProfileService.currentIdentity,
          runRpc: (name, params) async =>
              await SupabaseService.client.rpc(name, params: params),
          timeout: timeout,
        );

  SupabaseCorrespondenceRepository.withDependencies({
    required bool Function() isServiceReady,
    required bool Function() isRecoveryRestricted,
    required AccessSessionIdentity? Function() identityProvider,
    required CorrespondenceRpcRunner runRpc,
    Duration timeout = requestTimeout,
  }) : this._(
          isServiceReady,
          isRecoveryRestricted,
          identityProvider,
          runRpc,
          timeout,
        );

  SupabaseCorrespondenceRepository._(
    this._isServiceReady,
    this._isRecoveryRestricted,
    this._identityProvider,
    this._runRpc,
    this._timeout,
  ) {
    if (_timeout <= Duration.zero) {
      throw ArgumentError('Invalid RPC timeout');
    }
  }

  void _checkSession(AccessSessionIdentity expected, {required bool after}) {
    if (!_isServiceReady()) {
      throw const CorrespondenceException(CorrespondenceError.serviceUnavailable);
    }
    if (_isRecoveryRestricted()) {
      throw const CorrespondenceException(CorrespondenceError.recoveryRestricted);
    }
    final current = _identityProvider();
    if (!expected.isValid || current == null || !current.isValid) {
      throw CorrespondenceException(after
          ? CorrespondenceError.sessionChanged
          : CorrespondenceError.unauthenticated);
    }
    if (!expected.matches(current)) {
      throw const CorrespondenceException(CorrespondenceError.sessionChanged);
    }
  }

  Future<T> _execute<T>(CorrespondenceRequest request, {
    required AccessSessionIdentity expectedIdentity,
    required Set<String> allowedNames,
    required T Function(Object?) parse,
    bool mutation = false,
  }) async {
    if (!allowedNames.contains(request.rpcName)) {
      throw const CorrespondenceException(CorrespondenceError.invalidInput);
    }
    _checkSession(expectedIdentity, after: false);
    Object? data;
    try {
      data = await _runRpc(request.rpcName, request.params).timeout(_timeout);
    } on TimeoutException {
      _checkSession(expectedIdentity, after: true);
      throw CorrespondenceException(mutation
          ? CorrespondenceError.outcomeUnknown : CorrespondenceError.timeout);
    } on PostgrestException catch (error) {
      _checkSession(expectedIdentity, after: true);
      final mapped = CorrespondenceException.fromSqlState(error.code);
      if (mutation && mapped.error == CorrespondenceError.requestFailed) {
        throw const CorrespondenceException(CorrespondenceError.outcomeUnknown);
      }
      throw mapped;
    } catch (_) {
      _checkSession(expectedIdentity, after: true);
      throw CorrespondenceException(mutation
          ? CorrespondenceError.outcomeUnknown : CorrespondenceError.requestFailed);
    }
    _checkSession(expectedIdentity, after: true);
    try {
      return parse(data);
    } on FormatException {
      throw CorrespondenceException(mutation
          ? CorrespondenceError.outcomeUnknown : CorrespondenceError.invalidData);
    }
  }

  @override
  Future<CorrespondencePage<CorrespondenceRecord>> list(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity}) =>
      _execute(request, expectedIdentity: expectedIdentity,
        allowedNames: const {'list_correspondence'},
        parse: (value) => CorrespondencePage<CorrespondenceRecord>.fromJson(
            value, CorrespondenceRecord.fromJson));

  @override
  Future<CorrespondenceRecord> get(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity}) =>
      _execute(request, expectedIdentity: expectedIdentity,
        allowedNames: const {'get_correspondence'}, parse: (value) {
          final result = CorrespondenceRecord.fromJson(value);
          _checkRecordId(request, result.id);
          return result;
        });

  @override
  Future<CorrespondencePage<FileReference>> listFiles(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity}) =>
      _execute(request, expectedIdentity: expectedIdentity,
        allowedNames: const {'list_file_references'},
        parse: (value) => CorrespondencePage<FileReference>.fromJson(
            value, FileReference.fromJson));

  @override
  Future<CorrespondenceWorkflow> workflow(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity}) =>
      _execute(request, expectedIdentity: expectedIdentity,
        allowedNames: const {'get_correspondence_workflow'}, parse: (value) {
          final result = CorrespondenceWorkflow.fromJson(value);
          _checkRecordId(request, result.id);
          return result;
        });

  @override
  Future<List<CorrespondenceAssignee>> listAssignees(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity}) =>
      _execute(request, expectedIdentity: expectedIdentity,
        allowedNames: const {'list_correspondence_assignees'},
        parse: (value) => RpcJson.list(value, CorrespondenceAssignee.fromJson));

  @override
  Future<CorrespondenceMutationResult> mutate(
    CorrespondenceRequest request, {required AccessSessionIdentity expectedIdentity}) =>
      _execute(request, expectedIdentity: expectedIdentity,
        allowedNames: _mutationNames, mutation: true, parse: (value) {
          final result = CorrespondenceMutationResult.fromJson(value);
          final name = request.rpcName;
          if (_creationNames.contains(name)) {
            if (result.replayed == null || result.assignmentId != null ||
                result.assignmentVersion != null) {
              throw const FormatException('Invalid creation result');
            }
          } else {
            _checkRecordId(request, result.id);
            if (result.status == CorrespondenceMutationStatus.created ||
                result.replayed != null) {
              throw const FormatException('Invalid update result');
            }
            if (_assignmentNames.contains(name)) {
              if (result.assignmentVersion == null ||
                  (result.status == CorrespondenceMutationStatus.updated &&
                   result.assignmentId == null)) {
                throw const FormatException('Invalid assignment result');
              }
              if (result.assignmentId != null &&
                  result.assignmentId!.toLowerCase() !=
                  (request.params['p_assignment_id'] as String).toLowerCase()) {
                throw const FormatException('Assignment identity mismatch');
              }
            } else if (result.assignmentId != null || result.assignmentVersion != null) {
              throw const FormatException('Unexpected assignment result');
            }
          }
          return result;
        });

  static void _checkRecordId(CorrespondenceRequest request, String id) {
    final expected = request.params['p_id'];
    if (expected is! String || expected.toLowerCase() != id.toLowerCase()) {
      throw const FormatException('Record identity mismatch');
    }
  }
}
