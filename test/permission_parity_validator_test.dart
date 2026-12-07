import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/role_permission_assignment.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/security/permission_assignment_parser.dart';
import 'package:upp_one/core/security/permission_parity_validator.dart';

// ============================================
// INDEPENDENT APPROVED MATRIX REFERENCE
// ============================================

const modules = [
  'dashboard',
  'correspondence',
  'documents',
  'tasks',
  'projects',
  'finance',
  'activities',
  'reports',
  'accounts',
  'settings',
  'audit',
];

const actions = [
  'view',
  'create',
  'update',
  'assign',
  'review',
  'approve',
  'archive',
  'restore',
  'export',
  'manage',
];

const roleReference = <UserRole, List<String>>{
  UserRole.systemAdmin: [
    'view',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    'view create update manage',
    'view manage',
    'view export',
  ],

  UserRole.management: [
    'view',
    'view review approve',
    'view review approve',
    'view assign review',
    'view review approve',
    'view review approve',
    'view review approve',
    'view review approve export',
    'view',
    '',
    'view',
  ],

  UserRole.unitHead: [
    'view',
    'view assign review approve archive export',
    'view review assign approve archive export manage',
    'view create update assign review approve',
    'view assign review approve',
    'view review approve',
    'view create update review approve',
    'view review export approve',
    'view',
    'view manage',
    'view',
  ],

  UserRole.technicalOfficer: [
    'view',
    'view create update',
    'view create update export review',
    'view update',
    'view create update export',
    'view update',
    'view create update',
    'view create update export',
    '',
    '',
    '',
  ],

  UserRole.administration: [
    'view',
    'view create update archive export',
    'view create update archive export',
    'view update',
    'view',
    '',
    'view create update',
    'view create update export',
    '',
    '',
    '',
  ],

  UserRole.finance: [
    'view',
    'view',
    'view create update review export',
    'view update',
    'view',
    'view create update review export',
    'view',
    'view create update review export',
    '',
    '',
    '',
  ],

  UserRole.operationalSupport: [
    'view',
    'view update',
    'view',
    'view update',
    '',
    '',
    'view',
    '',
    '',
    '',
    '',
  ],

  UserRole.viewer: [
    'view',
    'view',
    'view',
    'view',
    'view',
    '',
    'view',
    'view',
    '',
    '',
    '',
  ],
};

const expectedRoleCounts = <UserRole, int>{
  UserRole.systemAdmin: 9,
  UserRole.management: 25,
  UserRole.unitHead: 40,
  UserRole.technicalOfficer: 24,
  UserRole.administration: 21,
  UserRole.finance: 21,
  UserRole.operationalSupport: 7,
  UserRole.viewer: 7,
};

const originalRoles = <UserRole>{
  UserRole.systemAdmin,
  UserRole.technicalOfficer,
};

// ============================================
// TEST HELPERS
// ============================================

UserPermission permission(String code) {
  return UserPermission.fromCode(code)!;
}

RolePermissionAssignment mapping(
  UserRole role,
  String code,
) {
  return RolePermissionAssignment(
    role: role,
    permission: permission(code),
  );
}

UserAccessProfile profile(
  Set<UserRole> roles, {
  UserAccessStatus status =
      UserAccessStatus.active,
}) {
  return UserAccessProfile(
    userId: 'test-user-001',
    roles: roles,
    status: status,
  );
}

Set<RolePermissionAssignment> referenceFor(
  Set<UserRole> roles,
) {
  final result =
      <RolePermissionAssignment>{};

  for (final role in roles) {
    final values = roleReference[role]!;

    for (var i = 0;
        i < modules.length;
        i++) {
      final module = modules[i];

      final allowedActions = values[i];

      if (allowedActions.isEmpty) {
        continue;
      }

      for (final action
          in allowedActions.split(' ')) {
        result.add(
          mapping(
            role,
            '$module.$action',
          ),
        );
      }
    }
  }

  return result;
}

