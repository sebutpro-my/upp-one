import 'dart:convert';

import 'supabase_service.dart';

class SupabaseSessionIdentityService {
  SupabaseSessionIdentityService._();

  static final RegExp _sessionIdPattern =
      RegExp(
    r'^[0-9a-fA-F]{8}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{4}-'
    r'[0-9a-fA-F]{12}$',
  );

  static String? get currentSessionId {
    try {
      if (!SupabaseService.isInitialized) {
        return null;
      }

      final session = SupabaseService
          .client.auth.currentSession;

      if (session == null) {
        return null;
      }

      return extractSessionId(
        accessToken: session.accessToken,
        expectedUserId: session.user.id,
      );
    } catch (_) {
      return null;
    }
  }

  static bool? get sessionExists {
    try {
      if (!SupabaseService.isInitialized) {
        return null;
      }

      return SupabaseService
              .client.auth.currentSession !=
          null;
    } catch (_) {
      return null;
    }
  }

  static String? extractSessionId({
    required String accessToken,
    required String expectedUserId,
  }) {
    try {
      if (accessToken.trim().isEmpty ||
          expectedUserId.trim().isEmpty) {
        return null;
      }

      final parts = accessToken.split('.');

      if (parts.length != 3 ||
          parts.any((part) => part.isEmpty)) {
        return null;
      }

      final normalizedPayload =
          base64Url.normalize(parts[1]);

      final decodedPayload = utf8.decode(
        base64Url.decode(normalizedPayload),
      );

      final payload = jsonDecode(
        decodedPayload,
      );

      if (payload is! Map<String, dynamic>) {
        return null;
      }

      final subject = payload['sub'];

      final sessionId = payload['session_id'];

      if (subject is! String ||
          subject != expectedUserId) {
        return null;
      }

      if (sessionId is! String ||
          !_sessionIdPattern.hasMatch(
            sessionId,
          )) {
        return null;
      }

      return sessionId.toLowerCase();
    } catch (_) {
      return null;
    }
  }
}
