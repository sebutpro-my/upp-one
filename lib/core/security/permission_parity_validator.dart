import '../models/role_permission_assignment.dart';
import '../models/user_access_profile.dart';
import '../models/user_permission.dart';
import '../models/user_role.dart';
import 'role_permission_matrix.dart';

enum PermissionParityError {
  accountNotEligible,
  missingRoles,
  unexpectedRoles,
  missingAssignments,
  unexpectedAssignments,
  missingPermissions,
  unexpectedPermissions,
}

class PermissionParityResult {
  final bool isAccountEligible;

  final Set<UserRole> missingRoles;

  final Set<UserRole> unexpectedRoles;

  final Set<RolePermissionAssignment>
      missingAssignments;

  final Set<RolePermissionAssignment>
      unexpectedAssignments;

  final Set<UserPermission>
      missingPermissions;

  final Set<UserPermission>
      unexpectedPermissions;

  final int expectedAssignmentCount;

  final int actualAssignmentCount;

  final int expectedPermissionCount;

  final int actualPermissionCount;

  PermissionParityResult._({
    required this.isAccountEligible,

    required Set<UserRole> missingRoles,

    required Set<UserRole> unexpectedRoles,

    required Set<RolePermissionAssignment>
        missingAssignments,

    required Set<RolePermissionAssignment>
        unexpectedAssignments,

    required Set<UserPermission>
        missingPermissions,

    required Set<UserPermission>
        unexpectedPermissions,

    required this.expectedAssignmentCount,

    required this.actualAssignmentCount,

    required this.expectedPermissionCount,

    required this.actualPermissionCount,
  })  : missingRoles =
            Set<UserRole>.unmodifiable(
          missingRoles,
        ),
        unexpectedRoles =
            Set<UserRole>.unmodifiable(
          unexpectedRoles,
        ),
        missingAssignments =
            Set<RolePermissionAssignment>
                .unmodifiable(
          missingAssignments,
        ),
        unexpectedAssignments =
            Set<RolePermissionAssignment>
                .unmodifiable(
          unexpectedAssignments,
        ),
        missingPermissions =
            Set<UserPermission>.unmodifiable(
          missingPermissions,
        ),
        unexpectedPermissions =
            Set<UserPermission>.unmodifiable(
          unexpectedPermissions,
        );

  // ==========================================
  // PARITY STATUS
  // ==========================================

  bool get hasRoleParity =>
      missingRoles.isEmpty &&
      unexpectedRoles.isEmpty;

  bool get hasAssignmentParity =>
      missingAssignments.isEmpty &&
      unexpectedAssignments.isEmpty;

  bool get hasEffectivePermissionParity =>
      missingPermissions.isEmpty &&
      unexpectedPermissions.isEmpty;

  bool get isMatched =>
      isAccountEligible &&
      hasRoleParity &&
      hasAssignmentParity &&
      hasEffectivePermissionParity;

  bool get isMismatched =>
      !isMatched;

  // ==========================================
  // MISMATCH COUNTS
  // ==========================================

  int get missingRoleCount =>
      missingRoles.length;

  int get unexpectedRoleCount =>
      unexpectedRoles.length;

  int get missingAssignmentCount =>
      missingAssignments.length;

  int get unexpectedAssignmentCount =>
      unexpectedAssignments.length;

  int get missingPermissionCount =>
      missingPermissions.length;

  int get unexpectedPermissionCount =>
      unexpectedPermissions.length;

  // ==========================================
  // STRUCTURED VALIDATION ERRORS
  // ==========================================

  Set<PermissionParityError> get errors {
    return Set<PermissionParityError>
        .unmodifiable(
      {
        if (!isAccountEligible)
          PermissionParityError
              .accountNotEligible,

        if (missingRoles.isNotEmpty)
          PermissionParityError
              .missingRoles,

        if (unexpectedRoles.isNotEmpty)
          PermissionParityError
              .unexpectedRoles,

        if (missingAssignments.isNotEmpty)
          PermissionParityError
              .missingAssignments,

        if (unexpectedAssignments.isNotEmpty)
          PermissionParityError
              .unexpectedAssignments,

        if (missingPermissions.isNotEmpty)
          PermissionParityError
              .missingPermissions,

        if (unexpectedPermissions.isNotEmpty)
          PermissionParityError
              .unexpectedPermissions,
      },
    );
  }
}

class PermissionParityValidator {
  PermissionParityValidator._();

  static PermissionParityResult validate({
    required UserAccessProfile profile,

    required PermissionAssignmentSnapshot
        snapshot,
  }) {
    // ========================================
    // STEP 1
    // Determine account eligibility.
    // ========================================

    final isAccountEligible =
        profile.isEligibleForAccess;

    // ========================================
    // STEP 2
    // Build expected local role set.
    //
    // Ineligible accounts must not retain
    // any effective role permissions.
    // ========================================

    final expectedRoles =
        isAccountEligible
            ? profile.roles
            : <UserRole>{};

    // ========================================
    // STEP 3
    // Build exact expected role assignments
    // from the approved Flutter matrix.
    // ========================================

    final expectedAssignments =
        <RolePermissionAssignment>{};

    for (final role in expectedRoles) {
      final permissions =
          RolePermissionMatrix.permissionsFor(
        role,
      );

      for (final permission in permissions) {
        expectedAssignments.add(
          RolePermissionAssignment(
            role: role,
            permission: permission,
          ),
        );
      }
    }

    // ========================================
    // STEP 4
    // Build expected effective permission union.
    // ========================================

    final expectedPermissions =
        RolePermissionMatrix
            .permissionsForRoles(
      expectedRoles,
    );

    // ========================================
    // STEP 5
    // Read actual server snapshot.
    // ========================================

    final actualRoles =
        snapshot.roles;

    final actualAssignments =
        snapshot.assignments;

    final actualPermissions =
        snapshot.effectivePermissions;

    // ========================================
    // STEP 6
    // Compare roles.
    // ========================================

    final missingRoles =
        expectedRoles.difference(
      actualRoles,
    );

    final unexpectedRoles =
        actualRoles.difference(
      expectedRoles,
    );

    // ========================================
    // STEP 7
    // Compare exact role-permission mappings.
    // ========================================

    final missingAssignments =
        expectedAssignments.difference(
      actualAssignments,
    );

    final unexpectedAssignments =
        actualAssignments.difference(
      expectedAssignments,
    );

    // ========================================
    // STEP 8
    // Compare effective permission unions.
    // ========================================

    final missingPermissions =
        expectedPermissions.difference(
      actualPermissions,
    );

    final unexpectedPermissions =
        actualPermissions.difference(
      expectedPermissions,
    );

    // ========================================
    // STEP 9
    // Return immutable validation result.
    // ========================================

    return PermissionParityResult._(
      isAccountEligible:
          isAccountEligible,

      missingRoles:
          missingRoles,

      unexpectedRoles:
          unexpectedRoles,

      missingAssignments:
          missingAssignments,

      unexpectedAssignments:
          unexpectedAssignments,

      missingPermissions:
          missingPermissions,

      unexpectedPermissions:
          unexpectedPermissions,

      expectedAssignmentCount:
          expectedAssignments.length,

      actualAssignmentCount:
          actualAssignments.length,

      expectedPermissionCount:
          expectedPermissions.length,

      actualPermissionCount:
          actualPermissions.length,
    );
  }
}
