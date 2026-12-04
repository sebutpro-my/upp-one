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

  static const String _terminationPrefix =
      'upp_one_session_termination_v1_';

  static Future<void>? _tail;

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

  static String terminationKey(
    String sessionId,
  ) {
    storageKey(sessionId);

    return '$_terminationPrefix$sessionId';
  }

    static Future<T> _serialized<T>(
    Future<T> Function() operation,
  ) {
    final previous = _tail;

    final result = previous == null
        ? Future<T>.sync(operation)
        : previous.then<T>(
            (_) => operation(),
          );

    final next = result.then<void>(
      (_) {},
      onError: (
        Object error,
        StackTrace stackTrace,
      ) {},
    );

    _tail = next;

    next.then<void>((_) {
      if (identical(_tail, next)) {
        _tail = null;
      }
    });

    return result;
  }

  static Future<SharedPreferences>
      _preferences() async {
    final preferences =
        await SharedPreferences.getInstance();

    await preferences.reload();

    return preferences;
  }

  static DateTime _parseTimestamp(
    Object? value,
  ) {
    if (value is! String) {
      throw const FormatException(
        'Invalid activity timestamp.',
      );
    }

    final timestamp =
        DateTime.tryParse(value);

    if (timestamp == null ||
        !timestamp.isUtc) {
      throw const FormatException(
        'Invalid activity timestamp.',
      );
    }

    return timestamp;
  }

  static SessionActivityRecord?
      _readActivity(
    SharedPreferences preferences,
    String sessionId,
  ) {
    final raw = preferences.get(
      storageKey(sessionId),
    );

    if (raw == null) {
      return null;
    }

    if (raw is! String) {
      throw const FormatException(
        'Invalid activity record.',
      );
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Invalid activity record.',
      );
    }

    final terminationPending =
        decoded['terminationPending'];

    if (decoded['version'] != 1 ||
        decoded['sessionId'] != sessionId ||
        terminationPending is! bool) {
      throw const FormatException(
        'Invalid activity record.',
      );
    }

    return SessionActivityRecord(
      sessionId: sessionId,
      lastActivityAt: _parseTimestamp(
        decoded['lastActivityAt'],
      ),
      terminationPending:
          terminationPending,
    );
  }

  static SessionActivityRecord?
      _readRecord(
    SharedPreferences preferences,
    String sessionId,
  ) {
    final marker = preferences.get(
      terminationKey(sessionId),
    );

    if (marker != null) {
      return SessionActivityRecord(
        sessionId: sessionId,
        lastActivityAt:
            _parseTimestamp(marker),
        terminationPending: true,
      );
    }

    return _readActivity(
      preferences,
      sessionId,
    );
  }

  static Future<SessionActivityRecord?> read({
    required String sessionId,
  }) {
    return _serialized(() async {
      final preferences =
          await _preferences();

      return _readRecord(
        preferences,
        sessionId,
      );
    });
  }

  static Future<void> saveActivity({
    required String sessionId,
    required DateTime lastActivityAt,
  }) {
    return _serialized(() async {
      final preferences =
          await _preferences();

      final existing = _readRecord(
        preferences,
        sessionId,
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

      final raw = jsonEncode({
        'version': 1,
        'sessionId': sessionId,
        'lastActivityAt':
            timestamp.toIso8601String(),
        'terminationPending': false,
      });

      final saved =
          await preferences.setString(
        storageKey(sessionId),
        raw,
      );

      if (!saved) {
        throw StateError(
          'Unable to save session activity.',
        );
      }

      await preferences.reload();

      if (preferences.containsKey(
        terminationKey(sessionId),
      )) {
        throw StateError(
          'Session termination is pending.',
        );
      }
    });
  }

  static Future<void>
      markTerminationPending({
    required String sessionId,
    required DateTime lastActivityAt,
  }) {
    return _serialized(() async {
      final preferences =
          await _preferences();

      final key = terminationKey(
        sessionId,
      );

      final marker =
          preferences.get(key);

      if (marker != null) {
        try {
          _parseTimestamp(marker);

          return;
        } on FormatException {
          // Repair an invalid termination marker.
        }
      }

      DateTime timestamp =
          lastActivityAt.toUtc();

      try {
        final existing = _readActivity(
          preferences,
          sessionId,
        );

        if (existing != null) {
          timestamp =
              existing.lastActivityAt;
        }
      } on FormatException {
        // Corrupted activity must not prevent logout.
      }

      final saved =
          await preferences.setString(
        key,
        timestamp.toIso8601String(),
      );

      if (!saved) {
        throw StateError(
          'Unable to persist session termination.',
        );
      }
    });
  }

  static Future<void> clear({
    required String sessionId,
    required bool sessionTerminationConfirmed,
  }) {
    return _serialized(() async {
      if (!sessionTerminationConfirmed) {
        throw StateError(
          'Session termination is not confirmed.',
        );
      }

      final preferences =
          await _preferences();

      final activityRemoved =
          await preferences.remove(
        storageKey(sessionId),
      );

      if (!activityRemoved) {
        throw StateError(
          'Unable to clear session activity.',
        );
      }

      final markerRemoved =
          await preferences.remove(
        terminationKey(sessionId),
      );

      if (!markerRemoved) {
        throw StateError(
          'Unable to clear session termination.',
        );
      }
    });
  }
}
