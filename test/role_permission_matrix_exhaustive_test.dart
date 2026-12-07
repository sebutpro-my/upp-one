import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/security/role_permission_matrix.dart';

// UPP ONE
// H-E3A-1I-4
// Exhaustive Permission Matrix Tests
//
// Independent reference based on the
// eight approved role permission matrices.
//
// 8 roles x 11 modules x 10 actions = 880
//
// Expected:
// 154 allowed combinations.
// 726 denied combinations.
// 56 unique permission codes.

const _approvedPermissions =
    <UserRole, Set<String>>{

  // ========================================
  // 1. SYSTEM ADMIN
  // 9 permissions
  // ========================================

  UserRole.systemAdmin: {
    'dashboard.view',

    'accounts.view',
    'accounts.create',
    'accounts.update',
    'accounts.manage',

    'settings.view',
    'settings.manage',

    'audit.view',
    'audit.export',
  },

  // ========================================
  // 2. MANAGEMENT
  // 25 permissions
  // ========================================

  UserRole.management: {
    'dashboard.view',

    'correspondence.view',
    'correspondence.review',
    'correspondence.approve',

    'documents.view',
    'documents.review',
    'documents.approve',

    'tasks.view',
    'tasks.assign',
    'tasks.review',

    'projects.view',
    'projects.review',
    'projects.approve',

    'finance.view',
    'finance.review',
    'finance.approve',

    'activities.view',
    'activities.review',
    'activities.approve',

    'reports.view',
    'reports.review',
    'reports.approve',
    'reports.export',

    'accounts.view',

    'audit.view',
  },

  // ========================================
  // 3. UNIT HEAD
  // 40 permissions
  // ========================================

  UserRole.unitHead: {
    'dashboard.view',

    'correspondence.view',
    'correspondence.assign',
    'correspondence.review',
    'correspondence.approve',
    'correspondence.archive',
    'correspondence.export',

    'documents.view',
    'documents.review',
    'documents.assign',
    'documents.approve',
    'documents.archive',
    'documents.export',
    'documents.manage',

    'tasks.view',
    'tasks.create',
    'tasks.update',
    'tasks.assign',
    'tasks.review',
    'tasks.approve',

    'projects.view',
    'projects.assign',
    'projects.review',
    'projects.approve',

    'finance.view',
    'finance.review',
    'finance.approve',

    'activities.view',
    'activities.create',
    'activities.update',
    'activities.review',
    'activities.approve',

    'reports.view',
    'reports.review',
    'reports.export',
    'reports.approve',

    'accounts.view',

    'settings.view',
    'settings.manage',

    'audit.view',
  },

  // ========================================
  // 4. TECHNICAL OFFICER
  // 24 permissions
  // ========================================

  UserRole.technicalOfficer: {
    'dashboard.view',

    'correspondence.view',
    'correspondence.create',
    'correspondence.update',

    'documents.view',
    'documents.create',
    'documents.update',
    'documents.export',
    'documents.review',

    'tasks.view',
    'tasks.update',

    'projects.view',
    'projects.create',
    'projects.update',
    'projects.export',

    'finance.view',
    'finance.update',

    'activities.view',
    'activities.create',
    'activities.update',

    'reports.view',
    'reports.create',
    'reports.update',
    'reports.export',
  },

  // ========================================
  // 5. ADMINISTRATION
  // 21 permissions
  // ========================================

  UserRole.administration: {
    'dashboard.view',

    'correspondence.view',
    'correspondence.create',
    'correspondence.update',
    'correspondence.archive',
    'correspondence.export',

    'documents.view',
    'documents.create',
    'documents.update',
    'documents.archive',
    'documents.export',

    'tasks.view',
    'tasks.update',

    'projects.view',

    'activities.view',
    'activities.create',
    'activities.update',

    'reports.view',
    'reports.create',
    'reports.update',
    'reports.export',
  },

  // ========================================
  // 6. FINANCE
  // 21 permissions
  // ========================================

  UserRole.finance: {
    'dashboard.view',

    'correspondence.view',

    'documents.view',
    'documents.create',
    'documents.update',
    'documents.review',
    'documents.export',

    'tasks.view',
    'tasks.update',

    'projects.view',

    'finance.view',
    'finance.create',
    'finance.update',
    'finance.review',
    'finance.export',

    'activities.view',

    'reports.view',
    'reports.create',
    'reports.update',
    'reports.review',
    'reports.export',
  },

  // ========================================
  // 7. OPERATIONAL SUPPORT
  // 7 permissions
  // ========================================

  UserRole.operationalSupport: {
    'dashboard.view',

    'correspondence.view',
    'correspondence.update',

    'documents.view',

    'tasks.view',
    'tasks.update',

    'activities.view',
  },

  // ========================================
  // 8. VIEWER
  // 7 permissions
  // ========================================

  UserRole.viewer: {
    'dashboard.view',
    'correspondence.view',
    'documents.view',
    'tasks.view',
    'projects.view',
    'activities.view',
    'reports.view',
  },
};

