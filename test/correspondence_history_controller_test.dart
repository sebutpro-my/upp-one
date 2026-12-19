// UPP ONE — Module 3.5D-2B-2. Offline detail/history regression.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_read_controllers.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_result_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';
import 'package:upp_one/modules/correspondence/runtime/correspondence_runtime.dart';

const _identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const _a = '10000000-0000-4000-8000-000000000001';
const _b = '10000000-0000-4000-8000-000000000002';
const _event = '20000000-0000-4000-8000-000000000001';
const _event2 = '20000000-0000-4000-8000-000000000002';
const _stamp = '2026-12-01T01:00:00.123456Z';

JsonMap _record(String id) => {
  'id': id, 'direction': 'incoming', 'registration_number': 'SM/001',
  'subject': 'Ujian', 'priority': 'normal', 'visibility': 'restricted',
  'status': 'registered', 'created_at': _stamp, 'updated_at': _stamp,
  'version': 1, 'received_date': '2026-12-01',
};
JsonMap _workflow(String id, {String status = 'registered', int version = 1}) => {
  'id': id, 'version': version, 'status': status,
  'minutes': <Object?>[], 'assignments': <Object?>[],
};
JsonMap _status({String id = _event}) => {
  'id': id, 'old_status': null, 'new_status': 'registered',
  'record_version': 1, 'created_at': _stamp,
  'actor_user_id': _identity.userId,
};
JsonMap _audit() => {
  'id': _event, 'entity_table': 'correspondence', 'operation': 'INSERT',
  'created_at': _stamp, 'actor_user_id': _identity.userId,
};
JsonMap _page(List<JsonMap> items, {bool more = false}) => {
  'items': items, 'has_more': more,
  'next_cursor': more ? {'id': items.last['id'], 'created_at': _stamp} : null,
};

class _Fixture {
  bool access = true;
  bool audit;
  AccessSessionIdentity? identity = _identity;
  late final CorrespondenceRuntime runtime;
  int calls = 0;
  Future<Object?> Function(String, JsonMap)? overrideRpc;

  _Fixture({bool auditAllowed = true}) : audit = auditAllowed {
    final repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true,
      isRecoveryRestricted: () => false,
      identityProvider: () => identity,
      runRpc: (name, params) async {
        calls++;
        final handler = overrideRpc;
        if (handler != null) {
          return handler(name, params);
        }
        return defaultRpc(name, params);
      },
    );
    runtime = CorrespondenceRuntime.withDependencies(
      scope: CorrespondenceReadScope(identity: _identity,
        currentIdentity: () => identity, allowsAccess: () => access),
      repository: repository, allowsAudit: () => audit,
    );
    addTearDown(runtime.dispose);
  }

  Object defaultRpc(String name, JsonMap params) {
    final id = params['p_id'] as String;
    return switch (name) {
      'get_correspondence' => _record(id),
      'get_correspondence_workflow' => _workflow(id),
      'list_correspondence_status_history' => _page([_status()]),
      'list_correspondence_audit_history' => _page([_audit()]),
      _ => throw StateError('Unexpected RPC'),
    };
  }
}

