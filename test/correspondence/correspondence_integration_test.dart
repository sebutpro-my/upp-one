import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_result_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';

const id = '00000000-0000-4000-8000-000000000001';
const otherId = '00000000-0000-4000-8000-000000000002';
const stamp = '2026-12-15T10:00:00.123456+00:00';

class _Identity implements AccessSessionIdentity {
  final String key;
  @override
  final bool isValid;
  const _Identity(this.key, {this.isValid = true});
  @override
  bool matches(AccessSessionIdentity? other) =>
      other is _Identity && other.isValid && isValid && other.key == key;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

JsonMap letter() => {
  'id': id, 'direction': 'incoming', 'subject': 'SIM letter',
  'priority': 'normal', 'visibility': 'restricted',
  'status': 'awaiting_minutes', 'created_at': stamp,
  'updated_at': stamp, 'version': 1,
};
JsonMap file() => {
  'id': id, 'file_number': 'SIM-01', 'title': 'SIM file',
  'is_active': true, 'created_at': stamp, 'updated_at': stamp, 'version': 1,
};
JsonMap mutation({String status = 'updated'}) => {
  'id': id, 'version': 2, 'status': status,
};
JsonMap page(JsonMap item) => {
  'items': [item], 'has_more': false, 'next_cursor': null,
};
Matcher failsWith(CorrespondenceError error) => throwsA(
  isA<CorrespondenceException>().having((e) => e.error, 'error', error),
);

void main() {
  group('Data models', () {
    test('restricted fields may be absent', () {
      final value = CorrespondenceRecord.fromJson(letter());
      expect(value.status, LetterStatus.awaitingMinutes);
      expect(value.sender, isNull);
      expect(value.createdBy, isNull);
      expect(value.hasDetailAccess, isFalse);
    });
    test('authorized detail fields parse', () {
      final value = CorrespondenceRecord.fromJson({
        ...letter(), 'sender': 'SIM sender', 'created_by': otherId,
      });
      expect(value.sender, 'SIM sender');
      expect(value.hasDetailAccess, isTrue);
    });
    test('missing required field rejected', () {
      final data = letter()..remove('subject');
      expect(() => CorrespondenceRecord.fromJson(data), throwsFormatException);
    });
    test('unknown enum rejected', () {
      expect(() => CorrespondenceRecord.fromJson({...letter(), 'status': 'bad'}),
          throwsFormatException);
    });
    test('UUID and version rejected when invalid', () {
      expect(() => RpcJson.uuid('bad'), throwsFormatException);
      expect(() => RpcJson.version(0), throwsFormatException);
      expect(() => RpcJson.version('1'), throwsFormatException);
    });
    test('calendar date validation', () {
      expect(RpcJson.date('2024-02-29'), '2024-02-29');
      expect(() => RpcJson.date('2026-02-30'), throwsFormatException);
    });
    test('file reference parses', () {
      expect(FileReference.fromJson(file()).fileNumber, 'SIM-01');
    });
    test('workflow parses minute and assignment', () {
      final value = CorrespondenceWorkflow.fromJson({
        'id': id, 'version': 2, 'status': 'in_progress',
        'minutes': [{'id': id, 'instruction': 'SIM', 'created_at': stamp}],
        'assignments': [{'id': otherId, 'minute_id': id,
          'assignee_user_id': otherId, 'instruction': 'SIM',
          'status': 'in_progress', 'version': 1}],
      });
      expect(value.minutes.single.instruction, 'SIM');
      expect(value.assignments.single.status, AssignmentStatus.inProgress);
      expect(value.assignments.single.dueDate, isNull);
    });
    test('assignee parses', () {
      final value = CorrespondenceAssignee.fromJson({'user_id': id,
        'full_name': 'SIM', 'position_code': 'pj', 'position_label': 'SIM PJ'});
      expect(value.positionCode, 'pj');
    });
    test('cursor retains original timestamp', () {
      final value = CorrespondencePage<CorrespondenceRecord>.fromJson({
        'items': [letter()], 'has_more': true,
        'next_cursor': {'id': id, 'created_at': stamp},
      }, CorrespondenceRecord.fromJson);
      expect(value.nextCursor?.createdAt, stamp);
      expect(() => value.items.clear(), throwsUnsupportedError);
    });
    test('inconsistent pagination rejected', () {
      expect(() => CorrespondencePage<CorrespondenceRecord>.fromJson({
        'items': [], 'has_more': true, 'next_cursor': null,
      }, CorrespondenceRecord.fromJson), throwsFormatException);
    });
    test('enum round trips', () {
      for (final status in LetterStatus.values) {
        expect(RpcJson.choice(rpcEnumValue(status), LetterStatus.values), status);
      }
      expect(rpcEnumValue(ReviewDecision.awaitingSignature), 'awaiting_signature');
      expect(rpcEnumValue(AssignmentStatus.inProgress), 'in_progress');
    });
  });
  group('Request contract', () {
    final requests = <String, CorrespondenceRequest>{
      'list_correspondence': CorrespondenceRequest.list(status: LetterStatus.awaitingMinutes),
      'get_correspondence': CorrespondenceRequest.get(id),
      'get_correspondence_workflow': CorrespondenceRequest.workflow(id),
      'list_file_references': CorrespondenceRequest.listFiles(),
      'create_file_reference': CorrespondenceRequest.createFile(requestId: id, fileNumber: 'SIM', title: 'SIM'),
      'register_incoming_correspondence': CorrespondenceRequest.registerIncoming(requestId: id, registrationNumber: 'SIM', receivedDate: '2026-12-15', subject: 'SIM', sender: 'SIM', recipient: 'SIM'),
      'create_outgoing_correspondence': CorrespondenceRequest.createOutgoing(requestId: id, subject: 'SIM', sender: 'SIM', recipient: 'SIM'),
      'update_correspondence': CorrespondenceRequest.update(id: id, expectedVersion: 1, changes: {'notes': null}),
      'update_file_reference': CorrespondenceRequest.updateFile(id: id, expectedVersion: 1, isActive: false),
      'submit_correspondence': CorrespondenceRequest.submit(id: id, expectedVersion: 1),
      'review_correspondence': CorrespondenceRequest.review(id: id, expectedVersion: 1, decision: ReviewDecision.awaitingSignature, instruction: 'SIM'),
      'list_correspondence_assignees': CorrespondenceRequest.listAssignees(),
      'assign_correspondence': CorrespondenceRequest.assign(id: id, expectedVersion: 1, instruction: 'SIM', assigneeIds: [otherId]),
      'revoke_correspondence_assignment': CorrespondenceRequest.revokeAssignment(id: id, expectedVersion: 1, assignmentId: otherId, expectedAssignmentVersion: 2, reason: 'SIM'),
      'update_correspondence_assignment': CorrespondenceRequest.updateAssignment(id: id, expectedVersion: 1, assignmentId: otherId, expectedAssignmentVersion: 2, status: AssignmentStatus.inProgress),
      'complete_correspondence': CorrespondenceRequest.complete(id: id, expectedVersion: 1, instruction: 'SIM'),
    };
    const keys = <String, Set<String>>{
      'list_correspondence': {'p_search','p_direction','p_status','p_priority','p_file_reference_id','p_date_from','p_date_to','p_assigned_to_me','p_archive_filter','p_limit','p_before_created_at','p_before_id'},
      'get_correspondence': {'p_id'}, 'get_correspondence_workflow': {'p_id'},
      'list_file_references': {'p_search','p_active_only','p_limit','p_before_created_at','p_before_id'},
      'create_file_reference': {'p_request_id','p_data'},
      'register_incoming_correspondence': {'p_request_id','p_data'},
      'create_outgoing_correspondence': {'p_request_id','p_data'},
      'update_correspondence': {'p_id','p_expected_version','p_data'},
      'update_file_reference': {'p_id','p_expected_version','p_data'},
      'submit_correspondence': {'p_id','p_expected_version'},
      'review_correspondence': {'p_id','p_expected_version','p_decision','p_instruction'},
      'list_correspondence_assignees': {},
      'assign_correspondence': {'p_id','p_expected_version','p_instruction','p_assignee_ids','p_due_date'},
      'revoke_correspondence_assignment': {'p_id','p_expected_version','p_assignment_id','p_expected_assignment_version','p_reason'},
      'update_correspondence_assignment': {'p_id','p_expected_version','p_assignment_id','p_expected_assignment_version','p_status','p_resolution_notes'},
      'complete_correspondence': {'p_id','p_expected_version','p_instruction'},
    };
    for (final entry in requests.entries) {
      test('RPC parameters: ${entry.key}', () {
        expect(entry.value.rpcName, entry.key);
        expect(entry.value.params.keys.toSet(), keys[entry.key]);
      });
    }
    test('wire values and separate versions', () {
      expect(requests['list_correspondence']?.params['p_status'], 'awaiting_minutes');
      expect(requests['review_correspondence']?.params['p_decision'], 'awaiting_signature');
      final p = requests['update_correspondence_assignment']!.params;
      expect(p['p_status'], 'in_progress');
      expect(p['p_expected_version'], 1);
      expect(p['p_expected_assignment_version'], 2);
    });
    test('false retained, null omitted, explicit clear retained', () {
      expect(requests['update_file_reference']!.params['p_data'], {'is_active': false});
      expect(CorrespondenceRequest.updateFile(id: id, expectedVersion: 1).params['p_data'], isEmpty);
      expect(requests['update_correspondence']!.params['p_data'], {'notes': null});
    });
    test('request and payload immutable', () {
      final request = requests['create_file_reference']!;
      expect(() => request.params.clear(), throwsUnsupportedError);
      expect(() => (request.params['p_data'] as Map).clear(), throwsUnsupportedError);
      expect(request.params['p_request_id'], id);
    });
    test('invalid limit and forbidden update rejected', () {
      expect(() => CorrespondenceRequest.list(limit: 101), throwsArgumentError);
      expect(() => CorrespondenceRequest.update(id: id, expectedVersion: 1,
          changes: {'visibility': 'normal'}), throwsArgumentError);
    });
    test('duplicate PIC rejected', () {
      expect(() => CorrespondenceRequest.assign(id: id, expectedVersion: 1,
          instruction: 'SIM', assigneeIds: [otherId, otherId]), throwsArgumentError);
    });
  });
  group('Result models', () {
    test('conflict and replay distinguished', () {
      expect(CorrespondenceMutationResult.fromJson(mutation(status: 'conflict')).isConflict, isTrue);
      expect(CorrespondenceMutationResult.fromJson({...mutation(status: 'unchanged'), 'replayed': true}).isReplay, isTrue);
    });
    test('invalid replay rejected', () {
      expect(() => CorrespondenceMutationResult.fromJson({...mutation(), 'replayed': true}), throwsFormatException);
    });
    test('SQLSTATE safe mapping', () {
      expect(CorrespondenceException.fromSqlState('42501').error, CorrespondenceError.accessDenied);
      expect(CorrespondenceException.fromSqlState('22023').error, CorrespondenceError.invalidInput);
      expect(CorrespondenceException.fromSqlState('23505').error, CorrespondenceError.duplicate);
      expect(CorrespondenceException.fromSqlState('P0002').error, CorrespondenceError.notFound);
      expect(CorrespondenceException.fromSqlState('other').error, CorrespondenceError.requestFailed);
    });
  });
  group('Mock repository', () {
    const identity = _Identity('A');
    AccessSessionIdentity? current;
    late bool ready;
    late bool recovery;
    late int calls;
    late CorrespondenceRpcRunner runner;
    late SupabaseCorrespondenceRepository repository;
    setUp(() {
      current = identity;
      ready = true;
      recovery = false;
      calls = 0;
      runner = (_, _) async => page(letter());
      repository = SupabaseCorrespondenceRepository.withDependencies(
        isServiceReady: () => ready, isRecoveryRestricted: () => recovery,
        identityProvider: () => current,
        runRpc: (name, params) { calls++; return runner(name, params); },
        timeout: const Duration(milliseconds: 50),
      );
    });
    test('list forwards name and parameters', () async {
      final request = CorrespondenceRequest.list();
      runner = (name, params) async {
        expect(name, request.rpcName); expect(params, request.params);
        return page(letter());
      };
      expect((await repository.list(request, expectedIdentity: identity)).items.single.id, id);
      expect(calls, 1);
    });
    test('get rejects mismatched record', () async {
      runner = (_, _) async => {...letter(), 'id': otherId};
      await expectLater(repository.get(CorrespondenceRequest.get(id), expectedIdentity: identity), failsWith(CorrespondenceError.invalidData));
    });
    test('file list parses', () async {
      runner = (_, _) async => page(file());
      expect((await repository.listFiles(CorrespondenceRequest.listFiles(), expectedIdentity: identity)).items.single.id, id);
    });
    test('workflow parses', () async {
      runner = (_, _) async => {'id': id,'version': 1,'status': 'registered','minutes': [],'assignments': []};
      expect((await repository.workflow(CorrespondenceRequest.workflow(id), expectedIdentity: identity)).id, id);
    });
    test('assignee list parses', () async {
      runner = (_, _) async => [];
      expect(await repository.listAssignees(CorrespondenceRequest.listAssignees(), expectedIdentity: identity), isEmpty);
    });
    test('wrong RPC rejected before transport', () async {
      await expectLater(repository.list(CorrespondenceRequest.get(id), expectedIdentity: identity), failsWith(CorrespondenceError.invalidInput));
      expect(calls, 0);
    });
    test('uninitialized service blocked', () async {
      ready = false;
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.serviceUnavailable));
      expect(calls, 0);
    });
    test('recovery blocked', () async {
      recovery = true;
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.recoveryRestricted));
      expect(calls, 0);
    });
    test('missing or invalid session blocked', () async {
      current = null;
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.unauthenticated));
      current = const _Identity('A', isValid: false);
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.unauthenticated));
      current = identity;
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: const _Identity('A', isValid: false)), failsWith(CorrespondenceError.unauthenticated));
      expect(calls, 0);
    });
    test('session mismatch before request blocked', () async {
      current = const _Identity('B');
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.sessionChanged));
      expect(calls, 0);
    });
    test('in-flight session switch discards response', () async {
      runner = (_, _) async { current = const _Identity('B'); return page(letter()); };
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.sessionChanged));
    });
    test('recovery enabled in flight discards response', () async {
      runner = (_, _) async { recovery = true; return page(letter()); };
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.recoveryRestricted));
    });
    test('malformed read response rejected', () async {
      runner = (_, _) async => 'bad';
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.invalidData));
    });
    test('server denial mapped', () async {
      runner = (_, _) async => throw const PostgrestException(message: 'SIM secret', code: '42501');
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.accessDenied));
    });
    test('read timeout mapped', () async {
      runner = (_, _) => Completer<Object?>().future;
      await expectLater(repository.list(CorrespondenceRequest.list(), expectedIdentity: identity), failsWith(CorrespondenceError.timeout));
      expect(calls, 1);
    });
    test('write timeout unknown, no automatic retry', () async {
      runner = (_, _) => Completer<Object?>().future;
      await expectLater(repository.mutate(CorrespondenceRequest.submit(id: id, expectedVersion: 1), expectedIdentity: identity), failsWith(CorrespondenceError.outcomeUnknown));
      expect(calls, 1);
    });
    test('conflict returned as typed result', () async {
      runner = (_, _) async => mutation(status: 'conflict');
      expect((await repository.mutate(CorrespondenceRequest.submit(id: id, expectedVersion: 1), expectedIdentity: identity)).isConflict, isTrue);
    });
    test('creation retry preserves original request', () async {
      final request = CorrespondenceRequest.createFile(requestId: id, fileNumber: 'SIM', title: 'SIM');
      runner = (name, params) async {
        expect(name, request.rpcName); expect(params, request.params);
        return {...mutation(status: calls == 1 ? 'created' : 'unchanged'), 'replayed': calls > 1};
      };
      expect((await repository.mutate(request, expectedIdentity: identity)).isReplay, isFalse);
      expect((await repository.mutate(request, expectedIdentity: identity)).isReplay, isTrue);
      expect(calls, 2);
    });
    test('malformed mutation response is outcome unknown', () async {
      runner = (_, _) async => 'bad';
      await expectLater(repository.mutate(CorrespondenceRequest.submit(id: id, expectedVersion: 1), expectedIdentity: identity), failsWith(CorrespondenceError.outcomeUnknown));
    });
    test('wrong assignment id rejected', () async {
      runner = (_, _) async => {...mutation(), 'assignment_id': id, 'assignment_version': 2};
      final request = CorrespondenceRequest.revokeAssignment(id: id, expectedVersion: 1, assignmentId: otherId, expectedAssignmentVersion: 1, reason: 'SIM');
      await expectLater(repository.mutate(request, expectedIdentity: identity), failsWith(CorrespondenceError.outcomeUnknown));
    });
  });
}
