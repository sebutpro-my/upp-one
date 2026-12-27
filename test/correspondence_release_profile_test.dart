import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/config/correspondence_release_config.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_live_mutation_controller.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_file_transaction_controller.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_incoming_transaction_controller.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_transaction_recovery.dart';
import 'package:upp_one/modules/correspondence/pages/correspondence_live_detail_page.dart';

void main() {
  const released = bool.fromEnvironment('UPP_ONE_CORRESPONDENCE_RELEASE');
  const simulationRequested =
      bool.fromEnvironment('UPP_ONE_CORRESPONDENCE_SIMULATION');

  test('All five client gates follow the explicit release build profile', () {
    expect(correspondenceReleaseEnabled, released);
    expect(correspondenceFileWritesEnabled, released);
    expect(correspondenceRegistrationWritesEnabled, released);
    expect(correspondenceWorkflowWritesEnabled, released);
    expect(correspondencePdfAccessEnabled, released);
    expect(correspondencePdfUploadEnabled, released);
  });

  test('Simulation requires explicit development opt-in and no release', () {
    expect(correspondenceSimulationEnabled, simulationRequested && !released);
    if (released) {
      expect(correspondenceSimulationEnabled, isFalse);
    }
  });

  test('Release does not bypass session or operation authorization', () async {
    const identity = AccessSessionIdentity(
      userId: '00000000-0000-4000-8000-000000000001',
      sessionId: '00000000-0000-4000-8000-000000000002',
    );
    const recordId = '00000000-0000-4000-8000-000000000003';
    var sessionValid = false;
    var operationAllowed = false;
    final calls = <String>[];
    final scope = CorrespondenceReadScope(
      identity: identity,
      currentIdentity: () => sessionValid ? identity : null,
      allowsAccess: () => sessionValid,
    );
    final recovery = CorrespondenceTransactionRecovery(
      identity: identity,
      isSameSession: () => sessionValid,
      allowsOperation: (_) => operationAllowed,
    );
    final repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true,
      isRecoveryRestricted: () => false,
      identityProvider: () => identity,
      runRpc: (name, params) async {
        calls.add(name);
        return {'status': 'updated', 'id': recordId, 'version': 2};
      },
    );
    final bridge = CorrespondenceLiveMutationController(
      scope, repository, recovery,
    );
    addTearDown(() {
      bridge.dispose();
      recovery.dispose();
    });

    final request = CorrespondenceRequest.submit(
      id: recordId, expectedVersion: 1,
    );
    expect(await bridge.submitWorkflow(request), isFalse);
    sessionValid = true;
    expect(await bridge.submitWorkflow(request), isFalse);
    expect(calls, isEmpty);
    operationAllowed = true;
    expect(await bridge.submitWorkflow(request), released);
    if (released) {
      expect(calls, ['submit_correspondence']);
    } else {
      expect(calls, isEmpty);
    }
  });
}
