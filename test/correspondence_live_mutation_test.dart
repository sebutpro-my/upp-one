// UPP ONE — Module 3.5C-1D.
// Offline transaction/recovery integration tests. No Supabase connection.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_live_mutation_controller.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_transaction_recovery.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_result_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';
import 'package:upp_one/modules/correspondence/runtime/correspondence_runtime.dart';

const _identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const _otherIdentity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000003',
);
const _recordId = '10000000-0000-4000-8000-000000000001';
const _requestId = '20000000-0000-4000-8000-000000000001';

CorrespondenceRequest _create() => CorrespondenceRequest.createFile(
  requestId: _requestId,
  fileNumber: 'UJIAN/001',
  title: 'Fail rekaan',
);

CorrespondenceRequest _update() => CorrespondenceRequest.updateFile(
  id: _recordId,
  expectedVersion: 1,
  title: 'Tajuk rekaan baharu',
);

JsonMap _created() => {
  'id': _recordId,
  'version': 1,
  'status': 'created',
  'replayed': false,
};

JsonMap _updated() => {
  'id': _recordId,
  'version': 2,
  'status': 'updated',
};

class _Harness {
  AccessSessionIdentity? currentIdentity = _identity;
  bool access = true;
  bool operationAllowed = true;
  final calls = <({String name, JsonMap params})>[];
  final _runtimes = <CorrespondenceRuntime>[];

  Future<Object?> Function(String, JsonMap) respond =
      (_, _) async => _created();

  late final recovery = CorrespondenceTransactionRecovery(
    identity: _identity,
    isSameSession: () => _identity.matches(currentIdentity),
    allowsOperation: (_) => access && operationAllowed,
  );

  CorrespondenceRuntime runtime({bool withRecovery = true}) {
    final scope = CorrespondenceReadScope(
      identity: _identity,
      currentIdentity: () => currentIdentity,
      allowsAccess: () => access,
    );
    final repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true,
      isRecoveryRestricted: () => false,
      identityProvider: () => currentIdentity,
      runRpc: (name, params) {
        calls.add((name: name, params: params));
        return respond(name, params);
      },
    );
    final runtime = CorrespondenceRuntime.withDependencies(
      scope: scope,
      repository: repository,
      transactionRecovery: withRecovery ? recovery : null,
    );
    _runtimes.add(runtime);
    return runtime;
  }

  CorrespondenceLiveMutationController bridge() => runtime().liveMutation!;

  void dispose() {
    for (final runtime in _runtimes.reversed) {
      runtime.dispose();
    }
    recovery.dispose();
  }
}

