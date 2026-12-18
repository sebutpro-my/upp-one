// UPP ONE — Module 3.5C-3C-1. Offline tests; all RPC data are synthetic.
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_incoming_transaction_controller.dart'
    show correspondenceRegistrationWritesEnabled;
import 'package:upp_one/modules/correspondence/controllers/correspondence_outgoing_transaction_controller.dart';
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
const _other = '10000000-0000-4000-8000-000000000002';
const _stamp = '2026-12-01T01:00:00Z';

OutgoingRegistrationInput _input({
  String reference = ' REF/001 ',
  String date = '2026-12-01',
  String? fileId = _other,
  String subject = ' Surat rekaan ',
}) => OutgoingRegistrationInput(
  subject: subject,
  sender: ' Pengirim ',
  recipient: ' Penerima ',
  referenceNumber: reference,
  letterDate: date,
  fileReferenceId: fileId,
  notes: ' Catatan rekaan ',
);

JsonMap _result({bool replay = false}) => {
  'id': _id, 'version': 1,
  'status': replay ? 'unchanged' : 'created',
  'replayed': replay,
};

JsonMap _record({
  String id = _id, int version = 1, String reference = 'REF/001',
  String? fileId = _other,
}) => {
  'id': id,
  'direction': 'outgoing',
  'registration_number': null,
  'reference_number': reference,
  'file_reference_id': fileId,
  'subject': 'Surat rekaan',
  'sender': 'Pengirim',
  'recipient': 'Penerima',
  'letter_date': '2026-12-01',
  'received_date': null,
  'outgoing_date': null,
  'category': null,
  'priority': 'normal',
  'visibility': 'restricted',
  'status': 'draft',
  'notes': 'Catatan rekaan',
  'created_by': _identity.userId,
  'created_at': _stamp,
  'updated_at': _stamp,
  'version': version,
  'archived_at': null,
};

Future<Object?> _defaultResponse(String name, JsonMap params) async =>
    switch (name) {
      'create_outgoing_correspondence' => _result(),
      'get_correspondence' => _record(),
      'create_file_reference' => _result(),
      _ => throw StateError('Unexpected fixture RPC'),
    };

class _Harness {
  bool access = true;
  bool registrationAllowed = true;
  bool gate = true;
  bool sameSession = true;
  Future<Object?> Function(String, JsonMap) respond = _defaultResponse;
  final calls = <({String name, JsonMap params})>[];
  final _controllers = <CorrespondenceOutgoingTransactionController>[];

