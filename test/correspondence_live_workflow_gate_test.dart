// UPP ONE — 3.5D-3/4/5. Offline release and transport regression only.
import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_live_mutation_controller.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_mutation_controller.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_transaction_recovery.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';

const _identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const _id = '00000000-0000-4000-8000-000000000003';

void main() {
  late CorrespondenceReadScope scope;
  late CorrespondenceTransactionRecovery recovery;
  late SupabaseCorrespondenceRepository repository;
  late List<String> calls;
  late List<CorrespondenceRequest> requests;

  setUp(() {
    calls = [];
    scope = CorrespondenceReadScope(
      identity: _identity, currentIdentity: () => _identity,
      allowsAccess: () => true,
    );
    recovery = CorrespondenceTransactionRecovery(
      identity: _identity, isSameSession: () => true, allowsOperation: (_) => true,
    );
    repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true, isRecoveryRestricted: () => false,
      identityProvider: () => _identity,
      runRpc: (name, params) async {
        calls.add(name);
        return {'status': 'updated', 'id': _id, 'version': 2};
      },
    );
    requests = [
      CorrespondenceRequest.submit(id: _id, expectedVersion: 1),
      CorrespondenceRequest.sign(id: _id, expectedVersion: 1, instruction: 'Sah'),
      CorrespondenceRequest.registerSigned(
        id: _id, expectedVersion: 1, registrationNumber: 'UJIAN/001',
      ),
      CorrespondenceRequest.dispatch(
        id: _id, expectedVersion: 1, method: 'email',
        destination: 'Ujian', dispatchedAt: '2026-12-01T00:00:00Z',
      ),
    ];
  });

  tearDown(() => recovery.dispose());

  test('WG01: release OFF blocks workflow and generic bridge, even with full access', () async {
    final bridge = CorrespondenceLiveMutationController(scope, repository, recovery);
    addTearDown(bridge.dispose);
    expect(correspondenceWorkflowWritesEnabled, isFalse);
    for (final request in requests) {
      expect(await bridge.submitWorkflow(request), isFalse);
      expect(await bridge.submit(request), isFalse);
      expect(recovery.begin(_identity, request), isNull);
    }
    expect(await bridge.submitWorkflow(CorrespondenceRequest.update(
      id: _id, expectedVersion: 1, changes: {'subject': 'Ujian'},
    )), isFalse);
    expect(await bridge.retryCreation(idempotencyVerified: true), isFalse);
    expect(calls, isEmpty);
    expect(bridge.phase, CorrespondenceTransactionPhase.idle);
  });

  test('WG02: lower transport accepts new workflow RPCs with synthetic responses only', () async {
    final controller = CorrespondenceMutationController(scope, repository);
    addTearDown(controller.dispose);
    for (final request in requests) {
      expect(await controller.submit(request), isTrue);
      expect(controller.phase, CorrespondenceMutationPhase.succeeded);
      expect(controller.result?.version, 2);
      expect(controller.resetCompleted(), isTrue);
    }
    expect(calls, requests.map((r) => r.rpcName).toList());
  });
}
