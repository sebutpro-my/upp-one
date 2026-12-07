import '../security/permission_parity_validator.dart';

enum PermissionVerificationStatus {
  verified,
  rejected,
  failed,
}

enum PermissionVerificationError {
  accountNotEligible,
  recoveryRestricted,
  unauthenticated,
  sessionChanged,
  parityMismatch,
  serviceUnavailable,
  invalidResponse,
  timeout,
  requestFailed,
}

class PermissionVerificationResult {
  final PermissionVerificationStatus status;

  final PermissionVerificationError? error;

  final PermissionParityResult? parityResult;

  const PermissionVerificationResult._({
    required this.status,
    required this.error,
    required this.parityResult,
  });

  // ==========================================
  // CREATE RESULT FROM PARITY VALIDATION
  // ==========================================

  factory PermissionVerificationResult.fromParity(
    PermissionParityResult result,
  ) {
    if (!result.isAccountEligible) {
      return PermissionVerificationResult._(
        status:
            PermissionVerificationStatus.rejected,
        error:
            PermissionVerificationError
                .accountNotEligible,
        parityResult: result,
      );
    }

    if (!result.isMatched) {
      return PermissionVerificationResult._(
        status:
            PermissionVerificationStatus.rejected,
        error:
            PermissionVerificationError
                .parityMismatch,
        parityResult: result,
      );
    }

    return PermissionVerificationResult._(
      status:
          PermissionVerificationStatus.verified,
      error: null,
      parityResult: result,
    );
  }

  // ==========================================
  // SECURITY REJECTION RESULTS
  // ==========================================

  static const PermissionVerificationResult
      accountNotEligible =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.rejected,
    error:
        PermissionVerificationError
            .accountNotEligible,
    parityResult: null,
  );

  static const PermissionVerificationResult
      recoveryRestricted =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.rejected,
    error:
        PermissionVerificationError
            .recoveryRestricted,
    parityResult: null,
  );

  static const PermissionVerificationResult
      unauthenticated =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.rejected,
    error:
        PermissionVerificationError
            .unauthenticated,
    parityResult: null,
  );

  static const PermissionVerificationResult
      sessionChanged =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.rejected,
    error:
        PermissionVerificationError
            .sessionChanged,
    parityResult: null,
  );

  // ==========================================
  // SERVICE FAILURE RESULTS
  // ==========================================

  static const PermissionVerificationResult
      serviceUnavailable =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.failed,
    error:
        PermissionVerificationError
            .serviceUnavailable,
    parityResult: null,
  );

  static const PermissionVerificationResult
      invalidResponse =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.failed,
    error:
        PermissionVerificationError
            .invalidResponse,
    parityResult: null,
  );

  static const PermissionVerificationResult
      timeout =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.failed,
    error:
        PermissionVerificationError.timeout,
    parityResult: null,
  );

  static const PermissionVerificationResult
      requestFailed =
      PermissionVerificationResult._(
    status:
        PermissionVerificationStatus.failed,
    error:
        PermissionVerificationError
            .requestFailed,
    parityResult: null,
  );

  // ==========================================
  // VERIFICATION STATUS
  // ==========================================

  bool get isVerified =>
      status ==
          PermissionVerificationStatus.verified &&
      error == null &&
      parityResult?.isMatched == true;

  bool get isRejected =>
      status ==
      PermissionVerificationStatus.rejected;

  bool get isFailed =>
      status ==
      PermissionVerificationStatus.failed;

  bool get isBlocked =>
      !isVerified;

  bool get hasParityResult =>
      parityResult != null;

  // ==========================================
  // PARITY DIAGNOSTICS
  // ==========================================

  int? get expectedAssignmentCount =>
      parityResult?.expectedAssignmentCount;

  int? get actualAssignmentCount =>
      parityResult?.actualAssignmentCount;

  int? get expectedPermissionCount =>
      parityResult?.expectedPermissionCount;

  int? get actualPermissionCount =>
      parityResult?.actualPermissionCount;

  int? get missingRoleCount =>
      parityResult?.missingRoleCount;

  int? get unexpectedRoleCount =>
      parityResult?.unexpectedRoleCount;

  int? get missingAssignmentCount =>
      parityResult?.missingAssignmentCount;

  int? get unexpectedAssignmentCount =>
      parityResult?.unexpectedAssignmentCount;

  int? get missingPermissionCount =>
      parityResult?.missingPermissionCount;

  int? get unexpectedPermissionCount =>
      parityResult?.unexpectedPermissionCount;

  Set<PermissionParityError> get parityErrors =>
      parityResult?.errors ??
      const <PermissionParityError>{};
}