void main() {
  test('DH01 detail and workflow status mismatch rejected', () async {
    final f = _Fixture();
    f.overrideRpc = (name, params) async => name == 'get_correspondence_workflow'
        ? _workflow(_a, status: 'awaiting_minutes') : f.defaultRpc(name, params);
    await f.runtime.detail.open(_a);
    expect(f.runtime.detail.record, isNull);
    expect(f.runtime.detail.error, CorrespondenceError.invalidData);
  });

  test('DH02 history requires ready detail, audit defaults to denied policy', () async {
    final f = _Fixture(auditAllowed: false);
    await f.runtime.statusHistory!.open();
    expect(f.calls, 0);
    await f.runtime.detail.open(_a);
    await f.runtime.auditHistory!.open();
    expect(f.calls, 2);
    expect(f.runtime.auditHistory!.items, isEmpty);
    await f.runtime.statusHistory!.open();
    expect(f.runtime.statusHistory!.items.single.actorUserId, isNull);
  });

  test('DH03 status pagination keeps selected record and exact cursor', () async {
    final f = _Fixture();
    await f.runtime.detail.open(_a);
    // The repository requires a full page when has_more is true.
    // Equal timestamps exercise the UUID tie-breaker and exact cursor.
    final firstPageIds = List<String>.generate(20, (index) {
      final suffix = (21 - index).toString().padLeft(12, '0');
      return '20000000-0000-4000-8000-$suffix';
    });
    final requested = <JsonMap>[];
    f.overrideRpc = (name, params) async {
      requested.add(Map<String, Object?>.from(params));
      if (params['p_before_id'] == null) {
        return _page([
          for (final id in firstPageIds) _status(id: id),
        ], more: true);
      }
      return _page([_status()]);
    };
    final history = f.runtime.statusHistory!;
    await history.open();
    expect(history.phase, CorrespondenceReadPhase.ready);
    expect(history.items.map((e) => e.id), firstPageIds);
    expect(history.hasMore, isTrue);
    await history.loadMore();
    expect(history.phase, CorrespondenceReadPhase.ready);
    expect(history.items.map((e) => e.id), [...firstPageIds, _event]);
    expect(history.hasMore, isFalse);
    expect(requested, hasLength(2));
    expect(requested[0]['p_id'], _a);
    expect(requested[1]['p_id'], _a);
    expect(requested[0]['p_limit'], 20);
    expect(requested[1]['p_limit'], 20);
    expect(requested[0]['p_before_id'], isNull);
    expect(requested[0]['p_before_created_at'], isNull);
    expect(requested[1]['p_before_id'], _event2);
    expect(requested[1]['p_before_created_at'], _stamp);
  });

  test('DH04 record switch discards pending history response', () async {
    final f = _Fixture();
    await f.runtime.detail.open(_a);
    final pending = Completer<Object?>();
    f.overrideRpc = (name, params) async => name == 'list_correspondence_status_history'
        ? pending.future : f.defaultRpc(name, params);
    final history = f.runtime.statusHistory!;
    final first = history.open();
    await f.runtime.detail.open(_b);
    pending.complete(_page([_status()]));
    await first;
    expect(history.items, isEmpty);
    expect(history.phase, CorrespondenceReadPhase.idle);
    f.overrideRpc = null;
    await history.open();
    expect(f.runtime.detail.record!.id, _b);
    expect(history.items, hasLength(1));
  });

  test('DH05 audit denied independently of main detail', () async {
    final f = _Fixture();
    await f.runtime.detail.open(_a);
    f.overrideRpc = (name, params) async {
      if (name == 'list_correspondence_audit_history') {
        throw const PostgrestException(message: 'Denied', code: '42501');
      }
      return f.defaultRpc(name, params);
    };
    await f.runtime.auditHistory!.open();
    expect(f.runtime.auditHistory!.error, CorrespondenceError.accessDenied);
    expect(f.runtime.detail.phase, CorrespondenceReadPhase.ready);
    await f.runtime.statusHistory!.open();
    expect(f.runtime.statusHistory!.items, hasLength(1));
  });

  test('DH06 role downgrade clears audit and privileged status cache', () async {
    final f = _Fixture();
    await f.runtime.detail.open(_a);
    await f.runtime.statusHistory!.open();
    await f.runtime.auditHistory!.open();
    expect(f.runtime.statusHistory!.items.single.actorUserId, _identity.userId);
    expect(f.runtime.auditHistory!.items, hasLength(1));
    f.audit = false;
    expect(f.runtime.auditHistory!.items, isEmpty);
    expect(f.runtime.statusHistory!.items, isEmpty);
    expect(f.runtime.synchronizeAccess(), isTrue);
    await f.runtime.statusHistory!.open();
    expect(f.runtime.statusHistory!.items.single.actorUserId, isNull);
    f.audit = true;
    expect(f.runtime.auditHistory!.items, isEmpty);
  });

  test('DH07 session loss clears cached history and invalidates runtime', () async {
    final f = _Fixture();
    await f.runtime.detail.open(_a);
    await f.runtime.statusHistory!.open();
    await f.runtime.auditHistory!.open();
    f.identity = null;
    expect(f.runtime.statusHistory!.items, isEmpty);
    expect(f.runtime.synchronizeAccess(), isFalse);
    f.identity = _identity;
    expect(f.runtime.isAvailable, isFalse);
    expect(f.runtime.auditHistory!.items, isEmpty);
  });

  test('DH08 detail reload clears both histories even for same letter', () async {
    final f = _Fixture();
    await f.runtime.detail.open(_a);
    await f.runtime.statusHistory!.open();
    await f.runtime.auditHistory!.open();
    await f.runtime.detail.open(_a);
    expect(f.runtime.statusHistory!.items, isEmpty);
    expect(f.runtime.auditHistory!.items, isEmpty);
  });
}