const _expectedRoleCounts = <UserRole, int>{
  UserRole.systemAdmin: 9,
  UserRole.management: 25,
  UserRole.unitHead: 40,
  UserRole.technicalOfficer: 24,
  UserRole.administration: 21,
  UserRole.finance: 21,
  UserRole.operationalSupport: 7,
  UserRole.viewer: 7,
};

void main() {
  group('Exhaustive Approved Permission Matrix', () {

    // ======================================
    // VERIFY REFERENCE MATRIX INTEGRITY
    // ======================================

    setUpAll(() {
      expect(UserRole.values.length, 8);

      expect(AccessModule.values.length, 11);

      expect(AccessAction.values.length, 10);

      expect(
        _approvedPermissions.keys.toSet(),
        UserRole.values.toSet(),
      );

      expect(
        _expectedRoleCounts.keys.toSet(),
        UserRole.values.toSet(),
      );

      final uniqueCodes = <String>{};

      var totalAllowed = 0;

      for (final role in UserRole.values) {
        final approved =
            _approvedPermissions[role]!;

        expect(
          approved.length,
          _expectedRoleCounts[role],
          reason: 'Incorrect count for ${role.name}',
        );

        totalAllowed += approved.length;

        uniqueCodes.addAll(approved);

        for (final code in approved) {
          final parsed =
              UserPermission.fromCode(code);

          expect(
            parsed,
            isNotNull,
            reason: 'Invalid reference code: $code',
          );

          expect(
            parsed?.code,
            code,
          );
        }
      }

      expect(totalAllowed, 154);

      expect(uniqueCodes.length, 56);

      final totalCombinations =
          UserRole.values.length *
          AccessModule.values.length *
          AccessAction.values.length;

      expect(totalCombinations, 880);

      expect(
        totalCombinations - totalAllowed,
        726,
      );
    });

    // ======================================
    // REGISTER ALL 880 INDIVIDUAL TESTS
    // ======================================

    for (final role in UserRole.values) {
      group(role.name, () {

        for (final module in AccessModule.values) {
          for (final action in AccessAction.values) {
            final permission = UserPermission(
              module: module,
              action: action,
            );

            final code = permission.code;

            final expected =
                _approvedPermissions[role]!
                    .contains(code);

            final expectedLabel =
                expected ? 'ALLOW' : 'DENY';

            test(
              '$code must $expectedLabel',
              () {

                // Direct permission check.

                expect(
                  RolePermissionMatrix.allows(
                    role: role,
                    permission: permission,
                  ),
                  expected,
                  reason:
                      '${role.name}: $code',
                );

                // Single-role permission set.

                final permissions =
                    RolePermissionMatrix
                        .permissionsFor(role);

                expect(
                  permissions.contains(permission),
                  expected,
                  reason:
                      '${role.name}: permission set $code',
                );

                // Verify exact approved role count.

                expect(
                  permissions.length,
                  _expectedRoleCounts[role],
                  reason:
                      '${role.name}: permission count',
                );

                // Verify exact approved permission set.

                expect(
                  permissions
                      .map((item) => item.code)
                      .toSet(),
                  _approvedPermissions[role],
                  reason:
                      '${role.name}: approved permission set',
                );

                // Verify single-role union consistency.

                final combined =
                    RolePermissionMatrix
                        .permissionsForRoles({role});

                expect(
                  combined.contains(permission),
                  expected,
                  reason:
                      '${role.name}: union $code',
                );

                expect(
                  combined,
                  permissions,
                );
              },
            );
          }
        }
      });
    }
  });
}
