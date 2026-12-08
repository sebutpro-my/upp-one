import 'dart:async';

import '../models/access_profile_result.dart';
import '../models/permission_verification_result.dart';
import '../models/user_access_profile.dart';
import '../security/access_profile_parser.dart';
import 'permission_verification_service.dart';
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

  // ==========================================
  // CURRENT SESSION IDENTITY
  // ==========================================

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

  // ==========================================
  // SHARED PROFILE DATA READER
  // ==========================================

  static Future<Object?> _readProfile({
    required String userId,
  }) async {
    final expectedIdentity = currentIdentity();
    final client = SupabaseService.client;
    final data = await client
            .from('user_access_profiles')
            .select(
              'user_id, status, '
              'user_role_assignments(role_code)',
            )
            .eq('user_id', userId)
            .maybeSingle();

    if (data != null && data['user_id'] == userId &&
        data['status'] == 'pending') {
      // Only the real database path records onboarding. The RPC itself
      // verifies the caller's live password session and staff eligibility.
      if (expectedIdentity == null || expectedIdentity.userId != userId ||
          !expectedIdentity.matches(currentIdentity()) ||
          SupabaseService.recoverySession.blocksNormalAccess) {
        throw StateError('Onboarding session changed.');
      }
      final recorded = await client.rpc('record_staff_onboarding')
          .timeout(requestTimeout);
      if (recorded != true ||
          !expectedIdentity.matches(currentIdentity()) ||
          SupabaseService.recoverySession.blocksNormalAccess) {
        throw StateError('Onboarding could not be confirmed.');
      }
    }

    return data;
  }

    // ==========================================
  // PRODUCTION VERIFIED PROFILE FETCH
  //
  // Permission parity is mandatory.
  // No fallback to unverified profile fetch.
  // ==========================================

  static Future<AccessProfileResult> fetch() {
    return fetchVerified();
  }
  
  // ==========================================
  // VERIFIED PRODUCTION PROFILE FETCH
  //
  // Active production verification path.
  // ==========================================
  
  static Future<AccessProfileResult>
      fetchVerified({
    Duration timeout = requestTimeout,
  }) {
    return fetchVerifiedWith(
      isServiceReady: () =>
          SupabaseService.isInitialized,

      isRecoveryRestricted: () =>
          SupabaseService.recoverySession
              .blocksNormalAccess,

      identityProvider: currentIdentity,

      readProfile: _readProfile,

      verifyPermissions: ({
        required UserAccessProfile profile,

        required AccessSessionIdentity
            expectedIdentity,

        required Duration timeout,
      }) {
        return PermissionVerificationService.verify(
          profile: profile,

          expectedIdentity: expectedIdentity,

          timeout: timeout,
        );
      },

      timeout: timeout,
    );
  }

  // ==========================================
  // VERIFIED PROFILE ORCHESTRATION
  // ==========================================

  static Future<AccessProfileResult>
      fetchVerifiedWith({

    required bool Function()
        isServiceReady,

    required bool Function()
        isRecoveryRestricted,

    required AccessSessionIdentity? Function()
        identityProvider,

    required Future<Object?> Function({
      required String userId,
    }) readProfile,

    required Future<PermissionVerificationResult>
        Function({
      required UserAccessProfile profile,

      required AccessSessionIdentity
          expectedIdentity,

      required Duration timeout,
    }) verifyPermissions,

    Duration timeout = requestTimeout,

  }) async {
    final stopwatch = Stopwatch()..start();

    try {
      // ======================================
      // STEP 1
      // Validate total timeout.
      // ======================================

      if (timeout.inMicroseconds <= 0) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.timeout,
        );
      }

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

      // ======================================
      // STEP 2
      // Capture the original session identity.
      // ======================================

      final originalIdentity =
          identityProvider();

      if (originalIdentity == null ||
          !originalIdentity.isValid) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.unauthenticated,
        );
      }

      Duration remainingBudget() {
        return timeout - stopwatch.elapsed;
      }

      AccessProfileResult? checkSession() {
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

        if (remainingBudget().inMicroseconds <= 0) {
          return const AccessProfileResult.failed(
            error: AccessProfileError.timeout,
          );
        }

        return null;
      }

      AccessSessionIdentity?
          restrictedIdentityProvider() {
        final currentIdentity =
            identityProvider();

        if (!originalIdentity.matches(
          currentIdentity,
        )) {
          return null;
        }

        return currentIdentity;
      }

      // ======================================
      // STEP 3
      // Read and parse the initial profile.
      // ======================================

      final beforeFirstRead = checkSession();

      if (beforeFirstRead != null) {
        return beforeFirstRead;
      }

      final firstBudget = remainingBudget();

      if (firstBudget.inMicroseconds <= 0) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.timeout,
        );
      }

      final initialResult = await fetchWith(
        isServiceReady: isServiceReady,

        isRecoveryRestricted:
            isRecoveryRestricted,

        identityProvider:
            restrictedIdentityProvider,

        readProfile: readProfile,

        timeout: firstBudget,
      ).timeout(firstBudget);

      final afterFirstRead = checkSession();

      if (afterFirstRead != null) {
        return afterFirstRead;
      }

      if (!initialResult.isReady) {
        return _validatedNonReadyResult(
          initialResult,
        );
      }

      final initialProfile =
          initialResult.profile;

      if (initialProfile == null ||
          !initialProfile.matchesIdentity(
            originalIdentity.userId,
          )) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.identityMismatch,
        );
      }

      if (!initialProfile.isEligibleForAccess) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.invalidData,
        );
      }

      // ======================================
      // STEP 4
      // Verify server permission parity.
      // ======================================

      final verificationBudget =
          remainingBudget();

      if (verificationBudget.inMicroseconds <= 0) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.timeout,
        );
      }

      final verification =
          await verifyPermissions(
        profile: initialProfile,

        expectedIdentity: originalIdentity,

        timeout: verificationBudget,
      ).timeout(verificationBudget);

      final afterVerification = checkSession();

      if (afterVerification != null) {
        return afterVerification;
      }

      if (!verification.isVerified) {
        return _mapVerificationFailure(
          verification,
        );
      }

      // ======================================
      // STEP 5
      // Read the profile again to detect
      // account or role changes.
      // ======================================

      final finalBudget = remainingBudget();

      if (finalBudget.inMicroseconds <= 0) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.timeout,
        );
      }

      final finalResult = await fetchWith(
        isServiceReady: isServiceReady,

        isRecoveryRestricted:
            isRecoveryRestricted,

        identityProvider:
            restrictedIdentityProvider,

        readProfile: readProfile,

        timeout: finalBudget,
      ).timeout(finalBudget);

      final afterFinalRead = checkSession();

      if (afterFinalRead != null) {
        return afterFinalRead;
      }

      if (!finalResult.isReady) {
        return _validatedNonReadyResult(
          finalResult,
        );
      }

      final finalProfile =
          finalResult.profile;

      if (finalProfile == null ||
          !finalProfile.matchesIdentity(
            originalIdentity.userId,
          )) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.identityMismatch,
        );
      }

      // ======================================
      // STEP 6
      // Require the same eligible profile.
      // ======================================

      if (!finalProfile.isEligibleForAccess ||
          !_profilesMatch(
            initialProfile,
            finalProfile,
          )) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.invalidData,
        );
      }

      // ======================================
      // STEP 7
      // Final session and deadline check.
      // ======================================

      final finalFailure = checkSession();

      if (finalFailure != null) {
        return finalFailure;
      }

      // Only the fully verified profile
      // may leave this orchestration as ready.

      return finalResult;

    } on TimeoutException {
      return const AccessProfileResult.failed(
        error: AccessProfileError.timeout,
      );

    } catch (_) {
      return const AccessProfileResult.failed(
        error: AccessProfileError.requestFailed,
      );

    } finally {
      stopwatch.stop();
    }
  }

  // ==========================================
  // EXACT PROFILE COMPARISON
  // ==========================================

  static bool _profilesMatch(
    UserAccessProfile first,
    UserAccessProfile second,
  ) {
    return first.userId == second.userId &&
        first.status == second.status &&
        first.roles.length ==
            second.roles.length &&
        first.roles.containsAll(
          second.roles,
        );
  }

  // ==========================================
  // NON-READY RESULT VALIDATION
  // ==========================================

  static AccessProfileResult
      _validatedNonReadyResult(
    AccessProfileResult result,
  ) {
    if (result.isDenied ||
        result.hasError) {
      return result;
    }

    return const AccessProfileResult.failed(
      error: AccessProfileError.invalidData,
    );
  }

  // ==========================================
  // PERMISSION VERIFICATION FAILURE MAPPING
  // ==========================================

  static AccessProfileResult
      _mapVerificationFailure(
    PermissionVerificationResult result,
  ) {
    switch (result.error) {
      case PermissionVerificationError
            .recoveryRestricted:
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.recoveryRestricted,
        );

      case PermissionVerificationError
            .unauthenticated:
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.unauthenticated,
        );

      case PermissionVerificationError
            .sessionChanged:
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.sessionChanged,
        );

      case PermissionVerificationError
            .serviceUnavailable:
        return const AccessProfileResult.failed(
          error:
              AccessProfileError.serviceUnavailable,
        );

      case PermissionVerificationError.timeout:
        return const AccessProfileResult.failed(
          error: AccessProfileError.timeout,
        );

      case PermissionVerificationError
            .requestFailed:
        return const AccessProfileResult.failed(
          error:
              AccessProfileError.requestFailed,
        );

      case PermissionVerificationError
            .accountNotEligible:
      case PermissionVerificationError
            .parityMismatch:
      case PermissionVerificationError
            .invalidResponse:
      case null:
        return const AccessProfileResult.failed(
          error: AccessProfileError.invalidData,
        );
    }
  }

  // ==========================================
  // EXISTING DEPENDENCY-INJECTED PROFILE FETCH
  //
  // Original behavior preserved.
  // ==========================================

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