Set<UserPermission> permissionUnion(
  Set<RolePermissionAssignment> assignments,
) {
  return assignments
      .map((value) => value.permission)
      .toSet();
}

PermissionAssignmentSnapshot snapshot(
  Set<RolePermissionAssignment> assignments,
) {
  return PermissionAssignmentSnapshot(
    assignments: assignments,
  );
}

PermissionParityResult evaluate(
  Set<UserRole> roles,
  Set<RolePermissionAssignment> assignments, {
  UserAccessStatus status =
      UserAccessStatus.active,
}) {
  return PermissionParityValidator.validate(
    profile: profile(
      roles,
      status: status,
    ),
    snapshot: snapshot(assignments),
  );
}

void expectMatched(
  PermissionParityResult result, {
  required int assignmentCount,
  required int permissionCount,
}) {
  expect(result.isAccountEligible, isTrue);
  expect(result.isMatched, isTrue);
  expect(result.isMismatched, isFalse);

  expect(result.hasRoleParity, isTrue);
  expect(result.hasAssignmentParity, isTrue);

  expect(
    result.hasEffectivePermissionParity,
    isTrue,
  );

  expect(result.errors, isEmpty);

  expect(result.missingRoles, isEmpty);
  expect(result.unexpectedRoles, isEmpty);

  expect(result.missingAssignments, isEmpty);
  expect(result.unexpectedAssignments, isEmpty);

  expect(result.missingPermissions, isEmpty);
  expect(result.unexpectedPermissions, isEmpty);

  expect(
    result.expectedAssignmentCount,
    assignmentCount,
  );

  expect(
    result.actualAssignmentCount,
    assignmentCount,
  );

  expect(
    result.expectedPermissionCount,
    permissionCount,
  );

  expect(
    result.actualPermissionCount,
    permissionCount,
  );
}

void expectMismatch(
  PermissionParityResult result,
) {
  expect(result.isMatched, isFalse);
  expect(result.isMismatched, isTrue);
  expect(result.errors, isNotEmpty);
}

void expectExactDifferences(
  PermissionParityResult result,
  Set<RolePermissionAssignment> expected,
  Set<RolePermissionAssignment> actual,
) {
  final expectedRoles = expected
      .map((value) => value.role)
      .toSet();

  final actualRoles = actual
      .map((value) => value.role)
      .toSet();

  final expectedPermissions =
      permissionUnion(expected);

  final actualPermissions =
      permissionUnion(actual);

  expect(
    result.missingRoles,
    expectedRoles.difference(actualRoles),
  );

  expect(
    result.unexpectedRoles,
    actualRoles.difference(expectedRoles),
  );

  expect(
    result.missingAssignments,
    expected.difference(actual),
  );

  expect(
    result.unexpectedAssignments,
    actual.difference(expected),
  );

  expect(
    result.missingPermissions,
    expectedPermissions.difference(
      actualPermissions,
    ),
  );

  expect(
    result.unexpectedPermissions,
    actualPermissions.difference(
      expectedPermissions,
    ),
  );

  expect(
    result.expectedAssignmentCount,
    expected.length,
  );

  expect(
    result.actualAssignmentCount,
    actual.length,
  );

  expect(
    result.expectedPermissionCount,
    expectedPermissions.length,
  );

  expect(
    result.actualPermissionCount,
    actualPermissions.length,
  );

  expect(
    result.missingRoleCount,
    result.missingRoles.length,
  );

  expect(
    result.unexpectedRoleCount,
    result.unexpectedRoles.length,
  );

  expect(
    result.missingAssignmentCount,
    result.missingAssignments.length,
  );

  expect(
    result.unexpectedAssignmentCount,
    result.unexpectedAssignments.length,
  );

  expect(
    result.missingPermissionCount,
    result.missingPermissions.length,
  );

  expect(
    result.unexpectedPermissionCount,
    result.unexpectedPermissions.length,
  );
}

