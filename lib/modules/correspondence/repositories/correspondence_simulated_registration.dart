// Development-only, module-owned memory. No network or persistent storage.
import 'dart:convert';
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import 'correspondence_simulated_list.dart';

class SimulatedCorrespondenceRegistration {
  final _records = <String, JsonMap>{};
  final _requests = <String, String>{};
  final _payloads = <String, String>{};
  bool _disposed = false;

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
    if (name != 'register_incoming_correspondence') {
      throw const PostgrestException(message: 'Unsupported operation', code: '22023');
    }
    final requestId = RpcJson.uuid(params['p_request_id'] as String);
    final data = RpcJson.object(params['p_data']);
    final registration = (data['registration_number'] as String).trim().toLowerCase();
    final payload = jsonEncode(data);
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
    if (page.items.any((r) => r.registrationNumber?.toLowerCase() == registration) ||
        _records.containsKey(registration)) {
      throw const PostgrestException(message: 'Duplicate registration', code: '23505');
    }
    final id = newId();
    final stamp = DateTime.now().toUtc().toIso8601String();
    _records[registration] = Map<String, Object?>.unmodifiable({
      ...data, 'id': id, 'direction': 'incoming', 'status': 'registered',
      'subject': '[SIMULASI] ${data['subject']}',
      'created_at': stamp, 'updated_at': stamp, 'version': 1,
    });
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
