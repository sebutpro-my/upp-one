import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_mutation_controller.dart';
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
void main() {
  const identity = _Identity('A');
  AccessSessionIdentity? current;
  late bool allowed;
  late int calls;
  late CorrespondenceRpcRunner runner;
  late CorrespondenceListController list;
  late FileReferenceController files;
  late CorrespondenceDetailController detail;
  late CorrespondenceMutationController write;
  setUp(() {
    current = identity;
    allowed = true;
    calls = 0;
    runner = (_, _) async => page(letter());
    final repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true, isRecoveryRestricted: () => false,
      identityProvider: () => current,
      runRpc: (name, params) { calls++; return runner(name, params); },
      timeout: const Duration(seconds: 2),
    );
    final scope = CorrespondenceReadScope(identity: identity,
      currentIdentity: () => current, allowsAccess: () => allowed);
    list = CorrespondenceListController(scope, repository);
    files = FileReferenceController(scope, repository);
    detail = CorrespondenceDetailController(scope, repository);
    write = CorrespondenceMutationController(scope, repository);
  });
  tearDown(() { list.dispose(); files.dispose(); detail.dispose(); write.dispose(); });
  CorrespondenceRequest query(CorrespondenceCursor? cursor) =>
      CorrespondenceRequest.list(search: 'SIM', cursor: cursor);
  final submit = CorrespondenceRequest.submit(id: id, expectedVersion: 1);
  final create = CorrespondenceRequest.createFile(requestId: id, fileNumber: 'SIM', title: 'SIM');
  test('initial state and refresh without search', () async {
    expect(list.phase, CorrespondenceReadPhase.idle);
    await list.refresh(); expect(calls, 0);
  });
  test('search exposes loading then ready', () async {
    final pending = Completer<Object?>(); runner = (_, _) => pending.future;
    final task = list.search(query);
    expect(list.phase, CorrespondenceReadPhase.loading);
    pending.complete(page(letter())); await task;
    expect(list.phase, CorrespondenceReadPhase.ready);
    expect(list.items.single.id, id);
    expect(() => list.items.clear(), throwsUnsupportedError);
  });
  test('refresh repeats search', () async {
    await list.search(query); await list.refresh(); expect(calls, 2);
  });
  test('pagination preserves filter and deduplicates', () async {
    runner = (_, params) async {
      expect(params['p_search'], 'SIM');
      if (calls == 1) {
        return {'items': [letter()], 'has_more': true,
          'next_cursor': {'id': id, 'created_at': stamp}};
      }
      expect(params['p_before_id'], id);
      return {'items': [letter(), {...letter(), 'id': otherId}],
        'has_more': false, 'next_cursor': null};
    };
    await list.search(query); expect(list.hasMore, isTrue);
    await list.loadMore(); expect(list.items.length, 2);
    expect(list.hasMore, isFalse); await list.loadMore(); expect(calls, 2);
  });
  test('old search cannot replace newer results', () async {
    final pending = Completer<Object?>();
    runner = (_, _) => calls == 1 ? pending.future : Future.value(page({...letter(), 'id': otherId}));
    final first = list.search(query); await list.search(query);
    pending.complete(page(letter())); await first;
    expect(list.items.single.id, otherId);
  });
  test('access revoked in flight clears state', () async {
    final pending = Completer<Object?>(); runner = (_, _) => pending.future;
    final task = list.search(query); allowed = false;
    pending.complete(page(letter())); await task;
    expect(list.items, isEmpty); allowed = true; expect(list.canRead, isFalse);
  });
  test('session changed hides existing rows', () async {
    await list.search(query); current = const _Identity('B');
    expect(list.items, isEmpty); expect(list.phase, CorrespondenceReadPhase.idle);
    list.invalidate(); current = identity; expect(list.items, isEmpty);
  });
  test('malformed page becomes controlled failure', () async {
    runner = (_, _) async => 'bad'; await list.search(query);
    expect(list.phase, CorrespondenceReadPhase.failed);
    expect(list.error, CorrespondenceError.invalidData);
  });
  test('dispose discards pending results', () async {
    final pending = Completer<Object?>(); runner = (_, _) => pending.future;
    final task = list.search(query); list.dispose();
    pending.complete(page(letter())); await task; expect(list.items, isEmpty);
  });
  test('file search and invalidation', () async {
    runner = (_, _) async => page(file());
    await files.search((cursor) => CorrespondenceRequest.listFiles(cursor: cursor));
    expect(files.items.single.id, id); files.invalidate(); expect(files.items, isEmpty);
  });
  test('detail and workflow agree', () async {
    runner = (name, _) async => name == 'get_correspondence' ? letter() :
      {'id': id, 'version': 1, 'status': 'awaiting_minutes', 'minutes': [], 'assignments': []};
    await detail.open(id); expect(detail.phase, CorrespondenceReadPhase.ready);
    expect(detail.record?.id, id); expect(detail.workflow?.version, 1);
  });
  test('detail version mismatch fails closed', () async {
    runner = (name, _) async => name == 'get_correspondence' ? letter() :
      {'id': id, 'version': 2, 'status': 'awaiting_minutes', 'minutes': [], 'assignments': []};
    await detail.open(id); expect(detail.phase, CorrespondenceReadPhase.failed);
    expect(detail.error, CorrespondenceError.invalidData); expect(detail.record, isNull);
  });
  test('detail invalidation stops second RPC', () async {
    final pending = Completer<Object?>(); runner = (_, _) => pending.future;
    final task = detail.open(id); detail.invalidate(); pending.complete(letter());
    await task; expect(calls, 1); expect(detail.record, isNull);
  });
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
  for (final request in requests.values.where((r) => !{
    'list_correspondence', 'get_correspondence', 'get_correspondence_workflow',
    'list_file_references', 'list_correspondence_assignees',
  }.contains(r.rpcName))) {
    test('mutation dispatch: ${request.rpcName}', () async {
      runner = (name, params) async {
        expect(name, request.rpcName); expect(params, request.params);
        return {...mutation(status: params.containsKey('p_request_id') ? 'created' : 'updated'),
          if (params.containsKey('p_request_id')) 'replayed': false,
          if (params.containsKey('p_assignment_id')) 'assignment_id': otherId,
          if (params.containsKey('p_assignment_id')) 'assignment_version': 3,};
      };
      expect(await write.submit(request), isTrue);
      expect(write.phase, CorrespondenceMutationPhase.succeeded);
      expect(calls, 1);
    });
  }
  test('read RPC rejected by mutation controller', () async {
    expect(await write.submit(CorrespondenceRequest.list()), isFalse); expect(calls, 0);
  });
  test('double submission blocked', () async {
    final pending = Completer<Object?>(); runner = (_, _) => pending.future;
    final task = write.submit(submit); expect(write.isBusy, isTrue);
    expect(await write.submit(submit), isFalse); expect(calls, 1);
    pending.complete(mutation()); await task;
    expect(write.phase, CorrespondenceMutationPhase.succeeded);
    expect(write.resetCompleted(), isTrue);
  });
  test('conflict blocks writes until reconciliation acknowledged', () async {
    runner = (_, _) async => mutation(status: 'conflict');
    await write.submit(submit); expect(write.phase, CorrespondenceMutationPhase.conflict);
    expect(await write.submit(submit), isFalse); expect(write.resetCompleted(), isFalse);
    expect(write.acknowledgeReconciled(), isTrue); expect(write.phase, CorrespondenceMutationPhase.idle);
  });
  test('unknown creation outcome retries identical request only', () async {
    runner = (name, params) async {
      expect(name, create.rpcName); expect(params, create.params);
      return calls == 1 ? 'bad' : {...mutation(status: 'unchanged'), 'replayed': true};
    };
    await write.submit(create); expect(write.needsReconciliation, isTrue);
    expect(write.canRetryCreation, isTrue); expect(await write.submit(create), isFalse);
    expect(await write.retryCreation(), isTrue); expect(write.result?.isReplay, isTrue);
    expect(calls, 2);
  });
  test('unknown update outcome cannot retry creation', () async {
    runner = (_, _) async => 'bad'; await write.submit(submit);
    expect(write.error, CorrespondenceError.outcomeUnknown);
    expect(await write.retryCreation(), isFalse); expect(write.resetCompleted(), isFalse);
    expect(write.acknowledgeReconciled(), isTrue); expect(calls, 1);
  });
  test('write invalidation discards late result', () async {
    final pending = Completer<Object?>(); runner = (_, _) => pending.future;
    final task = write.submit(submit); write.invalidate(); pending.complete(mutation());
    await task; expect(write.result, isNull); expect(write.canRead, isFalse);
  });
  test('invalid identity blocks reads and writes', () async {
    current = const _Identity('A', isValid: false);
    await list.search(query); expect(await write.submit(submit), isFalse); expect(calls, 0);
  });
}