  late final recovery = CorrespondenceTransactionRecovery(
    identity: _identity,
    isSameSession: () => sameSession,
    allowsOperation: (name) => access && (switch (name) {
      'create_outgoing_correspondence' => registrationAllowed,
      'create_file_reference' => true,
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

  CorrespondenceOutgoingTransactionController controller({
    bool production = false,
  }) {
    final controller = CorrespondenceOutgoingTransactionController(
      mutation: runtime.liveMutation!,
      repository: repository,
      allowsAccess: () => access,
      allowsRegistration: () => registrationAllowed,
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

void main() {
  late _Harness h;

  setUp(() {
    h = _Harness();
  });
  tearDown(() => h.dispose());

  test('OR01 — default release gate blocks all registration writes', () async {
    final tx = h.controller(production: true);
    expect(correspondenceRegistrationWritesEnabled, isFalse);
    expect(tx.canRegister, isFalse);
    expect(await tx.register(_input()), isFalse);
    expect(await tx.retryCreation(), isFalse);
    expect(h.calls, isEmpty);
  });

  test('OR02 — missing role or access blocks registration', () async {
    final tx = h.controller();
    h.registrationAllowed = false;
    expect(await tx.register(_input()), isFalse);
    h.registrationAllowed = true;
    h.access = false;
    expect(await tx.register(_input()), isFalse);
    expect(h.calls, isEmpty);
  });

  test('OR03 — invalid input is rejected before RPC', () async {
    final tx = h.controller();
    expect(await tx.register(_input(subject: ' ')), isFalse);
    expect(await tx.register(_input(date: 'not-a-date')), isFalse);
    expect(await tx.register(_input(subject: 'X' * 501)), isFalse);
    expect(await tx.register(_input(reference: 'BAD\n')), isFalse);
    expect(await tx.register(_input(fileId: 'bad-id')), isFalse);
    expect(h.calls, isEmpty);
  });

  test('OR04 — correct creation payload and verified acknowledgement', () async {
    final tx = h.controller();
    expect(await tx.register(_input()), isTrue);
    expect(h.calls.single.name, 'create_outgoing_correspondence');
    final params = h.calls.single.params;
    final data = RpcJson.object(params['p_data']);
    expect(data.containsKey('registration_number'), isFalse);
    expect(data['reference_number'], 'REF/001');
    expect(data.containsKey('received_date'), isFalse);
    expect(data['letter_date'], '2026-12-01');
    expect(data['subject'], 'Surat rekaan');
    expect(data['sender'], 'Pengirim');
    expect(data['recipient'], 'Penerima');
    expect(data['notes'], 'Catatan rekaan');
    expect(data['priority'], 'normal');
    expect(data['visibility'], 'restricted');
    expect(data['file_reference_id'], _other);
    expect(params['p_request_id'], isA<String>());
    expect(tx.outgoingPhase, CorrespondenceTransactionPhase.confirmed);
    expect(await tx.register(_input()), isFalse);
    final proof = (await tx.verify())!;
    expect(proof.record.id, _id);
    expect(h.calls.last.name, 'get_correspondence');
    expect(h.calls.last.params['p_id'], _id);
    expect(tx.acknowledgeVerified(proof), isTrue);
    expect(tx.hasPendingTransaction, isFalse);
  });

  test('OR05 — record mismatch preserves the transaction', () async {
    final tx = h.controller();
    expect(await tx.register(_input()), isTrue);
    h.respond = (_, _) async => _record(id: _other);
    expect(await tx.verify(), isNull);
    h.respond = (_, _) async => _record(reference: 'OTHER/001');
    expect(await tx.verify(), isNull);
    h.respond = (_, _) async => _record(fileId: null);
    expect(await tx.verify(), isNull);
    h.respond = (_, _) async => _record(version: 0);
    expect(await tx.verify(), isNull);
    expect(tx.outgoingPhase, CorrespondenceTransactionPhase.confirmed);
    expect(tx.hasPendingTransaction, isTrue);
  });

  test('OR06 — unknown outcome requires exact explicit replay', () async {
    final tx = h.controller();
    h.respond = (_, _) async => throw StateError('Lost response');
    await tx.register(_input());
    expect(tx.outgoingPhase, CorrespondenceTransactionPhase.outcomeUnknown);
    expect(await tx.verify(), isNull);
    expect(await tx.register(_input()), isFalse);
    h.gate = false;
    expect(await tx.retryCreation(), isFalse);
    h.gate = true;
    h.respond = (_, _) async => _result(replay: true);
    expect(await tx.retryCreation(), isTrue);
    expect(h.calls.length, 2);
    expect(h.calls[0].params, h.calls[1].params);
    expect(tx.outgoingPhase, CorrespondenceTransactionPhase.confirmed);
  });

  test('OR07 — definitive rejection requires explicit acknowledgement', () async {
    final tx = h.controller();
    h.respond = (_, _) async => throw const PostgrestException(
      message: 'Synthetic duplicate', code: '23505',
    );
    await tx.register(_input());
    expect(tx.outgoingPhase, CorrespondenceTransactionPhase.rejected);
    expect(await tx.retryCreation(), isFalse);
    expect(await tx.register(_input()), isFalse);
    expect(tx.acknowledgeRejected(), isTrue);
    expect(tx.hasPendingTransaction, isFalse);
  });

  test('OR08 — another feature slot is not exposed or cleared', () async {
    final tx = h.controller();
    await h.runtime.liveMutation!.submit(CorrespondenceRequest.createFile(
      requestId: CorrespondenceTransactionRecovery.newRequestId(),
      fileNumber: 'UJIAN/F01', title: 'Fail rekaan',
    ));
    expect(tx.hasPendingTransaction, isTrue);
    expect(tx.outgoingPhase, isNull);
    expect(await tx.register(_input()), isFalse);
    expect(await tx.retryCreation(), isFalse);
    expect(await tx.verify(), isNull);
    expect(tx.acknowledgeRejected(), isFalse);
    expect(h.runtime.liveMutation!.fileTransaction, isNotNull);
  });

  test('OR09 — session or permission loss hides verification', () async {
    final tx = h.controller();
    await tx.register(_input());
    final proof = (await tx.verify())!;
    h.registrationAllowed = false;
    expect(tx.outgoingPhase, isNull);
    expect(tx.acknowledgeVerified(proof), isFalse);
    h.registrationAllowed = true;
    h.sameSession = false;
    expect(tx.outgoingPhase, isNull);
    expect(await tx.verify(), isNull);
    expect(tx.acknowledgeVerified(proof), isFalse);
  });
}
