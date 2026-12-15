import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_result_models.dart';
import 'package:upp_one/modules/correspondence/repositories/correspondence_simulated_list.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';

void main() {
  const identity = AccessSessionIdentity(userId: 'test-user', sessionId: 'test-session');
  AccessSessionIdentity? current;
  late bool allowed;
  late CorrespondenceReadScope scope;
  late CorrespondenceListController list;

  setUp(() {
    current = identity;
    allowed = true;
    scope = CorrespondenceReadScope(identity: identity,
      currentIdentity: () => current, allowsAccess: () => allowed);
    list = createSimulatedListController(scope);
  });
  tearDown(() => list.dispose());

  test('all 36 records are unique and marked as simulation', () async {
    await list.search((cursor) => CorrespondenceRequest.list(limit: 100, cursor: cursor));
    expect(list.phase, CorrespondenceReadPhase.ready);
    expect(list.items.length, 36);
    expect(list.items.map((r) => r.id).toSet().length, 36);
    expect(list.items.every((r) => r.subject.startsWith('[SIMULASI]') &&
        (r.registrationNumber ?? '').startsWith('SIM-')), isTrue);
    expect(list.hasMore, isFalse);
  });
  for (final direction in LetterDirection.values) {
    test('direction ${direction.name} returns 18 matching records', () async {
      await list.search((cursor) => CorrespondenceRequest.list(direction: direction, cursor: cursor));
      expect(list.items.length, 18);
      expect(list.items.every((r) => r.direction == direction), isTrue);
      expect(list.hasMore, isFalse);
    });
  }
  for (final priority in LetterPriority.values) {
    test('priority ${priority.name} returns 12 matching records', () async {
      await list.search((cursor) => CorrespondenceRequest.list(priority: priority, cursor: cursor));
      expect(list.items.length, 12);
      expect(list.items.every((r) => r.priority == priority), isTrue);
    });
  }
  for (final status in LetterStatus.values) {
    test('status ${status.name} returns three matching records', () async {
      await list.search((cursor) => CorrespondenceRequest.list(status: status, cursor: cursor));
      expect(list.items.length, 3);
      expect(list.items.every((r) => r.status == status), isTrue);
    });
  }
  test('search by registration number is case insensitive', () async {
    await list.search((cursor) => CorrespondenceRequest.list(search: 'sim-036', cursor: cursor));
    expect(list.items.single.registrationNumber, 'SIM-036');
  });
  test('search by reference number', () async {
    await list.search((cursor) => CorrespondenceRequest.list(search: 'SIM/RUJ/36', cursor: cursor));
    expect(list.items.single.registrationNumber, 'SIM-036');
  });
  test('search by subject', () async {
    await list.search((cursor) => CorrespondenceRequest.list(search: 'pemeriksaan TAPAK', cursor: cursor));
    expect(list.items.length, 6);
    expect(list.items.every((r) => r.subject.contains('Pemeriksaan tapak')), isTrue);
  });
  test('unmatched search returns ready empty state', () async {
    await list.search((cursor) => CorrespondenceRequest.list(search: 'NO-MATCH-999', cursor: cursor));
    expect(list.phase, CorrespondenceReadPhase.ready);
    expect(list.items, isEmpty);
    expect(list.hasMore, isFalse);
  });
  test('my actions returns six synthetic active assignments', () async {
    await list.search((cursor) => CorrespondenceRequest.list(assignedToMe: true, cursor: cursor));
    expect(list.items.length, 6);
    expect(list.items.every((r) => r.direction == LetterDirection.incoming &&
        (r.status == LetterStatus.awaitingAction || r.status == LetterStatus.inProgress)), isTrue);
  });
  test('combined direction status and priority filters', () async {
    await list.search((cursor) => CorrespondenceRequest.list(direction: LetterDirection.incoming,
        status: LetterStatus.completed, priority: LetterPriority.urgent, cursor: cursor));
    expect(list.items.length, 3);
    expect(list.items.every((r) => r.status == LetterStatus.completed &&
        r.priority == LetterPriority.urgent && r.direction == LetterDirection.incoming), isTrue);
  });
  test('pagination 20 plus 16, descending order, no duplicates', () async {
    await list.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    expect(list.items.length, 20);
    expect(list.hasMore, isTrue);
    await list.loadMore();
    expect(list.items.length, 36);
    expect(list.items.map((r) => r.id).toSet().length, 36);
    expect(list.items.first.registrationNumber, 'SIM-036');
    expect(list.items.last.registrationNumber, 'SIM-001');
    expect(list.hasMore, isFalse);
    await list.loadMore();
    expect(list.items.length, 36);
  });
  test('refresh returns first page and retains active filter', () async {
    await list.search((cursor) => CorrespondenceRequest.list(direction: LetterDirection.incoming,
        limit: 10, cursor: cursor));
    await list.loadMore();
    expect(list.items.length, 18);
    await list.refresh();
    expect(list.items.length, 10);
    expect(list.hasMore, isTrue);
    expect(list.items.every((r) => r.direction == LetterDirection.incoming), isTrue);
  });
  test('new search replaces previous pages', () async {
    await list.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    await list.loadMore();
    await list.search((cursor) => CorrespondenceRequest.list(search: 'SIM-001', cursor: cursor));
    expect(list.items.single.registrationNumber, 'SIM-001');
    expect(list.hasMore, isFalse);
  });
  test('access revoked hides records and invalidation is permanent', () async {
    await list.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    allowed = false;
    expect(list.items, isEmpty);
    await list.loadMore();
    allowed = true;
    expect(list.canRead, isFalse);
    expect(list.items, isEmpty);
  });
  test('changed session cannot read records', () async {
    current = const AccessSessionIdentity(userId: 'test-user', sessionId: 'other-session');
    await list.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    expect(list.canRead, isFalse);
    expect(list.items, isEmpty);
  });
  test('unsupported simulation RPC and archive filter rejected locally', () async {
    await expectLater(simulatedCorrespondenceListRpc('get_correspondence', {}), throwsUnsupportedError);
    await expectLater(simulatedCorrespondenceListRpc('list_correspondence',
        {...CorrespondenceRequest.list().params, 'p_archive_filter': 'all'}), throwsUnsupportedError);
  });
  test('pagination failure preserves first page and retry succeeds', () async {
    var fail = true;
    final repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true, isRecoveryRestricted: () => false,
      identityProvider: () => current,
      runRpc: (name, params) async {
        if (fail && params['p_before_id'] != null) {
          throw StateError('Simulated network failure');
        }
        return simulatedCorrespondenceListRpc(name, params);
      },
    );
    final controller = CorrespondenceListController(scope, repository);
    addTearDown(controller.dispose);
    await controller.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    await controller.loadMore();
    expect(controller.phase, CorrespondenceReadPhase.ready);
    expect(controller.items.length, 20);
    expect(controller.error, CorrespondenceError.requestFailed);
    expect(controller.hasMore, isTrue);
    fail = false;
    await controller.loadMore();
    expect(controller.items.length, 36);
    expect(controller.error, isNull);
    expect(controller.hasMore, isFalse);
  });
  test('initial failure and refresh recovery', () async {
    var fail = true;
    final repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true, isRecoveryRestricted: () => false,
      identityProvider: () => current,
      runRpc: (name, params) async {
        if (fail) {
          throw StateError('Simulated network failure');
        }
        return simulatedCorrespondenceListRpc(name, params);
      },
    );
    final controller = CorrespondenceListController(scope, repository);
    addTearDown(controller.dispose);
    await controller.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    expect(controller.phase, CorrespondenceReadPhase.failed);
    expect(controller.items, isEmpty);
    fail = false;
    await controller.refresh();
    expect(controller.phase, CorrespondenceReadPhase.ready);
    expect(controller.items.length, 20);
    expect(controller.error, isNull);
  });
}
