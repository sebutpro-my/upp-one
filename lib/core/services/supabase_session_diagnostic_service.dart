import 'dart:convert';

import 'supabase_service.dart';
import 'supabase_session_identity_service.dart';

class SupabaseSessionDiagnosticService {
  SupabaseSessionDiagnosticService._();

  static Map<String, dynamic> capture() {
    final result = <String, dynamic>{
      'diagnostic': 'H-E5B',
      'initialized': false,
      'session_exists': false,
      'session_id_valid': false,
      'subject_matches': false,
      'recovery_restricted': true,
      'session_valid': false,
      'amr_methods': <String>[],
      'aal': 'unknown',
      'issued_at_utc': null,
      'expires_at_utc': null,
      'status': 'unavailable',
    };

    try {
      result['initialized'] =
          SupabaseService.isInitialized;

      if (!SupabaseService.isInitialized) {
        return result;
      }

      final recovery =
          SupabaseService.recoverySession;

      result['recovery_restricted'] =
          recovery.blocksNormalAccess;

      result['session_valid'] =
          recovery.sessionIsValid;

      final session = SupabaseService
          .client.auth.currentSession;

      result['session_exists'] =
          session != null;

      if (session == null) {
        result['status'] = 'no_session';

        return result;
      }

      final parts =
          session.accessToken.split('.');

      if (parts.length != 3 ||
          parts.any((part) => part.isEmpty)) {
        result['status'] = 'invalid_format';

        return result;
      }

      final payload = jsonDecode(
        utf8.decode(
          base64Url.decode(
            base64Url.normalize(parts[1]),
          ),
        ),
      );

      if (payload is! Map<String, dynamic>) {
        result['status'] = 'invalid_payload';

        return result;
      }

      result['subject_matches'] =
          payload['sub'] == session.user.id;

      result['session_id_valid'] =
          SupabaseSessionIdentityService
                  .extractSessionId(
                accessToken:
                    session.accessToken,
                expectedUserId:
                    session.user.id,
              ) !=
              null;

      final amr = payload['amr'];

      final methods = <String>{};

      const knownMethods = {
        'password',
        'otp',
        'recovery',
        'magiclink',
        'oauth',
        'totp',
        'mfa',
        'sso',
        'invite',
        'token_refresh',
        'email',
        'sms',
        'anonymous',
      };

      if (amr is List) {
        for (final entry in amr) {
          if (entry is Map) {
            final method = entry['method'];

            if (method is String) {
              methods.add(
                knownMethods.contains(method)
                    ? method
                    : '[unknown_method]',
              );
            }
          }
        }
      }

      result['amr_methods'] =
          methods.toList()..sort();

      final aal = payload['aal'];

      result['aal'] =
          aal == 'aal1' || aal == 'aal2'
              ? aal
              : 'unknown';

      result['issued_at_utc'] =
          _formatTimestamp(payload['iat']);

      result['expires_at_utc'] =
          _formatTimestamp(payload['exp']);

      result['status'] = 'captured';

      return result;
    } catch (_) {
      result['status'] = 'capture_failed';

      return result;
    }
  }

  static String? _formatTimestamp(
    dynamic value,
  ) {
    if (value is! int || value <= 0) {
      return null;
    }

    try {
      return DateTime
          .fromMillisecondsSinceEpoch(
        value * 1000,
        isUtc: true,
      ).toIso8601String();
    } catch (_) {
      return null;
    }
  }
}
