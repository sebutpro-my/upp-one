// UPP ONE — Module 3.5D-2B-1. Offline RPC contract regression tests.
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_history_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_result_models.dart';
import 'package:upp_one/modules/correspondence/repositories/correspondence_history_repository.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';

const _identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const _id = '10000000-0000-4000-8000-000000000001';
const _other = '10000000-0000-4000-8000-000000000002';
const _stamp = '2026-12-01T01:00:00.123456Z';

SupabaseCorrespondenceRepository _repo(CorrespondenceRpcRunner run, {
  AccessSessionIdentity? Function()? identity,
  Duration timeout = const Duration(seconds: 1),
}) => SupabaseCorrespondenceRepository.withDependencies(
  isServiceReady: () => true,
  isRecoveryRestricted: () => false,
  identityProvider: identity ?? () => _identity,
  runRpc: run,
  timeout: timeout,
);

CorrespondenceRequest _sign() => CorrespondenceRequest.sign(
  id: _id, expectedVersion: 2, instruction: 'Disahkan',
);

JsonMap _event({String id = _other}) => {
  'id': id, 'old_status': 'awaiting_signature', 'new_status': 'signed',
  'record_version': 3, 'created_at': _stamp,
};

JsonMap _page(List<JsonMap> items, {bool more = false, JsonMap? cursor}) => {
  'items': items, 'has_more': more, 'next_cursor': cursor,
};

Matcher _error(CorrespondenceError value) => isA<CorrespondenceException>()
    .having((e) => e.error, 'error', value);

