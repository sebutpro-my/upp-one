import 'dart:async';

import '../models/access_profile_result.dart';
import '../security/access_profile_parser.dart';
import 'supabase_service.dart';
import 'supabase_session_identity_service.dart';

class AccessSessionIdentity {
  final String userId;

  final String sessionId;

  const AccessSessionIdentity({
    required this.userId,
    required this.sessionId,
  });

  bool matches(AccessSessionIdentity? other) {
    return other != null &&
        other.userId == userId &&
        other.sessionId == sessionId;
  }

  bool get isValid =>
      userId.trim().isNotEmpty &&
      sessionId.trim().isNotEmpty &&
      userId == userId.trim() &&
      sessionId == sessionId.trim();
}

class SupabaseAccessProfileService {
  SupabaseAccessProfileService._();

  static const Duration requestTimeout =
      Duration(seconds: 15);

  static AccessSessionIdentity? currentIdentity() {
    if (!SupabaseService.isInitialized) {
      return null;
    }

    final session =
        SupabaseService.client.auth.currentSession;

    final sessionId =
        SupabaseSessionIdentityService
            .currentSessionId;

    final expiresAt = session?.expiresAt;

    if (session == null ||
        sessionId == null ||
        expiresAt == null) {
      return null;
    }

    final expiry =
        DateTime.fromMillisecondsSinceEpoch(
      expiresAt * 1000,
      isUtc: true,
    );

    if (!expiry.isAfter(
      DateTime.now().toUtc(),
    )) {
      return null;
    }

    return AccessSessionIdentity(
      userId: session.user.id,
      sessionId: sessionId,
    );
  }

  static Future<AccessProfileResult> fetch() {
    return fetchWith(
      isServiceReady: () =>
          SupabaseService.isInitialized,

      isRecoveryRestricted: () =>
          SupabaseService.recoverySession
              .blocksNormalAccess,

      identityProvider: currentIdentity,

      readProfile: ({
        required String userId,
      }) async {
        final data =
            await SupabaseService.client
                .from('user_access_profiles')
                .select(
                  'user_id, status, '
                  'user_role_assignments(role_code)',
                )
                .eq('user_id', userId)
                .maybeSingle();

        return data;
      },
    );
  }

  static Future<AccessProfileResult> fetchWith({
    required bool Function() isServiceReady,
    required bool Function()
        isRecoveryRestricted,
    required AccessSessionIdentity? Function()
        identityProvider,
    required Future<Object?> Function({
      required String userId,
    }) readProfile,
    Duration timeout = requestTimeout,
  }) async {
    try {
      if (!isServiceReady()) {
        return const AccessProfileResult.failed(
          error:
              AccessProfileError.serviceUnavailable,
        );
      }

      if (isRecoveryRestricted()) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.recoveryRestricted,
        );
      }

      final originalIdentity =
          identityProvider();

      if (originalIdentity == null ||
          !originalIdentity.isValid) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.unauthenticated,
        );
      }

      final data = await readProfile(
        userId: originalIdentity.userId,
      ).timeout(timeout);

      if (!isServiceReady()) {
        return const AccessProfileResult.failed(
          error:
              AccessProfileError.serviceUnavailable,
        );
      }

      if (isRecoveryRestricted()) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.recoveryRestricted,
        );
      }

      final currentIdentity =
          identityProvider();

      if (!originalIdentity.matches(
        currentIdentity,
      )) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.sessionChanged,
        );
      }

      return AccessProfileParser.parse(
        expectedUserId:
            originalIdentity.userId,
        data: data,
      );
    } on TimeoutException {
      return const AccessProfileResult.failed(
        error: AccessProfileError.timeout,
      );
    } catch (_) {
      return const AccessProfileResult.failed(
        error: AccessProfileError.requestFailed,
      );
    }
  }
}
