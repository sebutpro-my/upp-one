import '../models/auth_session_info.dart';
import 'supabase_service.dart';

class SupabaseSessionService {
  SupabaseSessionService._();

  static final SupabaseSessionReader _reader =
      SupabaseSessionReader(
    isServiceReady: () =>
        SupabaseService.isInitialized,
    sessionProvider: () {
      final session =
          SupabaseService.client.auth.currentSession;

      if (session == null) {
        return null;
      }

      return SupabaseSessionReader.fromSessionData(
        userId: session.user.id,
        email: session.user.email,
        expiresAt: session.expiresAt,
      );
    },
  );

  static AuthSessionInfo? get currentSessionInfo =>
      _reader.currentSessionInfo;

  static AuthSessionInfo? get activeSessionInfo =>
      _reader.activeSessionInfo;

  static bool get hasActiveSession =>
      _reader.hasActiveSession;
}

class SupabaseSessionReader {
  final bool Function() isServiceReady;

  final AuthSessionInfo? Function()
      sessionProvider;

  final DateTime Function() _clock;

  SupabaseSessionReader({
    required this.isServiceReady,
    required this.sessionProvider,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  AuthSessionInfo? get currentSessionInfo {
    try {
      if (!isServiceReady()) {
        return null;
      }

      final info = sessionProvider();

      if (info == null ||
          !info.hasValidIdentity) {
        return null;
      }

      return info;
    } catch (_) {
      return null;
    }
  }

  AuthSessionInfo? get activeSessionInfo {
    final info = currentSessionInfo;

    if (info == null) {
      return null;
    }

    if (!info.isActiveAt(_clock())) {
      return null;
    }

    return info;
  }

  bool get hasActiveSession =>
      activeSessionInfo != null;

  static AuthSessionInfo? fromSessionData({
    required String userId,
    required String? email,
    required int? expiresAt,
  }) {
    final normalizedUserId = userId.trim();

    final normalizedEmail =
        email?.trim() ?? '';

    if (normalizedUserId.isEmpty ||
        normalizedEmail.isEmpty) {
      return null;
    }

    DateTime? expiry;

    if (expiresAt != null) {
      if (expiresAt <= 0) {
        return null;
      }

      try {
        expiry = DateTime.fromMillisecondsSinceEpoch(
          expiresAt * 1000,
          isUtc: true,
        );
      } catch (_) {
        return null;
      }
    }

    return AuthSessionInfo(
      userId: normalizedUserId,
      email: normalizedEmail,
      expiresAt: expiry,
    );
  }
}
