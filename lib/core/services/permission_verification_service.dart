import 'dart:async';

import '../models/permission_verification_result.dart';
import '../models/user_access_profile.dart';
import '../security/permission_assignment_parser.dart';
import '../security/permission_parity_validator.dart';
import 'supabase_access_profile_service.dart';
import 'supabase_permission_service.dart';
import 'supabase_service.dart';

class PermissionVerificationService {
  PermissionVerificationService._();

  static const Duration requestTimeout =
      Duration(seconds: 15);

  // ==========================================
  // PRODUCTION VERIFICATION
  // ==========================================

  static Future<PermissionVerificationResult> verify({
    required UserAccessProfile profile,

    required AccessSessionIdentity
        expectedIdentity,

    Duration timeout = requestTimeout,
  }) {
    return verifyWith(
      profile: profile,

      expectedIdentity: expectedIdentity,

      isServiceReady: () =>
          SupabaseService.isInitialized,

      isRecoveryRestricted: () =>
          SupabaseService.recoverySession
              .blocksNormalAccess,

      identityProvider:
          SupabaseAccessProfileService
              .currentIdentity,

      readPermissions: ({
        required AccessSessionIdentity
            expectedIdentity,

        required Duration timeout,
      }) {
        return SupabasePermissionService.fetch(
          expectedIdentity: expectedIdentity,
          timeout: timeout,
        );
      },

      timeout: timeout,
    );
  }

  // ==========================================
  // DEPENDENCY-INJECTED VERIFICATION
  // ==========================================

  static Future<PermissionVerificationResult>
      verifyWith({

    required UserAccessProfile profile,

    required AccessSessionIdentity
        expectedIdentity,

    required bool Function()
        isServiceReady,

    required bool Function()
        isRecoveryRestricted,

    required AccessSessionIdentity? Function()
        identityProvider,

    required Future<Object?> Function({
      required AccessSessionIdentity
          expectedIdentity,

      required Duration timeout,
    }) readPermissions,

    Duration timeout = requestTimeout,

  }) async {
    final stopwatch = Stopwatch()..start();

    try {
      // ======================================
      // STEP 1
      // Validate request timeout.
      // ======================================

      if (timeout.inMicroseconds <= 0) {
        return PermissionVerificationResult
            .timeout;
      }

      // ======================================
      // STEP 2
      // Check initial service and session.
      // ======================================

      final initialFailure = _checkSession(
        expectedIdentity: expectedIdentity,

        isServiceReady: isServiceReady,

        isRecoveryRestricted:
            isRecoveryRestricted,

        identityProvider: identityProvider,

        isInitialCheck: true,
      );

      if (initialFailure != null) {
        return initialFailure;
      }

      // ======================================
      // STEP 3
      // Verify profile identity.
      // ======================================

      if (!profile.matchesIdentity(
        expectedIdentity.userId,
      )) {
        return PermissionVerificationResult
            .sessionChanged;
      }

      // ======================================
      // STEP 4
      // Reject ineligible account.
      // ======================================

      if (!profile.isEligibleForAccess) {
        return PermissionVerificationResult
            .accountNotEligible;
      }

      // ======================================
      // STEP 5
      // Calculate remaining request budget.
      // ======================================

      final remaining =
          timeout - stopwatch.elapsed;

      if (remaining.inMicroseconds <= 0) {
        return PermissionVerificationResult
            .timeout;
      }

      // ======================================
      // STEP 6
      // Read server permission assignments.
      // ======================================

      final data = await readPermissions(
        expectedIdentity: expectedIdentity,
        timeout: remaining,
      ).timeout(remaining);

      // ======================================
      // STEP 7
      // Recheck service and session.
      // ======================================

      final postReadFailure = _checkSession(
        expectedIdentity: expectedIdentity,

        isServiceReady: isServiceReady,

        isRecoveryRestricted:
            isRecoveryRestricted,

        identityProvider: identityProvider,

        isInitialCheck: false,
      );

      if (postReadFailure != null) {
        return postReadFailure;
      }

      if (stopwatch.elapsed.compareTo(
            timeout,
          ) >=
          0) {
        return PermissionVerificationResult
            .timeout;
      }

      // ======================================
      // STEP 8
      // Parse server permission assignments.
      // ======================================

      final snapshot =
          PermissionAssignmentParser.parse(
        data,
      );

      // ======================================
      // STEP 9
      // Validate exact permission parity.
      // ======================================

      final parityResult =
          PermissionParityValidator.validate(
        profile: profile,
        snapshot: snapshot,
      );

      // ======================================
      // STEP 10
      // Final service and identity check.
      // ======================================

      final finalFailure = _checkSession(
        expectedIdentity: expectedIdentity,

        isServiceReady: isServiceReady,

        isRecoveryRestricted:
            isRecoveryRestricted,

        identityProvider: identityProvider,

        isInitialCheck: false,
      );

      if (finalFailure != null) {
        return finalFailure;
      }

      if (stopwatch.elapsed.compareTo(
            timeout,
          ) >=
          0) {
        return PermissionVerificationResult
            .timeout;
      }

      // ======================================
      // STEP 11
      // Return structured verification result.
      // ======================================

      return PermissionVerificationResult
          .fromParity(
        parityResult,
      );

    } on PermissionReadException catch (exception) {
      return _mapReadError(
        exception.error,
      );

    } on PermissionAssignmentParseException {
      return PermissionVerificationResult
          .invalidResponse;

    } on TimeoutException {
      return PermissionVerificationResult
          .timeout;

    } catch (_) {
      return PermissionVerificationResult
          .requestFailed;

    } finally {
      stopwatch.stop();
    }
  }