PermissionParityResult diagnosticResult() {
  final actual = referenceFor({
    UserRole.technicalOfficer,
  });

  actual
    ..remove(
      mapping(
        UserRole.technicalOfficer,
        'projects.update',
      ),
    )
    ..add(
      mapping(
        UserRole.unitHead,
        'projects.approve',
      ),
    );

  return evaluate(
    originalRoles,
    actual,
  );
}

// ============================================
// AUTOMATED TESTS
// ============================================

void main() {
  // ==========================================
  // GROUP A
  // Valid permission parity
  // 10 tests
  // ==========================================

  group('A - Valid permission parity', () {
    for (final entry
        in expectedRoleCounts.entries) {
      test(
        'Single role matches: ${entry.key.code}',
        () {
          final roles = {entry.key};

          final expected =
              referenceFor(roles);

          expect(
            expected.length,
            entry.value,
          );

          final result = evaluate(
            roles,
            expected,
          );

          expectMatched(
            result,
            assignmentCount: entry.value,
            permissionCount: entry.value,
          );
        },
      );
    }

    test(
      'A09 - original two-role account matches',
      () {
        final expected =
            referenceFor(originalRoles);

        final result = evaluate(
          originalRoles,
          expected,
        );

        expectMatched(
          result,
          assignmentCount: 33,
          permissionCount: 32,
        );
      },
    );

    test(
      'A10 - all eight roles match full matrix',
      () {
        final roles =
            UserRole.values.toSet();

        expect(roles, hasLength(8));

        final expected =
            referenceFor(roles);

        expect(expected, hasLength(154));

        expect(
          permissionUnion(expected),
          hasLength(56),
        );

        final result = evaluate(
          roles,
          expected,
        );

        expectMatched(
          result,
          assignmentCount: 154,
          permissionCount: 56,
        );
      },
    );
  });

  // ==========================================
  // GROUP B
  // Missing and unexpected permissions
  // 8 tests
  // ==========================================

  group('B - Permission differences', () {
    test(
      'B01 - missing unique permission',
      () {
        final expected =
            referenceFor(originalRoles);

        final removed = mapping(
          UserRole.technicalOfficer,
          'projects.update',
        );

        final actual = {...expected}
          ..remove(removed);

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(result.hasRoleParity, isTrue);
        expect(result.hasAssignmentParity, isFalse);

        expect(
          result.hasEffectivePermissionParity,
          isFalse,
        );

        expect(
          result.missingAssignments,
          {removed},
        );

        expect(
          result.missingPermissions,
          {permission('projects.update')},
        );

        expect(
          result.errors,
          {
            PermissionParityError.missingAssignments,
            PermissionParityError.missingPermissions,
          },
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'B02 - unexpected approval permission',
      () {
        final expected =
            referenceFor(originalRoles);

        final added = mapping(
          UserRole.technicalOfficer,
          'projects.approve',
        );

        final actual = {...expected}
          ..add(added);

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.unexpectedAssignments,
          {added},
        );

        expect(
          result.unexpectedPermissions,
          {permission('projects.approve')},
        );

        expect(
          result.errors,
          {
            PermissionParityError.unexpectedAssignments,
            PermissionParityError.unexpectedPermissions,
          },
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'B03 - missing shared dashboard mapping',
      () {
        final expected =
            referenceFor(originalRoles);

        final removed = mapping(
          UserRole.systemAdmin,
          'dashboard.view',
        );

        final actual = {...expected}
          ..remove(removed);

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(result.hasRoleParity, isTrue);

        expect(
          result.hasEffectivePermissionParity,
          isTrue,
        );

        expect(
          result.hasAssignmentParity,
          isFalse,
        );

        expect(
          result.missingAssignments,
          {removed},
        );

        expect(result.missingPermissions, isEmpty);

        expect(
          result.errors,
          {
            PermissionParityError.missingAssignments,
          },
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'B04 - unexpected mapping with existing union',
      () {
        final expected =
            referenceFor(originalRoles);

        final added = mapping(
          UserRole.systemAdmin,
          'projects.update',
        );

        final actual = {...expected}
          ..add(added);

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(result.hasRoleParity, isTrue);

        expect(
          result.hasEffectivePermissionParity,
          isTrue,
        );

        expect(
          result.hasAssignmentParity,
          isFalse,
        );

        expect(
          result.unexpectedAssignments,
          {added},
        );

        expect(
          result.unexpectedPermissions,
          isEmpty,
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'B05 - rejects unregistered restore mapping',
      () {
        final expected =
            referenceFor(originalRoles);

        final added = mapping(
          UserRole.systemAdmin,
          'dashboard.restore',
        );

        final actual = {...expected}
          ..add(added);

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.unexpectedAssignments,
          {added},
        );

        expect(
          result.unexpectedPermissions,
          {permission('dashboard.restore')},
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'B06 - detects multiple missing mappings',
      () {
        final expected =
            referenceFor(originalRoles);

        final removed = {
          mapping(
            UserRole.technicalOfficer,
            'projects.update',
          ),
          mapping(
            UserRole.technicalOfficer,
            'finance.update',
          ),
        };

        final actual =
            expected.difference(removed);

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.missingAssignments,
          removed,
        );

        expect(result.missingAssignmentCount, 2);
        expect(result.missingPermissionCount, 2);

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'B07 - detects multiple unexpected mappings',
      () {
        final expected =
            referenceFor(originalRoles);

        final added = {
          mapping(
            UserRole.technicalOfficer,
            'projects.approve',
          ),
          mapping(
            UserRole.technicalOfficer,
            'finance.approve',
          ),
        };

        final actual = {
          ...expected,
          ...added,
        };

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.unexpectedAssignments,
          added,
        );

        expect(result.unexpectedAssignmentCount, 2);
        expect(result.unexpectedPermissionCount, 2);

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'B08 - rejects empty eligible snapshot',
      () {
        final expected =
            referenceFor(originalRoles);

        final result = evaluate(
          originalRoles,
          {},
        );

        expectMismatch(result);

        expect(result.isAccountEligible, isTrue);
        expect(result.missingRoleCount, 2);
        expect(result.missingAssignmentCount, 33);
        expect(result.missingPermissionCount, 32);
        expect(result.actualAssignmentCount, 0);
        expect(result.actualPermissionCount, 0);

        expectExactDifferences(
          result,
          expected,
          {},
        );
      },
    );
  });

  // ==========================================
  // GROUP C
  // Role parity
  // 6 tests
  // ==========================================

  group('C - Role differences', () {
    test(
      'C01 - detects missing system admin role',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = referenceFor({
          UserRole.technicalOfficer,
        });

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);
        expect(result.hasRoleParity, isFalse);

        expect(
          result.missingRoles,
          {UserRole.systemAdmin},
        );

        expect(result.missingAssignmentCount, 9);
        expect(result.missingPermissionCount, 8);

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'C02 - detects missing technical role',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = referenceFor({
          UserRole.systemAdmin,
        });

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.missingRoles,
          {UserRole.technicalOfficer},
        );

        expect(result.missingAssignmentCount, 24);
        expect(result.missingPermissionCount, 23);

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'C03 - detects unexpected unit head role',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = referenceFor({
          ...originalRoles,
          UserRole.unitHead,
        });

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.unexpectedRoles,
          {UserRole.unitHead},
        );

        expect(
          result.unexpectedAssignmentCount,
          40,
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'C04 - detects extra role with shared permission',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = {
          ...expected,
          mapping(
            UserRole.viewer,
            'dashboard.view',
          ),
        };

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.unexpectedRoles,
          {UserRole.viewer},
        );

        expect(result.hasRoleParity, isFalse);

        expect(
          result.hasEffectivePermissionParity,
          isTrue,
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'C05 - detects replaced role',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = referenceFor({
          UserRole.systemAdmin,
          UserRole.finance,
        });

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.missingRoles,
          {UserRole.technicalOfficer},
        );

        expect(
          result.unexpectedRoles,
          {UserRole.finance},
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'C06 - rejects completely unrelated role',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = referenceFor({
          UserRole.viewer,
        });

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(
          result.missingRoles,
          originalRoles,
        );

        expect(
          result.unexpectedRoles,
          {UserRole.viewer},
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );
  });

  // ==========================================
  // GROUP D
  // Same count, different contents
  // 6 tests
  // ==========================================

  group('D - Equal counts with wrong contents', () {
    test(
      'D01 - replaces project update with approval',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = {...expected}
          ..remove(
            mapping(
              UserRole.technicalOfficer,
              'projects.update',
            ),
          )
          ..add(
            mapping(
              UserRole.technicalOfficer,
              'projects.approve',
            ),
          );

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(result.expectedAssignmentCount, 33);
        expect(result.actualAssignmentCount, 33);
        expect(result.expectedPermissionCount, 32);
        expect(result.actualPermissionCount, 32);

        expect(result.missingAssignmentCount, 1);
        expect(result.unexpectedAssignmentCount, 1);

        expect(result.missingPermissionCount, 1);
        expect(result.unexpectedPermissionCount, 1);

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'D02 - moves permission to wrong role',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = {...expected}
          ..remove(
            mapping(
              UserRole.technicalOfficer,
              'projects.update',
            ),
          )
          ..add(
            mapping(
              UserRole.systemAdmin,
              'projects.update',
            ),
          );

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(result.hasRoleParity, isTrue);

        expect(
          result.hasEffectivePermissionParity,
          isTrue,
        );

        expect(result.hasAssignmentParity, isFalse);

        expect(result.actualAssignmentCount, 33);
        expect(result.actualPermissionCount, 32);

        expect(
          result.errors,
          {
            PermissionParityError.missingAssignments,
            PermissionParityError.unexpectedAssignments,
          },
        );

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'D03 - swaps two permissions between roles',
      () {
        final expected =
            referenceFor(originalRoles);

        final actual = {...expected}
          ..remove(
            mapping(
              UserRole.systemAdmin,
              'accounts.manage',
            ),
          )
          ..remove(
            mapping(
              UserRole.technicalOfficer,
              'projects.update',
            ),
          )
          ..add(
            mapping(
              UserRole.technicalOfficer,
              'accounts.manage',
            ),
          )
          ..add(
            mapping(
              UserRole.systemAdmin,
              'projects.update',
            ),
          );

        final result = evaluate(
          originalRoles,
          actual,
        );

        expectMismatch(result);

        expect(result.actualAssignmentCount, 33);
        expect(result.actualPermissionCount, 32);

        expect(result.hasRoleParity, isTrue);

        expect(
          result.hasEffectivePermissionParity,
          isTrue,
        );

        expect(result.hasAssignmentParity, isFalse);

        expect(result.missingAssignmentCount, 2);
        expect(result.unexpectedAssignmentCount, 2);

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'D04 - replaces role with equal-size role',
      () {
        final roles = {
          UserRole.administration,
        };

        final expected =
            referenceFor(roles);

        final actual = referenceFor({
          UserRole.finance,
        });

        final result = evaluate(
          roles,
          actual,
        );

        expectMismatch(result);

        expect(result.expectedAssignmentCount, 21);
        expect(result.actualAssignmentCount, 21);

        expect(result.hasRoleParity, isFalse);

        expectExactDifferences(
          result,
          expected,
          actual,
        );
      },
    );

    test(
      'D05 - rejects parsed unauthorized mapping',
      () {
        final roles = {
          UserRole.technicalOfficer,
        };

        final expected =
            referenceFor(roles);

        final rows = [
          for (final item in expected)
            {
              'role_code': item.roleCode,
              'permission_code':
                  item.permissionCode ==
                          'projects.update'
                      ? 'projects.approve'
                      : item.permissionCode,
            },
        ];

        final parsed =
            PermissionAssignmentParser.parse(
          rows,
        );

        final result =
            PermissionParityValidator.validate(
          profile: profile(roles),
          snapshot: parsed,
        );

        expectMismatch(result);

        expect(
          result.expectedAssignmentCount,
          24,
        );

        expect(
          result.actualAssignmentCount,
          24,
        );

        expect(
          result.unexpectedPermissions,
          {permission('projects.approve')},
        );

        expectExactDifferences(
          result,
          expected,
          parsed.assignments,
        );
      },
    );

    test(
      'D06 - valid reversed row order still matches',
      () {
        final expected =
            referenceFor(originalRoles);

        final rows = [
          for (final item in expected)
            {
              'role_code': item.roleCode,
              'permission_code':
                  item.permissionCode,
            },
        ];

        final parsed =
            PermissionAssignmentParser.parse(
          rows.reversed.toList(),
        );

        final result =
            PermissionParityValidator.validate(
          profile: profile(originalRoles),
          snapshot: parsed,
        );

        expectMatched(
          result,
          assignmentCount: 33,
          permissionCount: 32,
        );
      },
    );
  });

  // ==========================================
  // GROUP E
  // Ineligible accounts
  // 8 tests
  // ==========================================

  group('E - Account eligibility', () {
    const deniedStatuses = [
      UserAccessStatus.inactive,
      UserAccessStatus.suspended,
      UserAccessStatus.pending,
    ];

    for (final status in deniedStatuses) {
      test(
        '${status.code} with empty snapshot',
        () {
          final result = evaluate(
            originalRoles,
            {},
            status: status,
          );

          expectMismatch(result);

          expect(
            result.isAccountEligible,
            isFalse,
          );

          expect(result.hasRoleParity, isTrue);
          expect(result.hasAssignmentParity, isTrue);

          expect(
            result.hasEffectivePermissionParity,
            isTrue,
          );

          expect(
            result.errors,
            {
              PermissionParityError.accountNotEligible,
            },
          );

          expect(result.expectedAssignmentCount, 0);
          expect(result.expectedPermissionCount, 0);
        },
      );

      test(
        '${status.code} with all role mappings',
        () {
          final allRoles =
              UserRole.values.toSet();

          final actual =
              referenceFor(allRoles);

          final result = evaluate(
            allRoles,
            actual,
            status: status,
          );

          expectMismatch(result);

          expect(
            result.isAccountEligible,
            isFalse,
          );

          expect(result.expectedAssignmentCount, 0);
          expect(result.actualAssignmentCount, 154);
          expect(result.expectedPermissionCount, 0);
          expect(result.actualPermissionCount, 56);

          expect(result.unexpectedRoleCount, 8);
          expect(result.unexpectedAssignmentCount, 154);
          expect(result.unexpectedPermissionCount, 56);

          expect(
            result.errors,
            {
              PermissionParityError.accountNotEligible,
              PermissionParityError.unexpectedRoles,
              PermissionParityError.unexpectedAssignments,
              PermissionParityError.unexpectedPermissions,
            },
          );

          expectExactDifferences(
            result,
            {},
            actual,
          );
        },
      );
    }

    test(
      'E07 - active without roles and empty snapshot',
      () {
        final result = evaluate(
          {},
          {},
        );

        expectMismatch(result);

        expect(
          result.isAccountEligible,
          isFalse,
        );

        expect(
          result.errors,
          {
            PermissionParityError.accountNotEligible,
          },
        );
      },
    );

    test(
      'E08 - active without roles but server mappings',
      () {
        final actual =
            referenceFor(originalRoles);

        final result = evaluate(
          {},
          actual,
        );

        expectMismatch(result);

        expect(
          result.isAccountEligible,
          isFalse,
        );

        expect(result.unexpectedRoleCount, 2);
        expect(result.unexpectedAssignmentCount, 33);
        expect(result.unexpectedPermissionCount, 32);

        expectExactDifferences(
          result,
          {},
          actual,
        );
      },
    );
  });

  // ==========================================
  // GROUP F
  // Immutable validation results
  // 8 tests
  // ==========================================

  group('F - Immutable validation results', () {
    test(
      'F01 - missing roles are immutable',
      () {
        final result = diagnosticResult();

        expect(
          result.missingRoles,
          {UserRole.systemAdmin},
        );

        expect(
          () => result.missingRoles.clear(),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test(
      'F02 - unexpected roles are immutable',
      () {
        final result = diagnosticResult();

        expect(
          result.unexpectedRoles,
          {UserRole.unitHead},
        );

        expect(
          () => result.unexpectedRoles.clear(),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test(
      'F03 - missing assignments are immutable',
      () {
        final result = diagnosticResult();

        expect(
          result.missingAssignments,
          isNotEmpty,
        );

        expect(
          () => result.missingAssignments.clear(),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test(
      'F04 - unexpected assignments are immutable',
      () {
        final result = diagnosticResult();

        expect(
          result.unexpectedAssignments,
          isNotEmpty,
        );

        expect(
          () => result.unexpectedAssignments.clear(),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test(
      'F05 - missing permissions are immutable',
      () {
        final result = diagnosticResult();

        expect(
          result.missingPermissions,
          isNotEmpty,
        );

        expect(
          () => result.missingPermissions.clear(),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test(
      'F06 - unexpected permissions are immutable',
      () {
        final result = diagnosticResult();

        expect(
          result.unexpectedPermissions,
          isNotEmpty,
        );

        expect(
          () => result.unexpectedPermissions.clear(),
          throwsA(isA<UnsupportedError>()),
        );
      },
    );

    test(
      'F07 - error set is immutable',
      () {
        final result = diagnosticResult();

        expect(result.errors, isNotEmpty);

        expect(
          () => result.errors.clear(),
          throwsA(isA<UnsupportedError>()),
        );

        expectMismatch(result);
      },
    );

    test(
      'F08 - isolates source collections',
      () {
        final roles = {...originalRoles};

        final source =
            referenceFor(originalRoles);

        final expected = {...source};

        final result = evaluate(
          roles,
          source,
        );

        roles.clear();
        source.clear();

        expectMatched(
          result,
          assignmentCount: 33,
          permissionCount: 32,
        );

        expectExactDifferences(
          result,
          expected,
          expected,
        );
      },
    );
  });

  // ==========================================
  // GROUP G
  // Exhaustive single-role mutation tests
  //
  // 8 roles x 11 modules x 10 actions
  // = 880 tests
  //
  // Approved mapping: remove it.
  // Unapproved mapping: insert it.
  // Every mutation must be rejected.
  // ==========================================

  group('G - Exhaustive mapping mutations', () {
    for (final role in roleReference.keys) {
      for (final module in modules) {
        for (final action in actions) {
          final code = '$module.$action';

          test(
            '${role.code}:$code mutation',
            () {
              final roles = {role};

              final expected =
                  referenceFor(roles);

              final target =
                  mapping(role, code);

              final actual = {...expected};

              final wasApproved =
                  expected.contains(target);

              if (wasApproved) {
                actual.remove(target);
              } else {
                actual.add(target);
              }

              final result = evaluate(
                roles,
                actual,
              );

              expectMismatch(result);

              expect(
                result.isAccountEligible,
                isTrue,
              );

              expect(
                result.hasAssignmentParity,
                isFalse,
              );

              expect(
                result.hasEffectivePermissionParity,
                isFalse,
              );

              expect(
                result.hasRoleParity,
                isTrue,
              );

              if (wasApproved) {
                expect(
                  result.missingAssignments,
                  {target},
                );

                expect(
                  result.missingPermissions,
                  {target.permission},
                );

                expect(
                  result.unexpectedAssignments,
                  isEmpty,
                );

                expect(
                  result.errors,
                  {
                    PermissionParityError
                        .missingAssignments,
                    PermissionParityError
                        .missingPermissions,
                  },
                );
              } else {
                expect(
                  result.unexpectedAssignments,
                  {target},
                );

                expect(
                  result.unexpectedPermissions,
                  {target.permission},
                );

                expect(
                  result.missingAssignments,
                  isEmpty,
                );

                expect(
                  result.errors,
                  {
                    PermissionParityError
                        .unexpectedAssignments,
                    PermissionParityError
                        .unexpectedPermissions,
                  },
                );
              }

              expectExactDifferences(
                result,
                expected,
                actual,
              );
            },
          );
        }
      }
    }
  });

  // ==========================================
  // GROUP H
  // Exhaustive multi-role parity
  //
  // 2^8 - 1 = 255 nonempty subsets
  //
  // Each test performs three validations:
  // 1. Exact approved snapshot.
  // 2. Snapshot with missing mapping.
  // 3. Snapshot with extra mapping.
  // ==========================================

  group('H - Exhaustive role combinations', () {
    final allRoles =
        roleReference.keys.toList();

    for (var mask = 1;
        mask < 256;
        mask++) {
      final selectedRoles = <UserRole>{
        for (var index = 0;
            index < allRoles.length;
            index++)
          if ((mask & (1 << index)) != 0)
            allRoles[index],
      };

      test(
        'Combination $mask: '
        '${selectedRoles.map((r) => r.code).join("+")}',
        () {
          final expected =
              referenceFor(selectedRoles);

          final expectedPermissions =
              permissionUnion(expected);

          final expectedCount =
              selectedRoles.fold<int>(
            0,
            (count, role) =>
                count + expectedRoleCounts[role]!,
          );

          expect(
            expected.length,
            expectedCount,
          );

          // 1. Correct snapshot must match.

          final valid = evaluate(
            selectedRoles,
            expected,
          );

          expectMatched(
            valid,
            assignmentCount: expectedCount,
            permissionCount:
                expectedPermissions.length,
          );

          // 2. Remove a dashboard mapping.
          //
          // For multiple roles, dashboard.view
          // remains in the effective union.

          final targetRole =
              selectedRoles.first;

          final removed = mapping(
            targetRole,
            'dashboard.view',
          );

          final missing = {...expected}
            ..remove(removed);

          final missingResult = evaluate(
            selectedRoles,
            missing,
          );

          expectMismatch(missingResult);

          expect(
            missingResult.missingAssignments,
            {removed},
          );

          expect(
            missingResult.hasAssignmentParity,
            isFalse,
          );

          expect(
            missingResult.hasRoleParity,
            isTrue,
          );

          if (selectedRoles.length > 1) {
            expect(
              missingResult
                  .hasEffectivePermissionParity,
              isTrue,
            );

            expect(
              missingResult.missingPermissions,
              isEmpty,
            );
          } else {
            expect(
              missingResult
                  .hasEffectivePermissionParity,
              isFalse,
            );

            expect(
              missingResult.missingPermissions,
              {permission('dashboard.view')},
            );
          }

          expectExactDifferences(
            missingResult,
            expected,
            missing,
          );

          // 3. Add a globally unapproved mapping.

          final added = mapping(
            targetRole,
            'dashboard.restore',
          );

          final extra = {...expected}
            ..add(added);

          final extraResult = evaluate(
            selectedRoles,
            extra,
          );

          expectMismatch(extraResult);

          expect(
            extraResult.unexpectedAssignments,
            {added},
          );

          expect(
            extraResult.unexpectedPermissions,
            {permission('dashboard.restore')},
          );

          expect(
            extraResult.hasRoleParity,
            isTrue,
          );

          expect(
            extraResult.hasAssignmentParity,
            isFalse,
          );

          expect(
            extraResult
                .hasEffectivePermissionParity,
            isFalse,
          );

          expectExactDifferences(
            extraResult,
            expected,
            extra,
          );
        },
      );
    }
  });
}