void main() {
  late _Harness h;

  setUp(() {
    h = _Harness();
  });

  tearDown(() => h.dispose());

  test('TX01 — missing recovery does not enable a live bridge', () {
    final runtime = h.runtime(withRecovery: false);
    expect(runtime.liveMutation, isNull);
    expect(h.calls, isEmpty);
  });

  test('TX02 — supported creation RPCs return confirmed', () async {
    final bridge = h.bridge();
    final requests = [
      _create(),
      CorrespondenceRequest.registerIncoming(
        requestId: '20000000-0000-4000-8000-000000000002',
        registrationNumber: 'UJIAN-001',
        receivedDate: '2026-12-18',
        subject: 'Surat masuk rekaan',
        sender: 'Pengirim rekaan',
        recipient: 'Penerima rekaan',
      ),
      CorrespondenceRequest.createOutgoing(
        requestId: '20000000-0000-4000-8000-000000000003',
        subject: 'Surat keluar rekaan',
        sender: 'Pengirim rekaan',
        recipient: 'Penerima rekaan',
      ),
    ];
    for (final request in requests) {
      expect(await bridge.submit(request), isTrue);
      expect(bridge.phase, CorrespondenceTransactionPhase.confirmed);
      expect(bridge.result?.status, CorrespondenceMutationStatus.created);
      expect(h.calls.last.name, request.rpcName);
      expect(h.calls.last.params, equals(request.params));
      // Test fixture is the authoritative simulated outcome.
      expect(bridge.acknowledgeReconciled(), isTrue);
    }
    expect(h.calls, hasLength(3));
    expect(bridge.phase, CorrespondenceTransactionPhase.idle);
  });

  test('TX03 — both update RPCs return confirmed', () async {
    h.respond = (_, _) async => _updated();
    final bridge = h.bridge();
    final requests = [
      _update(),
      CorrespondenceRequest.update(
        id: _recordId,
        expectedVersion: 1,
        changes: {'subject': 'Surat rekaan dipinda'},
      ),
    ];
    for (final request in requests) {
      expect(await bridge.submit(request), isTrue);
      expect(bridge.phase, CorrespondenceTransactionPhase.confirmed);
      expect(bridge.result?.version, 2);
      expect(h.calls.last.params['p_expected_version'], 1);
      expect(bridge.acknowledgeReconciled(), isTrue);
    }
    expect(h.calls, hasLength(2));
  });

  test('TX04 — missing permission and unsupported RPC are blocked', () async {
    final bridge = h.bridge();
    h.operationAllowed = false;
    expect(await bridge.submit(_create()), isFalse);
    h.operationAllowed = true;
    expect(await bridge.submit(CorrespondenceRequest.list()), isFalse);
    expect(await bridge.submit(CorrespondenceRequest.submit(
      id: _recordId, expectedVersion: 1,
    )), isFalse);
    expect(h.calls, isEmpty);
    expect(bridge.phase, CorrespondenceTransactionPhase.idle);
  });

  test('TX05 — duplicate in-flight requests blocked across bridges', () async {
    final started = Completer<void>();
    final response = Completer<Object?>();
    h.respond = (_, _) {
      started.complete();
      return response.future;
    };
    final bridge = h.bridge();
    final other = h.bridge();
    final pending = bridge.submit(_create());
    await started.future;
    expect(bridge.isBusy, isTrue);
    expect(other.isBusy, isTrue);
    expect(await bridge.submit(_create()), isFalse);
    expect(await other.submit(_update()), isFalse);
    expect(other.acknowledgeReconciled(), isFalse);
    expect(h.calls, hasLength(1));
    response.complete(_created());
    expect(await pending, isTrue);
    expect(other.phase, CorrespondenceTransactionPhase.confirmed);
    expect(await other.submit(_create()), isFalse);
    expect(h.calls, hasLength(1));
  });

  test('TX06 — conflict requires reconciliation, no retry', () async {
    h.respond = (_, _) async => {
      'id': _recordId,
      'version': 3,
      'status': 'conflict',
    };
    final bridge = h.bridge();
    expect(await bridge.submit(_update()), isTrue);
    expect(bridge.phase, CorrespondenceTransactionPhase.conflict);
    expect(bridge.result?.isConflict, isTrue);
    expect(await bridge.submit(_update()), isFalse);
    expect(await bridge.retryCreation(idempotencyVerified: true), isFalse);
    expect(h.calls, hasLength(1));
    expect(bridge.acknowledgeReconciled(), isTrue);
    expect(bridge.phase, CorrespondenceTransactionPhase.idle);
    expect(bridge.result, isNull);
  });

  test('TX07 — definitive server rejection is not confirmed', () async {
    h.respond = (_, _) async {
      throw const PostgrestException(message: 'Fixture duplicate', code: '23505');
    };
    final bridge = h.bridge();
    expect(await bridge.submit(_create()), isTrue);
    expect(bridge.phase, CorrespondenceTransactionPhase.rejected);
    expect(bridge.result, isNull);
    expect(await bridge.retryCreation(idempotencyVerified: true), isFalse);
    expect(await bridge.submit(_create()), isFalse);
    expect(h.calls, hasLength(1));
  });

  test('TX08 — lost creation response, explicit same-payload replay', () async {
    h.respond = (_, _) async {
      throw StateError('Fixture lost response');
    };
    final bridge = h.bridge();
    final request = _create();
    expect(await bridge.submit(request), isTrue);
    expect(bridge.phase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(bridge.result, isNull);
    expect(await bridge.submit(_create()), isFalse);
    expect(await bridge.retryCreation(idempotencyVerified: false), isFalse);
    expect(h.calls, hasLength(1));

    h.respond = (_, _) async => {
      'id': _recordId,
      'version': 1,
      'status': 'unchanged',
      'replayed': true,
    };
    expect(await bridge.retryCreation(idempotencyVerified: true), isTrue);
    expect(h.calls, hasLength(2));
    expect(h.calls.last.name, h.calls.first.name);
    expect(h.calls.last.params, equals(h.calls.first.params));
    expect(h.calls.last.params['p_request_id'], _requestId);
    expect(bridge.phase, CorrespondenceTransactionPhase.confirmed);
    expect(bridge.result?.isReplay, isTrue);
  });

  test('TX09 — unknown update cannot be automatically replayed', () async {
    h.respond = (_, _) async {
      throw StateError('Fixture lost response');
    };
    final bridge = h.bridge();
    expect(await bridge.submit(_update()), isTrue);
    expect(bridge.phase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(await bridge.retryCreation(idempotencyVerified: true), isFalse);
    expect(await bridge.submit(_update()), isFalse);
    expect(h.calls, hasLength(1));
  });

  test('TX10 — malformed response is unknown, not success', () async {
    h.respond = (_, _) async => {
      'id': _recordId,
      'version': 1,
      'status': 'created',
      // Missing mandatory creation replay flag.
    };
    final bridge = h.bridge();
    expect(await bridge.submit(_create()), isTrue);
    expect(bridge.phase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(bridge.result, isNull);
  });

  test('TX11 — confirmed result persists across feature remount', () async {
    final runtime = h.runtime();
    expect(await runtime.liveMutation!.submit(_create()), isTrue);
    runtime.dispose();
    final restored = h.bridge();
    expect(restored.phase, CorrespondenceTransactionPhase.confirmed);
    expect(restored.result?.id, _recordId);
    expect(await restored.submit(_create()), isFalse);
    expect(h.calls, hasLength(1));
    expect(restored.acknowledgeReconciled(), isTrue);
  });

  test('TX12 — temporary access loss preserves unknown; late reply ignored',
      () async {
    final started = Completer<void>();
    final response = Completer<Object?>();
    h.respond = (_, _) {
      started.complete();
      return response.future;
    };
    final runtime = h.runtime();
    final pending = runtime.liveMutation!.submit(_create());
    await started.future;
    h.access = false;
    expect(runtime.synchronizeAccess(), isFalse);
    expect(runtime.liveMutation!.result, isNull);
    runtime.dispose();
    h.access = true;
    final restored = h.bridge();
    expect(restored.phase, CorrespondenceTransactionPhase.outcomeUnknown);
    response.complete(_created());
    await pending;
    expect(restored.phase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(restored.result, isNull);
    expect(h.calls, hasLength(1));
  });

  test('TX13 — owner clears on session change; stale reply discarded', () async {
    final started = Completer<void>();
    final response = Completer<Object?>();
    h.respond = (_, _) {
      started.complete();
      return response.future;
    };
    final runtime = h.runtime();
    final bridge = runtime.liveMutation!;
    final pending = bridge.submit(_create());
    await started.future;
    h.currentIdentity = _otherIdentity;
    h.recovery.dispose();
    runtime.invalidate();
    response.complete(_created());
    await pending;
    expect(bridge.result, isNull);
    expect(bridge.phase, CorrespondenceTransactionPhase.idle);
    expect(await bridge.submit(_create()), isFalse);
    expect(h.recovery.result(_otherIdentity), isNull);
    expect(h.calls, hasLength(1));
  });

  test('TX14 — revoked operation hides result and blocks replay', () async {
    final bridge = h.bridge();
    expect(await bridge.submit(_create()), isTrue);
    h.operationAllowed = false;
    expect(bridge.result, isNull);
    expect(bridge.acknowledgeReconciled(), isFalse);
    expect(await bridge.retryCreation(idempotencyVerified: true), isFalse);
    expect(await bridge.submit(_create()), isFalse);
    expect(h.calls, hasLength(1));
  });

  test('TX15 — delayed response after permission loss cannot confirm', () async {
    final started = Completer<void>();
    final response = Completer<Object?>();
    h.respond = (_, _) {
      started.complete();
      return response.future;
    };
    final bridge = h.bridge();
    final pending = bridge.submit(_create());
    await started.future;
    h.operationAllowed = false;
    response.complete(_created());
    await pending;
    expect(bridge.result, isNull);
    expect(bridge.phase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(await bridge.retryCreation(idempotencyVerified: true), isFalse);
    expect(h.calls, hasLength(1));
  });
}
