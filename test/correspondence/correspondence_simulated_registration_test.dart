import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_dashboard_navigation.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/repositories/correspondence_simulated_list.dart';
import 'package:upp_one/modules/correspondence/repositories/correspondence_simulated_registration.dart';

void main() {
  const identity = AccessSessionIdentity(userId: 'test-user', sessionId: 'test-session');
  late SimulatedCorrespondenceRegistration store;
  late CorrespondenceListController list;
  late bool allowed;
  AccessSessionIdentity? current;

  CorrespondenceRequest request({String number = 'SIM-M/2026/001',
      String? key, String subject = 'Ujian pendaftaran',
      LetterPriority priority = LetterPriority.urgent}) =>
    CorrespondenceRequest.registerIncoming(
      requestId: key ?? SimulatedCorrespondenceRegistration.newId(),
      registrationNumber: number, receivedDate: '2026-12-15',
      subject: subject, sender: 'Organisasi simulasi A',
      recipient: 'Unit simulasi B', referenceNumber: 'TEST/NEW/001',
      letterDate: '2026-12-14', category: 'Teknikal', notes: 'Catatan ujian',
      priority: priority,
    );

  Future<JsonMap> save(CorrespondenceRequest r) async => RpcJson.object(
    await store.register(r.rpcName, r.params,
      allowsAccess: () => allowed && identity.matches(current)));

  Matcher errorCode(String code) => isA<PostgrestException>()
      .having((e) => e.code, 'code', code);

  SimulatedCorrespondenceDashboard dashboard() =>
      SimulatedCorrespondenceDashboard.load(additionalRecords: store.snapshot());

  setUp(() {
    store = SimulatedCorrespondenceRegistration();
    allowed = true;
    current = identity;
    list = createSimulatedListController(
      CorrespondenceReadScope(identity: identity, currentIdentity: () => current,
        allowsAccess: () => allowed), additionalRecords: store.snapshot);
  });
  tearDown(() {
    list.dispose();
    store.dispose();
  });

  test('new registration creates exactly one record', () async {
    final result = await save(request());
    expect(result['status'], 'created');
    expect(result['replayed'], isFalse);
    expect(result['version'], 1);
    expect(store.snapshot().single['id'], result['id']);
  });
  test('registered record preserves input and correct initial state', () async {
    await save(request());
    final r = CorrespondenceRecord.fromJson(store.snapshot().single);
    expect(r.registrationNumber, 'SIM-M/2026/001');
    expect(r.referenceNumber, 'TEST/NEW/001');
    expect(r.subject, '[SIMULASI] Ujian pendaftaran');
    expect(r.sender, 'Organisasi simulasi A');
    expect(r.recipient, 'Unit simulasi B');
    expect(r.receivedDate, '2026-12-15');
    expect(r.letterDate, '2026-12-14');
    expect(r.category, 'Teknikal');
    expect(r.notes, 'Catatan ujian');
    expect(r.direction, LetterDirection.incoming);
    expect(r.status, LetterStatus.registered);
    expect(r.priority, LetterPriority.urgent);
    expect(r.visibility, LetterVisibility.restricted);
    expect(r.version, 1);
  });
  test('distinct registrations have distinct IDs', () async {
    await save(request());
    await save(request(number: 'SIM-M/2026/002'));
    expect(store.snapshot().map((r) => r['id']).toSet().length, 2);
  });
  test('duplicate number is rejected', () async {
    await save(request());
    await expectLater(save(request()), throwsA(errorCode('23505')));
    expect(store.snapshot().length, 1);
  });
  test('case insensitive duplicate is rejected', () async {
    await save(request());
    await expectLater(save(request(number: 'sim-m/2026/001')), throwsA(errorCode('23505')));
    expect(store.snapshot().length, 1);
  });
  test('fixture number is reserved', () async {
    await expectLater(save(request(number: 'sim-036')), throwsA(errorCode('23505')));
    expect(store.snapshot(), isEmpty);
  });
  test('same request replay returns existing ID', () async {
    final r = request();
    final first = await save(r);
    final second = await save(r);
    expect(second['id'], first['id']);
    expect(second['status'], 'unchanged');
    expect(second['replayed'], isTrue);
    expect(store.snapshot().length, 1);
  });
  test('same request key with changed payload is rejected', () async {
    final key = SimulatedCorrespondenceRegistration.newId();
    await save(request(key: key));
    await expectLater(save(request(key: key, subject: 'Different')), throwsA(errorCode('22023')));
    expect(store.snapshot().length, 1);
  });
  test('overlapping replay in same isolate creates one record', () async {
    final r = request();
    final results = await Future.wait([save(r), save(r)]);
    expect(results.map((r) => r['id']).toSet().length, 1);
    expect(results.where((r) => r['replayed'] == true).length, 1);
    expect(store.snapshot().length, 1);
  });
  test('revoked access denies registration', () async {
    allowed = false;
    await expectLater(save(request()), throwsA(errorCode('42501')));
    expect(store.snapshot(), isEmpty);
  });
  test('changed session denies registration', () async {
    current = const AccessSessionIdentity(userId: 'test-user', sessionId: 'other');
    await expectLater(save(request()), throwsA(errorCode('42501')));
    expect(store.snapshot(), isEmpty);
  });
  test('access revoked during fixture lookup prevents insertion', () async {
    final pending = save(request());
    allowed = false;
    await expectLater(pending, throwsA(errorCode('42501')));
    expect(store.snapshot(), isEmpty);
  });
  test('unsupported operation rejected locally', () async {
    await expectLater(store.register('submit_correspondence', {},
      allowsAccess: () => true), throwsA(errorCode('22023')));
    expect(store.snapshot(), isEmpty);
  });
  test('outgoing draft creation and replay synchronize dashboard and list', () async {
    final request = CorrespondenceRequest.createOutgoing(
      requestId: SimulatedCorrespondenceRegistration.newId(),
      subject: 'Ujian surat keluar', sender: 'Unit simulasi A',
      recipient: 'Organisasi simulasi B', referenceNumber: 'TEST/OUT/001',
    );
    final first = await save(request);
    final replay = await save(request);
    expect(first['status'], 'created');
    expect(replay['id'], first['id']);
    expect(replay['replayed'], isTrue);
    final record = CorrespondenceRecord.fromJson(store.snapshot().single);
    expect(record.direction, LetterDirection.outgoing);
    expect(record.status, LetterStatus.draft);
    expect(record.registrationNumber, isNull);
    expect(record.referenceNumber, 'TEST/OUT/001');
    expect(dashboard().counts[CorrespondenceDashboardDestination.outgoing], 19);
    expect(dashboard().counts[CorrespondenceDashboardDestination.incoming], 18);
    await list.search((cursor) => CorrespondenceRequest.list(
      direction: LetterDirection.outgoing, search: 'TEST/OUT/001', cursor: cursor));
    expect(list.items.single.id, first['id']);
  });
  test('separate stores isolate records', () async {
    await save(request());
    final other = SimulatedCorrespondenceRegistration();
    addTearDown(other.dispose);
    expect(other.snapshot(), isEmpty);
    expect(store.snapshot().length, 1);
  });
  test('disposed store rejects reads and writes', () async {
    await save(request());
    store.dispose();
    expect(store.snapshot, throwsStateError);
    await expectLater(save(request()), throwsA(errorCode('42501')));
  });
  test('snapshot list and rows are immutable', () async {
    await save(request());
    final snapshot = store.snapshot();
    expect(() => snapshot.clear(), throwsUnsupportedError);
    expect(() => snapshot.single['subject'] = 'Changed', throwsUnsupportedError);
  });
  test('old snapshot does not change after new registration', () async {
    final before = store.snapshot();
    await save(request());
    expect(before, isEmpty);
    expect(store.snapshot().length, 1);
  });
  test('dashboard baseline has expected counts', () {
    expect(dashboard().counts, {
      CorrespondenceDashboardDestination.incoming: 18,
      CorrespondenceDashboardDestination.outgoing: 18,
      CorrespondenceDashboardDestination.myActions: 6,
      CorrespondenceDashboardDestination.completed: 3,
    });
  });
  test('dashboard increments incoming only', () async {
    await save(request());
    expect(dashboard().counts, {
      CorrespondenceDashboardDestination.incoming: 19,
      CorrespondenceDashboardDestination.outgoing: 18,
      CorrespondenceDashboardDestination.myActions: 6,
      CorrespondenceDashboardDestination.completed: 3,
    });
  });
  test('dashboard counts across pagination boundary', () async {
    for (var i = 1; i <= 5; i++) {
      await save(request(number: 'SIM-NEW/$i'));
    }
    expect(dashboard().counts[CorrespondenceDashboardDestination.incoming], 23);
  });
  test('recent records contain new registration and remain limited to five', () async {
    final result = await save(request());
    final recent = dashboard().recent;
    expect(recent.length, 5);
    expect(recent.first.id, result['id']);
    expect(recent.last.registrationNumber, 'SIM-033');
  });
  test('incoming list includes newly registered record', () async {
    final result = await save(request());
    await list.search((cursor) => CorrespondenceRequest.list(
      direction: LetterDirection.incoming, cursor: cursor));
    expect(list.items.length, 19);
    expect(list.items.first.id, result['id']);
  });
  test('search new registration case insensitively', () async {
    await save(request());
    await list.search((cursor) => CorrespondenceRequest.list(search: 'sim-m/2026/001', cursor: cursor));
    expect(list.items.single.registrationNumber, 'SIM-M/2026/001');
  });
  test('search new reference number', () async {
    await save(request());
    await list.search((cursor) => CorrespondenceRequest.list(search: 'TEST/NEW/001', cursor: cursor));
    expect(list.items.single.registrationNumber, 'SIM-M/2026/001');
  });
  test('combined filters include new record', () async {
    await save(request());
    await list.search((cursor) => CorrespondenceRequest.list(
      direction: LetterDirection.incoming, status: LetterStatus.registered,
      priority: LetterPriority.urgent, cursor: cursor));
    expect(list.items.single.registrationNumber, 'SIM-M/2026/001');
  });
  test('new record not included in active assignments', () async {
    await save(request());
    await list.search((cursor) => CorrespondenceRequest.list(assignedToMe: true, cursor: cursor));
    expect(list.items.length, 6);
    expect(list.items.any((r) => r.registrationNumber == 'SIM-M/2026/001'), isFalse);
  });
  test('pagination merges all 37 unique records', () async {
    await save(request());
    await list.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    expect(list.items.length, 20);
    expect(list.hasMore, isTrue);
    await list.loadMore();
    expect(list.items.length, 37);
    expect(list.items.map((r) => r.id).toSet().length, 37);
    expect(list.hasMore, isFalse);
  });
  test('refresh reads a fresh snapshot and preserves filter', () async {
    await list.search((cursor) => CorrespondenceRequest.list(direction: LetterDirection.incoming, cursor: cursor));
    expect(list.items.length, 18);
    await save(request());
    await list.refresh();
    expect(list.items.length, 19);
    expect(list.items.every((r) => r.direction == LetterDirection.incoming), isTrue);
  });
  test('read scope hides registered record after session changes', () async {
    await save(request());
    await list.search((cursor) => CorrespondenceRequest.list(cursor: cursor));
    current = const AccessSessionIdentity(userId: 'other-user', sessionId: 'other-session');
    expect(list.items, isEmpty);
    expect(list.canRead, isFalse);
  });
}
