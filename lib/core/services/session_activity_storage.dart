import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SessionActivityRecord {
  final String sessionId;

  final DateTime lastActivityAt;

  final bool terminationPending;

  const SessionActivityRecord({
    required this.sessionId,
    required this.lastActivityAt,
    this.terminationPending = false,
  });
}

class SessionActivityStorage {
  SessionActivityStorage._();

  static const String _keyPrefix =
      'upp_one_session_activity_v1_';

  static String storageKey(
    String sessionId,
  ) {
    final validId = RegExp(
      r'^[a-zA-Z0-9_-]{1,128}$',
    );

    if (!validId.hasMatch(sessionId)) {
      throw ArgumentError(
        'Invalid session identifier.',
      );
    }

    return '$_keyPrefix$sessionId';
  }

  static Future<SessionActivityRecord?> read({
    required String sessionId,
  }) async {
    final key = storageKey(sessionId);

    final preferences =
        await SharedPreferences.getInstance();

    await preferences.reload();

    final raw = preferences.getString(key);

    if (raw == null) {
      return null;
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid activity record.',
      );
    }

    final storedSessionId =
        decoded['sessionId'];

    final timestamp =
        decoded['lastActivityAt'];

    final terminationPending =
        decoded['terminationPending'];

    if (decoded['version'] != 1 ||
        storedSessionId != sessionId ||
        timestamp is! String ||
        terminationPending is! bool) {
      throw const FormatException(
        'Invalid activity record.',
      );
    }

    final lastActivityAt =
        DateTime.tryParse(timestamp);

    if (lastActivityAt == null ||
        !lastActivityAt.isUtc) {
      throw const FormatException(
        'Invalid activity timestamp.',
      );
    }

    return SessionActivityRecord(
      sessionId: sessionId,
      lastActivityAt: lastActivityAt,
      terminationPending:
          terminationPending,
    );
  }

  static Future<void> saveActivity({
    required String sessionId,
    required DateTime lastActivityAt,
  }) async {
    final existing = await read(
      sessionId: sessionId,
    );

    if (existing?.terminationPending ==
        true) {
      throw StateError(
        'Session termination is pending.',
      );
    }

    final timestamp =
        lastActivityAt.toUtc();

    if (existing != null &&
        timestamp.isBefore(
          existing.lastActivityAt,
        )) {
      throw StateError(
        'Activity timestamp cannot move backwards.',
      );
    }

    await _write(
      SessionActivityRecord(
        sessionId: sessionId,
        lastActivityAt: timestamp,
      ),
    );
  }

  static Future<void> markTerminationPending({
    required String sessionId,
    required DateTime lastActivityAt,
  }) async {
    final existing = await read(
      sessionId: sessionId,
    );

    if (existing?.terminationPending ==
        true) {
      return;
    }

    await _write(
      SessionActivityRecord(
        sessionId: sessionId,
        lastActivityAt:
            existing?.lastActivityAt ??
                lastActivityAt.toUtc(),
        terminationPending: true,
      ),
    );
  }

  static Future<void> _write(
    SessionActivityRecord record,
  ) async {
    final key = storageKey(
      record.sessionId,
    );

    final preferences =
        await SharedPreferences.getInstance();

    final raw = jsonEncode({
      'version': 1,
      'sessionId': record.sessionId,
      'lastActivityAt': record
          .lastActivityAt
          .toUtc()
          .toIso8601String(),
      'terminationPending':
          record.terminationPending,
    });

    final saved = await preferences.setString(
      key,
      raw,
    );

    if (!saved) {
      throw StateError(
        'Unable to save session activity.',
      );
    }
  }

  static Future<void> clear({
    required String sessionId,
    required bool sessionTerminationConfirmed,
  }) async {
    if (!sessionTerminationConfirmed) {
      throw StateError(
        'Session termination is not confirmed.',
      );
    }

    final key = storageKey(sessionId);

    final preferences =
        await SharedPreferences.getInstance();

    await preferences.reload();

    final removed =
        await preferences.remove(key);

    if (!removed) {
      throw StateError(
        'Unable to clear session activity.',
      );
    }
  }
}
