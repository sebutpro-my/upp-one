// UPP ONE — Module 3.5C-2D. Offline file transaction integration tests.
// All repository RPC responses are fixtures; no connection to Supabase.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_file_transaction_controller.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_transaction_recovery.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';
import 'package:upp_one/modules/correspondence/runtime/correspondence_runtime.dart';

const _identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const _id = '10000000-0000-4000-8000-000000000001';
const _otherId = '10000000-0000-4000-8000-000000000002';
const _stamp = '2026-12-01T01:00:00Z';

JsonMap _row({
  String id = _id,
  String number = 'UJIAN/001',
  String title = 'Fail rekaan',
  int version = 1,
  bool active = true,
}) => {
  'id': id,
  'file_number': number,
  'title': title,
  'is_active': active,
  'created_at': _stamp,
  'updated_at': _stamp,
  'version': version,
};

FileReference _original() => FileReference.fromJson(_row());

JsonMap _page(List<JsonMap> rows, {JsonMap? cursor}) => {
  'items': rows,
  'has_more': cursor != null,
  'next_cursor': cursor,
};

JsonMap _created() => {
  'id': _id, 'version': 1, 'status': 'created', 'replayed': false,
};

JsonMap _updated() => {'id': _id, 'version': 2, 'status': 'updated'};

Future<Object?> _defaultResponse(String name, JsonMap _) async {
  return switch (name) {
    'create_file_reference' => _created(),
    'update_file_reference' => _updated(),
    'list_file_references' => _page([_row()]),
    _ => throw StateError('Unexpected fixture RPC'),
  };
}

class _Harness {
  bool access = true;
  bool createAllowed = true;
  bool updateAllowed = true;
  bool gate = true;
  bool sameSession = true;

  Future<Object?> Function(String, JsonMap) respond = _defaultResponse;
  final calls = <({String name, JsonMap params})>[];
  final _controllers = <CorrespondenceFileTransactionController>[];

  late final recovery = CorrespondenceTransactionRecovery(
    identity: _identity,
    isSameSession: () => sameSession,
    allowsOperation: (name) => access && (switch (name) {
      'create_file_reference' => createAllowed,
      'update_file_reference' => updateAllowed,
      'register_incoming_correspondence' => true,
      _ => false,
    }),
  );

  late final repository = SupabaseCorrespondenceRepository.withDependencies(
    isServiceReady: () => true,
    isRecoveryRestricted: () => false,
    identityProvider: () => sameSession ? _identity : null,
    runRpc: (name, params) {
      calls.add((name: name, params: params));
      return respond(name, params);
    },
  );

  late final runtime = CorrespondenceRuntime.withDependencies(
    scope: CorrespondenceReadScope(
      identity: _identity,
      currentIdentity: () => sameSession ? _identity : null,
      allowsAccess: () => access,
    ),
    repository: repository,
    transactionRecovery: recovery,
  );

  CorrespondenceFileTransactionController controller({bool production = false}) {
    final controller = CorrespondenceFileTransactionController(
      mutation: runtime.liveMutation!,
      repository: repository,
      allowsAccess: () => access,
      allowsCreate: () => createAllowed,
      allowsUpdate: () => updateAllowed,
      releaseAllowsWrite: production ? null : () => gate,
    );
    _controllers.add(controller);
    return controller;
  }

  void dispose() {
    for (final controller in _controllers.reversed) {
      controller.dispose();
    }
    runtime.dispose();
    recovery.dispose();
  }
}

Future<bool> _create(CorrespondenceFileTransactionController controller) =>
    controller.create(fileNumber: 'UJIAN/001', title: 'Fail rekaan');

Future<bool> _update(CorrespondenceFileTransactionController controller) =>
    controller.update(original: _original(), title: 'Tajuk baharu', isActive: false);