  // ==========================================
  // SERVICE AND SESSION SECURITY CHECK
  // ==========================================

  static PermissionVerificationResult?
      _checkSession({

    required AccessSessionIdentity
        expectedIdentity,

    required bool Function()
        isServiceReady,

    required bool Function()
        isRecoveryRestricted,

    required AccessSessionIdentity? Function()
        identityProvider,

    required bool isInitialCheck,

  }) {
    if (!isServiceReady()) {
      return PermissionVerificationResult
          .serviceUnavailable;
    }

    if (isRecoveryRestricted()) {
      return PermissionVerificationResult
          .recoveryRestricted;
    }

    if (!expectedIdentity.isValid) {
      return isInitialCheck
          ? PermissionVerificationResult
              .unauthenticated
          : PermissionVerificationResult
              .sessionChanged;
    }

    final currentIdentity =
        identityProvider();

    if (currentIdentity == null ||
        !currentIdentity.isValid) {
      return isInitialCheck
          ? PermissionVerificationResult
              .unauthenticated
          : PermissionVerificationResult
              .sessionChanged;
    }

    if (!expectedIdentity.matches(
      currentIdentity,
    )) {
      return PermissionVerificationResult
          .sessionChanged;
    }

    return null;
  }

  // ==========================================
  // PERMISSION READ ERROR MAPPING
  // ==========================================

  static PermissionVerificationResult
      _mapReadError(
    PermissionReadError error,
  ) {
    switch (error) {
      case PermissionReadError.serviceUnavailable:
        return PermissionVerificationResult
            .serviceUnavailable;

      case PermissionReadError.recoveryRestricted:
        return PermissionVerificationResult
            .recoveryRestricted;

      case PermissionReadError.unauthenticated:
        return PermissionVerificationResult
            .unauthenticated;

      case PermissionReadError.sessionChanged:
        return PermissionVerificationResult
            .sessionChanged;

      case PermissionReadError.invalidData:
        return PermissionVerificationResult
            .invalidResponse;

      case PermissionReadError.timeout:
        return PermissionVerificationResult
            .timeout;

      case PermissionReadError.requestFailed:
        return PermissionVerificationResult
            .requestFailed;
    }
  }
}