void main() {
  test('EW01 sign and register wire contract', () {
    expect(_sign().rpcName, 'sign_correspondence');
    expect(_sign().params, {'p_id': _id, 'p_expected_version': 2,
      'p_instruction': 'Disahkan'});
    final request = CorrespondenceRequest.registerSigned(id: _id,
      expectedVersion: 3, registrationNumber: ' SK/001 ');
    expect(request.rpcName, 'register_signed_correspondence');
    expect(request.params, {'p_id': _id, 'p_expected_version': 3,
      'p_registration_number': 'SK/001'});
  });

  test('EW02 dispatch wire contract and optional fields', () {
    final request = CorrespondenceRequest.dispatch(id: _id,
      expectedVersion: 4, method: 'hand_delivery', destination: ' Pejabat ',
      dispatchedAt: _stamp, proofDocumentId: _other);
    expect(request.rpcName, 'dispatch_correspondence');
    expect(request.params, {'p_id': _id, 'p_expected_version': 4,
      'p_method': 'hand_delivery', 'p_destination': 'Pejabat',
      'p_dispatched_at': _stamp, 'p_tracking_reference': null,
      'p_proof_document_id': _other, 'p_notes': null});
  });

  test('EW03 invalid input rejected locally', () {
    expect(() => CorrespondenceRequest.sign(id: _id, expectedVersion: 2,
      instruction: ' '), throwsArgumentError);
    expect(() => CorrespondenceRequest.registerSigned(id: _id,
      expectedVersion: 2, registrationNumber: 'a\nb'), throwsArgumentError);
    expect(() => CorrespondenceRequest.dispatch(id: _id, expectedVersion: 4,
      method: 'invalid', destination: 'Pejabat', dispatchedAt: _stamp),
      throwsArgumentError);
    expect(() => CorrespondenceRequest.statusHistory(id: _id, limit: 101),
      throwsArgumentError);
    expect(() => CorrespondenceRequest.auditHistory(id: 'invalid'),
      throwsFormatException);
  });

  test('EW04 status history pagination preserves timestamp', () async {
    final repo = _repo((name, params) async {
      expect(name, 'list_correspondence_status_history');
      expect(params['p_id'], _id);
      expect(params['p_limit'], 1);
      return _page([_event()], more: true,
        cursor: {'id': _other, 'created_at': _stamp});
    });
    final page = await repo.statusHistory(
      CorrespondenceRequest.statusHistory(id: _id, limit: 1),
      expectedIdentity: _identity);
    expect(page.items.single.newStatus, LetterStatus.signed);
    expect(page.items.single.actorUserId, isNull);
    expect(page.nextCursor!.createdAt, _stamp);
    final next = CorrespondenceRequest.statusHistory(id: _id,
      cursor: page.nextCursor);
    expect(next.params['p_before_created_at'], _stamp);
    expect(next.params['p_before_id'], _other);
  });

  test('EW05 filtered audit model and separate interface', () async {
    final CorrespondenceHistoryRepository repo = _repo((name, params) async {
      expect(name, 'list_correspondence_audit_history');
      expect(params['p_id'], _id);
      return _page([{'id': _other, 'entity_table': 'correspondence_dispatches',
        'operation': 'INSERT', 'actor_user_id': _identity.userId,
        'created_at': _stamp}]);
    });
    final page = await repo.auditHistory(
      CorrespondenceRequest.auditHistory(id: _id), expectedIdentity: _identity);
    expect(page.items.single.entityTable, 'correspondence_dispatches');
    expect(page.items.single.operation, 'INSERT');
    expect(page.items.single.actorUserId, _identity.userId);
  });

  test('EW06 invalid history and cursor rejected', () async {
    final repo = _repo((_, _) async => _page([_event()], more: true,
      cursor: {'id': _id, 'created_at': _stamp}));
    await expectLater(repo.statusHistory(
      CorrespondenceRequest.statusHistory(id: _id, limit: 1),
      expectedIdentity: _identity), throwsA(_error(CorrespondenceError.invalidData)));
    expect(() => CorrespondenceAuditEvent.fromJson({'id': _other,
      'entity_table': 'correspondence_documents', 'operation': 'INSERT',
      'created_at': _stamp}), throwsFormatException);
    expect(() => CorrespondenceStatusEvent.fromJson({..._event(),
      'old_status': 'signed'}), throwsFormatException);
  });

  test('EW07 RPC allowlists isolate read and write methods', () async {
    var calls = 0;
    final repo = _repo((_, _) async { calls++; return null; });
    await expectLater(repo.statusHistory(_sign(), expectedIdentity: _identity),
      throwsA(_error(CorrespondenceError.invalidInput)));
    await expectLater(repo.mutate(CorrespondenceRequest.auditHistory(id: _id),
      expectedIdentity: _identity), throwsA(_error(CorrespondenceError.invalidInput)));
    expect(calls, 0);
  });

  test('EW08 all three write RPCs accept valid versioned result', () async {
    final requests = [_sign(), CorrespondenceRequest.registerSigned(id: _id,
      expectedVersion: 2, registrationNumber: 'SK/1'),
      CorrespondenceRequest.dispatch(id: _id, expectedVersion: 2,
        method: 'post', destination: 'Pejabat', dispatchedAt: _stamp)];
    for (final request in requests) {
      final repo = _repo((name, params) async {
        expect(name, request.rpcName);
        expect(params, request.params);
        return {'id': _id, 'version': 3, 'status': 'updated'};
      });
      final result = await repo.mutate(request, expectedIdentity: _identity);
      expect(result.status, CorrespondenceMutationStatus.updated);
      expect(result.version, 3);
    }
  });

  test('EW09 conflict and malformed version/identity', () async {
    final conflict = _repo((_, _) async => {'id': _id, 'version': 3,
      'status': 'conflict'});
    expect((await conflict.mutate(_sign(), expectedIdentity: _identity)).isConflict,
      isTrue);
    for (final response in [
      {'id': _other, 'version': 3, 'status': 'updated'},
      {'id': _id, 'version': 4, 'status': 'updated'},
      {'id': _id, 'version': 2, 'status': 'conflict'},
    ]) {
      final repo = _repo((_, _) async => response);
      await expectLater(repo.mutate(_sign(), expectedIdentity: _identity),
        throwsA(_error(CorrespondenceError.outcomeUnknown)));
    }
  });

  test('EW10 closed backend gate maps to access denied', () async {
    final repo = _repo((_, _) async => throw const PostgrestException(
      message: 'Outgoing workflow disabled', code: '42501'));
    await expectLater(repo.mutate(_sign(), expectedIdentity: _identity),
      throwsA(_error(CorrespondenceError.accessDenied)));
  });

  test('EW11 session changes discard history responses', () async {
    AccessSessionIdentity? current = _identity;
    final repo = _repo((_, _) async { current = null; return _page([_event()]); },
      identity: () => current);
    await expectLater(repo.statusHistory(CorrespondenceRequest.statusHistory(id: _id),
      expectedIdentity: _identity), throwsA(_error(CorrespondenceError.sessionChanged)));
  });

  test('EW12 unknown outcome never causes automatic retry', () async {
    var calls = 0;
    final repo = _repo((_, _) async {
      calls++;
      throw StateError('Synthetic transport failure');
    });
    await expectLater(repo.mutate(_sign(), expectedIdentity: _identity),
      throwsA(_error(CorrespondenceError.outcomeUnknown)));
    expect(calls, 1);
  });
}
