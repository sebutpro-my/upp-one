import 'dart:convert';

import '../../../core/services/supabase_access_profile_service.dart';
import 'form_recovery_storage.dart';

/// Development fixtures ONLY. Never use for official or confidential input.
class CorrespondenceFormRecovery {
  static const _incomingKey = 'upp_one.simulation.incoming_form.v1';
  static const _outgoingKey = 'upp_one.simulation.outgoing_form.v1';
  static String _key(bool outgoing) => outgoing ? _outgoingKey : _incomingKey;
  static const _ttl = Duration(minutes: 30);
  static const _incomingLimits = [200, 200, 500, 500, 500, 10, 10, 100, 4000];
  static const _outgoingLimits = [200, 500, 500, 500, 10, 100, 4000];

  static void clearAll() {
    clear();
    clear(outgoing: true);
  }

  static void clear({bool outgoing = false}) {
    try {
      removeRecoveryValue(_key(outgoing));
    } catch (_) {
      // Storage may be blocked by the browser.
    }
  }

  static Map<String, dynamic>? read(AccessSessionIdentity identity,
      {bool outgoing = false}) {
    final limits = outgoing ? _outgoingLimits : _incomingLimits;
    try {
      final raw = readRecoveryValue(_key(outgoing));
      if (raw == null) {
        return null;
      }
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic> || !identity.isValid ||
          data['user'] != identity.userId || data['session'] != identity.sessionId) {
        clear(outgoing: outgoing);
        return null;
      }
      final timestamp = DateTime.tryParse(data['savedAt'] as String? ?? '');
      final age = timestamp == null ? null : DateTime.now().toUtc().difference(timestamp);
      final fields = data['fields'];
      if (age == null || age.isNegative || age >= _ttl ||
          fields is! List || fields.length != limits.length ||
          !['normal', 'urgent', 'critical'].contains(data['priority']) ||
          !['normal', 'restricted'].contains(data['visibility'])) {
        clear(outgoing: outgoing);
        return null;
      }
      for (var i = 0; i < limits.length; i++) {
        final value = fields[i];
        if (value is! String || value.runes.length > limits[i]) {
          clear(outgoing: outgoing);
          return null;
        }
      }
      return data;
    } catch (_) {
      clear(outgoing: outgoing);
      return null;
    }
  }

  static bool save(AccessSessionIdentity identity, List<String> fields,
      String priority, String visibility, {bool outgoing = false}) {
    if (!identity.isValid) {
      return false;
    }
    try {
      return writeRecoveryValue(_key(outgoing), jsonEncode({
        'user': identity.userId,
        'session': identity.sessionId,
        'savedAt': DateTime.now().toUtc().toIso8601String(),
        'fields': fields,
        'priority': priority,
        'visibility': visibility,
      }));
    } catch (_) {
      return false;
    }
  }
}