void main() {
  late _Harness h;

  setUp(() {
    h = _Harness();
  });
  tearDown(() => h.dispose());

  test('FT01 — production release gate blocks both writes', () async {
    expect(correspondenceFileWritesEnabled, isFalse);
    final tx = h.controller(production: true);
    expect(tx.canCreate, isFalse);
    expect(tx.canUpdate, isFalse);
    expect(await _create(tx), isFalse);
    expect(await _update(tx), isFalse);
    expect(await tx.retryCreation(), isFalse);
    expect(h.calls, isEmpty);
  });

  test('FT02 — operation permission and live access are required', () async {
    final tx = h.controller();
    h.createAllowed = false;
    h.updateAllowed = false;
    expect(await _create(tx), isFalse);
    expect(await _update(tx), isFalse);
    h.createAllowed = true;
    h.updateAllowed = true;
    h.access = false;
    expect(await _create(tx), isFalse);
    expect(await _update(tx), isFalse);
    expect(h.calls, isEmpty);
  });

  test('FT03 — invalid input cannot dispatch a write', () async {
    final tx = h.controller();
    expect(await tx.create(fileNumber: ' ', title: 'Test'), isFalse);
    expect(await tx.create(fileNumber: 'X' * 201, title: 'Test'), isFalse);
    expect(await tx.create(fileNumber: 'TEST', title: 'X' * 501), isFalse);
    expect(await tx.create(fileNumber: 'TEST\n', title: 'Test'), isFalse);
    expect(await tx.update(
      original: _original(), title: 'Test\u007f', isActive: true,
    ), isFalse);
    expect(CorrespondenceFileTransactionController.validText('X' * 200, 200), isTrue);
    expect(CorrespondenceFileTransactionController.validText('X' * 500, 500), isTrue);
    expect(h.calls, isEmpty);
  });

  test('FT04 — create request and authorized read before acknowledgement', () async {
    final tx = h.controller();
    expect(await tx.create(fileNumber: ' UJIAN/001 ', title: ' Fail rekaan '), isTrue);
    expect(h.calls.single.name, 'create_file_reference');
    final params = h.calls.single.params;
    expect(params['p_data'], {'file_number': 'UJIAN/001', 'title': 'Fail rekaan'});
    expect(params['p_request_id'], matches(
      RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'),
    ));
    expect(tx.filePhase, CorrespondenceTransactionPhase.confirmed);
    expect(tx.canCreate, isFalse);
    expect(await _create(tx), isFalse);
    final proof = (await tx.verify())!;
    expect(proof.record?.id, _id);
    expect(h.calls.last.name, 'list_file_references');
    expect(h.calls.last.params['p_search'], 'UJIAN/001');
    expect(h.calls.last.params['p_active_only'], isFalse);
    expect(tx.hasPendingTransaction, isTrue);
    expect(tx.acknowledgeVerified(proof), isTrue);
    expect(tx.hasPendingTransaction, isFalse);
  });

  test('FT05 — update uses original ID/version and reads inactive records', () async {
    h.respond = (name, params) async => name == 'update_file_reference'
        ? _updated()
        : _page([_row(title: 'Tajuk baharu', version: 2, active: false)]);
    final tx = h.controller();
    expect(await _update(tx), isTrue);
    final params = h.calls.single.params;
    expect(params['p_id'], _id);
    expect(params['p_expected_version'], 1);
    expect(params['p_data'], {'title': 'Tajuk baharu', 'is_active': false});
    final proof = (await tx.verify())!;
    expect(proof.record?.version, 2);
    expect(proof.record?.isActive, isFalse);
    expect(h.calls.last.params['p_active_only'], isFalse);
    expect(tx.acknowledgeVerified(proof), isTrue);
  });

  test('FT06 — wrong ID or stale version cannot clear confirmation', () async {
    final tx = h.controller();
    expect(await _update(tx), isTrue);
    h.respond = (_, _) async => _page([_row(id: _otherId, version: 2)]);
    expect(await tx.verify(), isNull);
    h.respond = (_, _) async => _page([_row(version: 1)]);
    expect(await tx.verify(), isNull);
    expect(tx.filePhase, CorrespondenceTransactionPhase.confirmed);
    expect(tx.hasPendingTransaction, isTrue);
  });

  test('FT07 — verification follows cursor to matching record', () async {
    final tx = h.controller();
    expect(await _update(tx), isTrue);
    h.respond = (_, params) async {
      if (params['p_before_id'] == null) {
        return _page(
          [_row(id: _otherId, number: 'UJIAN/002')],
          cursor: {'id': _otherId, 'created_at': _stamp},
        );
      }
      return _page([_row(version: 2)]);
    };
    final proof = await tx.verify();
    expect(proof?.record?.id, _id);
    expect(h.calls, hasLength(3));
    expect(h.calls.last.params['p_before_id'], _otherId);
  });

  test('FT08 — conflict must be read and acknowledged explicitly', () async {
    h.respond = (name, _) async => name == 'update_file_reference'
        ? {'id': _id, 'version': 3, 'status': 'conflict'}
        : _page([_row(version: 3)]);
    final tx = h.controller();
    expect(await _update(tx), isTrue);
    expect(tx.filePhase, CorrespondenceTransactionPhase.conflict);
    expect(await _update(tx), isFalse);
    expect(await tx.retryCreation(), isFalse);
    final proof = await tx.verify();
    expect(proof?.phase, CorrespondenceTransactionPhase.conflict);
    expect(proof?.record?.version, 3);
    expect(tx.acknowledgeVerified(proof!), isTrue);
    expect(tx.hasPendingTransaction, isFalse);
  });

  test('FT09 — unknown creation uses original UUID; replay failure stays unknown',
      () async {
    h.respond = (_, _) async {
      throw StateError('Fixture lost response');
    };
    final tx = h.controller();
    expect(await _create(tx), isTrue);
    expect(tx.filePhase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(await tx.verify(), isNull);
    final locked = h.controller(production: true);
    expect(await locked.retryCreation(), isFalse);
    expect(h.calls, hasLength(1));
    h.respond = (_, _) async {
      throw const PostgrestException(message: 'Fixture not found', code: 'P0002');
    };
    expect(await tx.retryCreation(), isTrue);
    expect(tx.filePhase, CorrespondenceTransactionPhase.outcomeUnknown);
    h.respond = (_, _) async => {
      'id': _id, 'version': 1, 'status': 'unchanged', 'replayed': true,
    };
    expect(await tx.retryCreation(), isTrue);
    expect(tx.filePhase, CorrespondenceTransactionPhase.confirmed);
    expect(h.calls, hasLength(3));
    expect(h.calls[1].params, equals(h.calls.first.params));
    expect(h.calls[2].params, equals(h.calls.first.params));
  });

  test('FT10 — unknown update can read current version but cannot replay', () async {
    h.respond = (_, _) async {
      throw StateError('Fixture lost response');
    };
    final tx = h.controller();
    expect(await _update(tx), isTrue);
    expect(await tx.retryCreation(), isFalse);
    h.respond = (_, _) async => _page([_row()]);
    final proof = await tx.verify();
    expect(proof?.phase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(proof?.record?.version, 1);
    expect(tx.hasPendingTransaction, isTrue);
    expect(tx.acknowledgeVerified(proof!), isTrue);
    expect(tx.hasPendingTransaction, isFalse);
  });

  test('FT11 — definitive rejection allows complete empty read acknowledgement',
      () async {
    h.respond = (name, _) async {
      if (name == 'create_file_reference') {
        throw const PostgrestException(message: 'Fixture duplicate', code: '23505');
      }
      return _page([]);
    };
    final tx = h.controller();
    expect(await _create(tx), isTrue);
    expect(tx.filePhase, CorrespondenceTransactionPhase.rejected);
    final proof = (await tx.verify())!;
    expect(proof.record, isNull);
    expect(tx.acknowledgeVerified(proof), isTrue);
    expect(tx.hasPendingTransaction, isFalse);
  });

  test('FT12 — stale and other-controller proofs cannot acknowledge', () async {
    final tx = h.controller();
    expect(await _create(tx), isTrue);
    final first = (await tx.verify())!;
    final other = h.controller();
    expect(other.acknowledgeVerified(first), isFalse);
    final second = (await tx.verify())!;
    expect(tx.acknowledgeVerified(first), isFalse);
    expect(tx.acknowledgeVerified(second), isTrue);
    expect(await _create(tx), isTrue);
    expect(tx.acknowledgeVerified(second), isFalse);
    expect(tx.hasPendingTransaction, isTrue);
  });

  test('FT13 — a non-file transaction cannot be read or cleared by file UI',
      () async {
    h.respond = (_, _) async => _created();
    final tx = h.controller();
    final mutation = h.runtime.liveMutation!;
    expect(await mutation.submit(CorrespondenceRequest.registerIncoming(
      requestId: '20000000-0000-4000-8000-000000000001',
      registrationNumber: 'UJIAN/001',
      receivedDate: '2026-12-18',
      subject: 'Surat rekaan',
      sender: 'Pengirim',
      recipient: 'Penerima',
    )), isTrue);
    expect(tx.hasPendingTransaction, isTrue);
    expect(tx.filePhase, isNull);
    expect(await tx.verify(), isNull);
    expect(await tx.retryCreation(), isFalse);
    expect(await _create(tx), isFalse);
    expect(h.calls, hasLength(1));
  });

  test('FT14 — permission revoked during authoritative read discards proof',
      () async {
    final tx = h.controller();
    expect(await _create(tx), isTrue);
    final started = Completer<void>();
    final response = Completer<Object?>();
    h.respond = (_, _) {
      started.complete();
      return response.future;
    };
    final pending = tx.verify();
    await started.future;
    h.createAllowed = false;
    response.complete(_page([_row()]));
    expect(await pending, isNull);
    expect(tx.filePhase, isNull);
    expect(tx.hasPendingTransaction, isTrue);
  });

  test('FT15 — file page remount does not dispose session recovery', () async {
    final tx = h.controller();
    expect(await _create(tx), isTrue);
    final oldProof = await tx.verify();
    tx.dispose();
    final restored = h.controller();
    expect(restored.filePhase, CorrespondenceTransactionPhase.confirmed);
    expect(restored.acknowledgeVerified(oldProof!), isFalse);
    final proof = await restored.verify();
    expect(restored.acknowledgeVerified(proof!), isTrue);
    expect(restored.hasPendingTransaction, isFalse);
  });

  test('FT16 — repeated cursor stops verification without clearing slot', () async {
    final tx = h.controller();
    expect(await _update(tx), isTrue);
    h.respond = (_, _) async => _page(
      [_row(id: _otherId)],
      cursor: {'id': _otherId, 'created_at': _stamp},
    );
    expect(await tx.verify(), isNull);
    expect(tx.hasPendingTransaction, isTrue);
    expect(h.calls, hasLength(3));
  });
}
