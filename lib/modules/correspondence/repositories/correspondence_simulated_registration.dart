// Development-only simulation. Optional same-tab, same-session recovery. No network.
import 'dart:convert';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_access_profile_service.dart';
import 'form_recovery_storage.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import 'correspondence_simulated_list.dart';

class SimulatedCorrespondenceRegistration {
  final _records = <String, JsonMap>{};
  final _requests = <String, String>{};
  final _payloads = <String, String>{};
  bool _disposed = false;
  final AccessSessionIdentity? _identity;
  static const storageKey = 'upp_one.simulation.registered_records.v1';

  // No identity: isolated in-memory store for existing unit tests.
  SimulatedCorrespondenceRegistration({AccessSessionIdentity? identity})
      : _identity = identity {
    if (identity != null) {
      _restore(identity);
    }
  }

  static void clearRecovery() {
    try {
      removeRecoveryValue(storageKey);
    } catch (_) {
      // Access checks and identity matching still apply.
    }
  }

  void _restore(AccessSessionIdentity identity) {
    try {
      final raw = readRecoveryValue(storageKey);
      if (raw == null) {
        return;
      }
      final data = RpcJson.object(jsonDecode(raw));
      if (!identity.isValid || data['user'] != identity.userId ||
          data['session'] != identity.sessionId) {
        clearRecovery();
        return;
      }
      final records = RpcJson.object(data['records']);
      final requests = RpcJson.object(data['requests']);
      final payloads = RpcJson.object(data['payloads']);
      final restoredRecords = <String, JsonMap>{};
      final restoredRequests = <String, String>{};
      final restoredPayloads = <String, String>{};
      final ids = <String>{};
      for (final entry in records.entries) {
        final row = RpcJson.object(entry.value);
        final record = CorrespondenceRecord.fromJson(row);
        final validIncoming = record.direction == LetterDirection.incoming &&
            record.status == LetterStatus.registered &&
            record.registrationNumber?.trim().toLowerCase() == entry.key;
        final validOutgoing = record.direction == LetterDirection.outgoing &&
            record.status == LetterStatus.draft &&
            record.registrationNumber == null && entry.key == 'outgoing:${record.id}';
        if ((!validIncoming && !validOutgoing) ||
            !record.subject.startsWith('[SIMULASI] ') || !ids.add(record.id)) {
          throw const FormatException('Invalid simulation record');
        }
        restoredRecords[entry.key] = Map<String, Object?>.unmodifiable(row);
      }
      for (final entry in requests.entries) {
        final key = RpcJson.uuid(entry.key);
        final id = RpcJson.uuid(entry.value as String);
        final payload = payloads[key] as String;
        final fields = RpcJson.object(jsonDecode(payload));
        final number = fields.containsKey('registration_number')
            ? RpcJson.text(fields, 'registration_number').trim().toLowerCase()
            : 'outgoing:$id';
        if (restoredRecords[number]?['id'] != id ||
            restoredRequests.containsValue(id)) {
          throw const FormatException('Invalid simulation request');
        }
        restoredRequests[key] = id;
        restoredPayloads[key] = payload;
      }
      if (restoredRequests.length != restoredRecords.length ||
          payloads.length != restoredRequests.length) {
        throw const FormatException('Incomplete simulation recovery');
      }
      _records.addAll(restoredRecords);
      _requests.addAll(restoredRequests);
      _payloads.addAll(restoredPayloads);
    } catch (_) {
      clearRecovery();
    }
  }

  void _persist(String registration, JsonMap row, String requestId,
      String id, String payload) {
    final identity = _identity;
    if (identity == null) {
      return;
    }
    // One storage write for the record and replay metadata. A failed write
    // must not report a successful registration.
    try {
      final encoded = jsonEncode({
        'user': identity.userId,
        'session': identity.sessionId,
        'records': {..._records, registration: row},
        'requests': {..._requests, requestId: id},
        'payloads': {..._payloads, requestId: payload},
      });
      if (identity.isValid && writeRecoveryValue(storageKey, encoded) &&
          readRecoveryValue(storageKey) == encoded) {
        return;
      }
    } catch (_) {
      // Browser storage can be unavailable or full.
    }
    throw const PostgrestException(message: 'Simulation storage unavailable', code: '22023');
  }

  static String newId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  void _check(bool Function() allowsAccess) {
    if (_disposed || !allowsAccess()) {
      throw const PostgrestException(message: 'Simulation unavailable', code: '42501');
    }
  }

  Future<Object?> register(String name, JsonMap params,
      {required bool Function() allowsAccess}) async {
    _check(allowsAccess);
    final outgoing = name == 'create_outgoing_correspondence';
    if (!outgoing && name != 'register_incoming_correspondence') {
      throw const PostgrestException(message: 'Unsupported operation', code: '22023');
    }
    final requestId = RpcJson.uuid(params['p_request_id'] as String);
    final data = RpcJson.object(params['p_data']);
    final registration = outgoing ? '' :
        (data['registration_number'] as String).trim().toLowerCase();
    final payload = jsonEncode(data);
    if (outgoing && (data.containsKey('registration_number') ||
        data.containsKey('received_date'))) {
      throw const PostgrestException(message: 'Invalid outgoing fields', code: '22023');
    }
    final fixture = CorrespondenceRequest.list(search: registration, limit: 100);
    final page = CorrespondencePage<CorrespondenceRecord>.fromJson(
      await simulatedCorrespondenceListRpc(fixture.rpcName, fixture.params),
      CorrespondenceRecord.fromJson,
    );
    // No await after the final access check: duplicate check and insert are atomic
    // within this local Dart isolate, not a database concurrency guarantee.
    _check(allowsAccess);
    final previous = _requests[requestId];
    if (previous != null) {
      if (_payloads[requestId] != payload) {
        throw const PostgrestException(message: 'Request key reused', code: '22023');
      }
      return <String, Object?>{'id': previous, 'version': 1,
        'status': 'unchanged', 'replayed': true};
    }
    if (!outgoing && (page.items.any((r) => r.registrationNumber?.toLowerCase() == registration) ||
        _records.containsKey(registration))) {
      throw const PostgrestException(message: 'Duplicate registration', code: '23505');
    }
    final id = newId();
    final stamp = DateTime.now().toUtc().toIso8601String();
    final row = Map<String, Object?>.unmodifiable({
      ...data, 'id': id, 'direction': outgoing ? 'outgoing' : 'incoming',
      'status': outgoing ? 'draft' : 'registered',
      'subject': '[SIMULASI] ${data['subject']}',
      'created_at': stamp, 'updated_at': stamp, 'version': 1,
    });
    // Validate with the same parser used by dashboard, list and recovery.
    CorrespondenceRecord.fromJson(row);
    final recordKey = outgoing ? 'outgoing:$id' : registration;
    _persist(recordKey, row, requestId, id, payload);
    _records[recordKey] = row;
    _requests[requestId] = id;
    _payloads[requestId] = payload;
    return <String, Object?>{'id': id, 'version': 1,
      'status': 'created', 'replayed': false};
  }

  List<JsonMap> snapshot() {
    if (_disposed) {
      throw StateError('Simulation disposed');
    }
    return List<JsonMap>.unmodifiable(_records.values);
  }

  void dispose() {
    _disposed = true;
    _records.clear();
    _requests.clear();
    _payloads.clear();
  }
}
