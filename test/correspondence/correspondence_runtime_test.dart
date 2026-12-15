import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_mutation_controller.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';
import 'package:upp_one/modules/correspondence/runtime/correspondence_runtime.dart';

const _id = '00000000-0000-4000-8000-000000000001';
const _stamp = '2026-12-15T10:00:00.123456+00:00';
const _identity = AccessSessionIdentity(userId: 'test-user', sessionId: 'session-a');

JsonMap _letter() => {
  'id': _id, 'direction': 'incoming', 'subject': 'SIM letter',
  'priority': 'normal', 'visibility': 'restricted', 'status': 'awaiting_minutes',
  'created_at': _stamp, 'updated_at': _stamp, 'version': 1,
};
JsonMap _file() => {
  'id': _id, 'file_number': 'SIM-01', 'title': 'SIM file', 'is_active': true,
  'created_at': _stamp, 'updated_at': _stamp, 'version': 1,
};
JsonMap _page(JsonMap item) => {
  'items': [item], 'has_more': false, 'next_cursor': null,
};
JsonMap _mutation() => {'id': _id, 'version': 2, 'status': 'updated'};

void main() {
  AccessSessionIdentity? current;
  late bool allowed;
  late bool recovery;
  late bool policyThrows;
  late int calls;
  late CorrespondenceRpcRunner runner;
  late CorrespondenceReadScope scope;
  late SupabaseCorrespondenceRepository repository;
  late CorrespondenceRuntime runtime;

  CorrespondenceRuntime create() => CorrespondenceRuntime.withDependencies(
    scope: scope, repository: repository,
  );
  CorrespondenceRequest query(CorrespondenceCursor? cursor) =>
      CorrespondenceRequest.list(cursor: cursor);
  final submit = CorrespondenceRequest.submit(id: _id, expectedVersion: 1);

  setUp(() {
    current = _identity;
    allowed = true;
    recovery = false;
    policyThrows = false;
    calls = 0;
    runner = (name, _) async {
      switch (name) {
        case 'list_correspondence': return _page(_letter());
        case 'list_file_references': return _page(_file());
        case 'get_correspondence': return _letter();
        case 'get_correspondence_workflow': return {
          'id': _id, 'version': 1, 'status': 'awaiting_minutes',
          'minutes': [], 'assignments': [],
        };
        case 'submit_correspondence': return _mutation();
        default: throw StateError('Unexpected mock RPC');
      }
    };
    scope = CorrespondenceReadScope(
      identity: _identity,
      currentIdentity: () => current,
      allowsAccess: () {
        if (policyThrows) throw StateError('Mock policy failure');
        return allowed && !recovery;
      },
    );
    repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true,
      isRecoveryRestricted: () => recovery,
      identityProvider: () => current,
      runRpc: (name, params) { calls++; return runner(name, params); },
      timeout: const Duration(seconds: 2),
    );
    runtime = create();
  });
  tearDown(() => runtime.dispose());

  void expectClosed(CorrespondenceRuntime target) {
    expect(target.isAvailable, isFalse);
    expect(target.list.canRead, isFalse);
    expect(target.detail.canRead, isFalse);
    expect(target.files.canRead, isFalse);
    expect(target.mutation.canRead, isFalse);
    expect(target.list.items, isEmpty);
    expect(target.files.items, isEmpty);
    expect(target.detail.record, isNull);
    expect(target.detail.workflow, isNull);
    expect(target.mutation.result, isNull);
    expect(target.mutation.phase, CorrespondenceMutationPhase.idle);
  }

  test('runtime owns four controllers sharing one scope; no startup RPC', () {
    expect(runtime.isAvailable, isTrue);
    expect(runtime.list.scope, same(scope));
    expect(runtime.detail.scope, same(scope));
    expect(runtime.files.scope, same(scope));
    expect(runtime.mutation.scope, same(scope));
    expect(calls, 0);
  });
  test('valid synchronization preserves controller identity', () {
    final list = runtime.list;
    expect(runtime.synchronizeAccess(), isTrue);
    expect(runtime.list, same(list));
    expect(calls, 0);
  });
  test('creation denied without permission', () {
    allowed = false;
    expect(create, throwsStateError);
    expect(calls, 0);
  });
  test('creation denied without identity', () {
    current = null;
    expect(create, throwsStateError);
  });
  test('creation denied with invalid identity', () {
    current = const AccessSessionIdentity(userId: '', sessionId: 'session-a');
    expect(create, throwsStateError);
  });
  test('creation denied with another session', () {
    current = const AccessSessionIdentity(userId: 'test-user', sessionId: 'session-b');
    expect(create, throwsStateError);
  });
  test('creation denied with another user', () {
    current = const AccessSessionIdentity(userId: 'other-user', sessionId: 'session-a');
    expect(create, throwsStateError);
  });
  test('recovery restriction fails closed', () {
    recovery = true;
    expect(create, throwsStateError);
    expect(runtime.synchronizeAccess(), isFalse);
    recovery = false;
    expectClosed(runtime);
  });
  test('policy exception fails closed', () {
    policyThrows = true;
    expect(create, throwsStateError);
    expect(runtime.synchronizeAccess(), isFalse);
    policyThrows = false;
    expectClosed(runtime);
  });
  test('permission revocation clears all four populated controllers', () async {
    await runtime.list.search(query);
    await runtime.files.search((cursor) => CorrespondenceRequest.listFiles(cursor: cursor));
    await runtime.detail.open(_id);
    await runtime.mutation.submit(submit);
    expect(runtime.list.items.single.id, _id);
    expect(runtime.files.items.single.id, _id);
    expect(runtime.detail.record?.id, _id);
    expect(runtime.mutation.result, isNotNull);
    expect(calls, 5);
    allowed = false;
    expect(runtime.synchronizeAccess(), isFalse);
    allowed = true;
    expectClosed(runtime);
  });
  test('session replacement permanently invalidates runtime', () {
    current = const AccessSessionIdentity(userId: 'test-user', sessionId: 'session-b');
    expect(runtime.synchronizeAccess(), isFalse);
    current = _identity;
    expectClosed(runtime);
  });
  test('invalidation notifies each controller once', () {
    final notifications = [0, 0, 0, 0];
    final controllers = [runtime.list, runtime.detail, runtime.files, runtime.mutation];
    for (var i = 0; i < controllers.length; i++) {
      final index = i;
      controllers[i].addListener(() => notifications[index]++);
    }
    runtime.invalidate();
    runtime.invalidate();
    expect(notifications, [1, 1, 1, 1]);
    expectClosed(runtime);
  });
  test('restored permission requires fresh independent runtime', () async {
    runtime.invalidate();
    final fresh = create();
    try {
      expect(fresh.isAvailable, isTrue);
      expect(fresh.list, isNot(same(runtime.list)));
      expect(fresh.detail, isNot(same(runtime.detail)));
      expect(fresh.files, isNot(same(runtime.files)));
      expect(fresh.mutation, isNot(same(runtime.mutation)));
      await fresh.list.search(query);
      expect(fresh.list.items.single.id, _id);
      expectClosed(runtime);
    } finally {
      fresh.dispose();
    }
  });
  test('invalidated runtime blocks every subsequent operation', () async {
    runtime.invalidate();
    await runtime.list.search(query);
    await runtime.files.search((cursor) => CorrespondenceRequest.listFiles(cursor: cursor));
    await runtime.detail.open(_id);
    expect(await runtime.mutation.submit(submit), isFalse);
    expect(calls, 0);
  });
  test('late list response discarded after revocation', () async {
    final pending = Completer<Object?>();
    runner = (_, _) => pending.future;
    final task = runtime.list.search(query);
    expect(calls, 1);
    allowed = false;
    expect(runtime.synchronizeAccess(), isFalse);
    pending.complete(_page(_letter()));
    await task;
    expectClosed(runtime);
  });
  test('late detail response cannot dispatch workflow after invalidation', () async {
    final pending = Completer<Object?>();
    runner = (_, _) => pending.future;
    final task = runtime.detail.open(_id);
    expect(calls, 1);
    runtime.invalidate();
    pending.complete(_letter());
    await task;
    expect(calls, 1);
    expectClosed(runtime);
  });
  test('late mutation response discarded after disposal', () async {
    final pending = Completer<Object?>();
    runner = (_, _) => pending.future;
    final task = runtime.mutation.submit(submit);
    expect(calls, 1);
    runtime.dispose();
    pending.complete(_mutation());
    await task;
    expectClosed(runtime);
  });
  test('disposal is idempotent and blocks future RPCs', () async {
    runtime.dispose();
    runtime.dispose();
    expect(runtime.synchronizeAccess(), isFalse);
    await runtime.list.search(query);
    expect(await runtime.mutation.submit(submit), isFalse);
    expect(calls, 0);
    expectClosed(runtime);
  });
}
