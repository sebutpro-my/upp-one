import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/role_permission_assignment.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/security/permission_assignment_parser.dart';

UserPermission permission(String code) {
  return UserPermission.fromCode(code)!;
}

RolePermissionAssignment assignment({
  UserRole role = UserRole.technicalOfficer,
  String code = 'dashboard.view',
}) {
  return RolePermissionAssignment(
    role: role,
    permission: permission(code),
  );
}

Map<String, Object?> row({
  Object? role = 'technical_officer',
  Object? code = 'dashboard.view',
}) {
  return {
    'role_code': role,
    'permission_code': code,
  };
}

Matcher parseError(
  PermissionAssignmentParseError error, {
  int? rowIndex,
}) {
  return isA<PermissionAssignmentParseException>()
      .having(
        (exception) => exception.error,
        'error',
        error,
      )
      .having(
        (exception) => exception.rowIndex,
        'rowIndex',
        rowIndex,
      );
}

PermissionAssignmentSnapshot sampleSnapshot() {
  return PermissionAssignmentSnapshot(
    assignments: {
      assignment(),
      assignment(code: 'projects.update'),
      assignment(role: UserRole.systemAdmin),
      assignment(
        role: UserRole.systemAdmin,
        code: 'accounts.manage',
      ),
    },
  );
}

void main() {
  // ==========================================
  // GROUP A
  // RolePermissionAssignment model
  // 8 tests
  // ==========================================

  group('A - Assignment model', () {
    test('A01 - preserves role and permission', () {
      final value = assignment();

      expect(
        value.role,
        UserRole.technicalOfficer,
      );

      expect(
        value.permission,
        permission('dashboard.view'),
      );
    });

    test('A02 - returns correct role code', () {
      final value = assignment();

      expect(
        value.roleCode,
        'technical_officer',
      );
    });

    test('A03 - returns correct permission code', () {
      final value = assignment(
        code: 'projects.update',
      );

      expect(
        value.permissionCode,
        'projects.update',
      );
    });

    test('A04 - returns composite code', () {
      final value = assignment();

      expect(
        value.code,
        'technical_officer:dashboard.view',
      );
    });

    test('A05 - equal assignments match', () {
      final first = assignment();
      final second = assignment();

      expect(first, second);
      expect(second, first);
      expect(first.hashCode, second.hashCode);
    });

    test('A06 - different roles are not equal', () {
      final first = assignment();

      final second = assignment(
        role: UserRole.systemAdmin,
      );

      expect(first, isNot(second));
    });

    test('A07 - different permissions are not equal', () {
      final first = assignment();

      final second = assignment(
        code: 'projects.update',
      );

      expect(first, isNot(second));
    });

    test('A08 - set equality removes exact duplicates', () {
      final values = {
        assignment(),
        assignment(),
        assignment(
          role: UserRole.systemAdmin,
        ),
      };

      expect(values, hasLength(2));
    });
  });

  // ==========================================
  // GROUP B
  // PermissionAssignmentSnapshot
  // 12 tests
  // ==========================================

  group('B - Assignment snapshot', () {
    test('B01 - supports empty snapshot', () {
      final snapshot =
          PermissionAssignmentSnapshot(
        assignments: {},
      );

      expect(snapshot.isEmpty, isTrue);
      expect(snapshot.isNotEmpty, isFalse);
      expect(snapshot.assignmentCount, 0);
      expect(snapshot.effectivePermissionCount, 0);
      expect(snapshot.roles, isEmpty);
      expect(snapshot.effectivePermissions, isEmpty);
    });

    test('B02 - reports assignment count', () {
      final snapshot = sampleSnapshot();

      expect(snapshot.assignmentCount, 4);
      expect(snapshot.isNotEmpty, isTrue);
      expect(snapshot.isEmpty, isFalse);
    });

    test('B03 - returns distinct roles', () {
      final snapshot = sampleSnapshot();

      expect(
        snapshot.roles,
        {
          UserRole.technicalOfficer,
          UserRole.systemAdmin,
        },
      );
    });

    test('B04 - returns unique permission union', () {
      final snapshot = sampleSnapshot();

      expect(
        snapshot.effectivePermissions,
        {
          permission('dashboard.view'),
          permission('projects.update'),
          permission('accounts.manage'),
        },
      );

      expect(snapshot.effectivePermissionCount, 3);
    });

    test('B05 - filters permissions by technical role', () {
      final snapshot = sampleSnapshot();

      expect(
        snapshot.permissionsFor(
          UserRole.technicalOfficer,
        ),
        {
          permission('dashboard.view'),
          permission('projects.update'),
        },
      );
    });

    test('B06 - filters permissions by admin role', () {
      final snapshot = sampleSnapshot();

      expect(
        snapshot.permissionsFor(
          UserRole.systemAdmin,
        ),
        {
          permission('dashboard.view'),
          permission('accounts.manage'),
        },
      );
    });

    test('B07 - missing role returns empty set', () {
      final snapshot = sampleSnapshot();

      expect(
        snapshot.permissionsFor(
          UserRole.unitHead,
        ),
        isEmpty,
      );
    });

    test('B08 - contains requires exact role and permission', () {
      final snapshot = sampleSnapshot();

      expect(
        snapshot.contains(
          role: UserRole.technicalOfficer,
          permission: permission('projects.update'),
        ),
        isTrue,
      );

      expect(
        snapshot.contains(
          role: UserRole.systemAdmin,
          permission: permission('projects.update'),
        ),
        isFalse,
      );

      expect(
        snapshot.contains(
          role: UserRole.technicalOfficer,
          permission: permission('projects.approve'),
        ),
        isFalse,
      );
    });

    test('B09 - assignments are immutable', () {
      final snapshot = sampleSnapshot();

      expect(
        () => snapshot.assignments.add(
          assignment(code: 'projects.approve'),
        ),
        throwsA(isA<UnsupportedError>()),
      );

      expect(
        () => snapshot.assignments.clear(),
        throwsA(isA<UnsupportedError>()),
      );

      expect(snapshot.assignmentCount, 4);
    });

    test('B10 - role set is immutable', () {
      final snapshot = sampleSnapshot();

      expect(
        () => snapshot.roles.add(
          UserRole.unitHead,
        ),
        throwsA(isA<UnsupportedError>()),
      );

      expect(snapshot.roles, hasLength(2));
    });

    test('B11 - permission sets are immutable', () {
      final snapshot = sampleSnapshot();

      expect(
        () => snapshot.effectivePermissions.add(
          permission('projects.approve'),
        ),
        throwsA(isA<UnsupportedError>()),
      );

      expect(
        () => snapshot
            .permissionsFor(
              UserRole.technicalOfficer,
            )
            .clear(),
        throwsA(isA<UnsupportedError>()),
      );

      expect(snapshot.effectivePermissionCount, 3);
    });

    test('B12 - isolates original assignment set', () {
      final source = {
        assignment(),
      };

      final snapshot =
          PermissionAssignmentSnapshot(
        assignments: source,
      );

      source.add(
        assignment(code: 'projects.approve'),
      );

      source.clear();

      expect(snapshot.assignmentCount, 1);

      expect(
        snapshot.effectivePermissions,
        {
          permission('dashboard.view'),
        },
      );
    });
  });

  // ==========================================
  // GROUP C
  // Valid parser inputs
  // 10 tests
  // ==========================================

  group('C - Valid parser inputs', () {
    test('C01 - parses empty list', () {
      final snapshot =
          PermissionAssignmentParser.parse([]);

      expect(snapshot.isEmpty, isTrue);
      expect(snapshot.assignmentCount, 0);
    });

    test('C02 - parses single assignment', () {
      final snapshot =
          PermissionAssignmentParser.parse([
        row(),
      ]);

      expect(snapshot.assignmentCount, 1);

      expect(
        snapshot.assignments.single,
        assignment(),
      );
    });

    test('C03 - parses multiple assignments', () {
      final snapshot =
          PermissionAssignmentParser.parse([
        row(),
        row(code: 'projects.update'),
        row(code: 'finance.update'),
      ]);

      expect(snapshot.assignmentCount, 3);
      expect(snapshot.effectivePermissionCount, 3);
      expect(snapshot.roles, hasLength(1));
    });

    test('C04 - supports shared permissions across roles', () {
      final snapshot =
          PermissionAssignmentParser.parse([
        row(),
        row(role: 'system_admin'),
      ]);

      expect(snapshot.assignmentCount, 2);
      expect(snapshot.effectivePermissionCount, 1);
      expect(snapshot.roles, hasLength(2));
    });

    test('C05 - supports different permissions across roles', () {
      final snapshot =
          PermissionAssignmentParser.parse([
        row(code: 'projects.update'),
        row(
          role: 'system_admin',
          code: 'accounts.manage',
        ),
      ]);

      expect(snapshot.assignmentCount, 2);
      expect(snapshot.effectivePermissionCount, 2);

      expect(
        snapshot.contains(
          role: UserRole.systemAdmin,
          permission: permission('accounts.manage'),
        ),
        isTrue,
      );
    });

    test('C06 - parses all eight known role codes', () {
      final snapshot =
          PermissionAssignmentParser.parse([
        for (final role in UserRole.values)
          row(role: role.code),
      ]);

      expect(UserRole.values, hasLength(8));
      expect(snapshot.assignmentCount, 8);
      expect(snapshot.roles, hasLength(8));
      expect(snapshot.effectivePermissionCount, 1);
    });

    test('C07 - parsing is independent of row order', () {
      final source = [
        row(),
        row(code: 'projects.update'),
        row(
          role: 'system_admin',
          code: 'accounts.manage',
        ),
      ];

      final first =
          PermissionAssignmentParser.parse(
        source,
      );

      final second =
          PermissionAssignmentParser.parse(
        source.reversed.toList(),
      );

      expect(
        first.assignments,
        second.assignments,
      );

      expect(
        first.effectivePermissions,
        second.effectivePermissions,
      );
    });

    test('C08 - parsed snapshot is isolated from source', () {
      final sourceRow = row();

      final source = [
        sourceRow,
      ];

      final snapshot =
          PermissionAssignmentParser.parse(
        source,
      );

      sourceRow['role_code'] = 'unit_head';

      sourceRow['permission_code'] =
          'projects.approve';

      source.clear();

      expect(snapshot.assignmentCount, 1);

      expect(
        snapshot.assignments.single,
        assignment(),
      );
    });

    test('C09 - recognizes known but unassigned code', () {
      final snapshot =
          PermissionAssignmentParser.parse([
        row(code: 'projects.approve'),
      ]);

      expect(snapshot.assignmentCount, 1);

      expect(
        snapshot.assignments.single.permissionCode,
        'projects.approve',
      );

      // Parsing does not authorize this permission.
      // The parity validator must reject this mapping
      // for the technical officer role.
    });

    test('C10 - recognizes valid enum combination outside catalog', () {
      final snapshot =
          PermissionAssignmentParser.parse([
        row(code: 'dashboard.restore'),
      ]);

      expect(snapshot.assignmentCount, 1);

      expect(
        snapshot.assignments.single.permissionCode,
        'dashboard.restore',
      );

      // This code is not in the approved catalog.
      // Semantic parity validation must reject it.
    });
  });

  // ==========================================
  // GROUP D
  // Invalid parser inputs
  // 24 tests
  // ==========================================

  group('D - Invalid parser inputs', () {
    void reject(
      String name,
      Object? data,
      PermissionAssignmentParseError error, {
      int? rowIndex,
    }) {
      test(name, () {
        expect(
          () => PermissionAssignmentParser.parse(data),
          throwsA(
            parseError(
              error,
              rowIndex: rowIndex,
            ),
          ),
        );
      });
    }

    reject(
      'D01 - rejects null response',
      null,
      PermissionAssignmentParseError.invalidResponse,
    );

    reject(
      'D02 - rejects map response',
      row(),
      PermissionAssignmentParseError.invalidResponse,
    );

    reject(
      'D03 - rejects string response',
      'invalid response',
      PermissionAssignmentParseError.invalidResponse,
    );

    reject(
      'D04 - rejects null row',
      [null],
      PermissionAssignmentParseError.invalidRow,
      rowIndex: 0,
    );

    reject(
      'D05 - rejects string row',
      ['invalid row'],
      PermissionAssignmentParseError.invalidRow,
      rowIndex: 0,
    );

    reject(
      'D06 - rejects list row',
      [
        ['technical_officer', 'dashboard.view'],
      ],
      PermissionAssignmentParseError.invalidRow,
      rowIndex: 0,
    );

    reject(
      'D07 - rejects missing role code',
      [
        {
          'permission_code': 'dashboard.view',
        },
      ],
      PermissionAssignmentParseError.invalidRoleCode,
      rowIndex: 0,
    );

    reject(
      'D08 - rejects null role code',
      [row(role: null)],
      PermissionAssignmentParseError.invalidRoleCode,
      rowIndex: 0,
    );

    reject(
      'D09 - rejects numeric role code',
      [row(role: 123)],
      PermissionAssignmentParseError.invalidRoleCode,
      rowIndex: 0,
    );

    reject(
      'D10 - rejects empty role code',
      [row(role: '')],
      PermissionAssignmentParseError.invalidRoleCode,
      rowIndex: 0,
    );

    reject(
      'D11 - rejects role with leading whitespace',
      [row(role: ' technical_officer')],
      PermissionAssignmentParseError.invalidRoleCode,
      rowIndex: 0,
    );

    reject(
      'D12 - rejects unknown role',
      [row(role: 'super_admin')],
      PermissionAssignmentParseError.unknownRole,
      rowIndex: 0,
    );

    reject(
      'D13 - rejects uppercase role',
      [row(role: 'TECHNICAL_OFFICER')],
      PermissionAssignmentParseError.unknownRole,
      rowIndex: 0,
    );

    reject(
      'D14 - rejects missing permission code',
      [
        {
          'role_code': 'technical_officer',
        },
      ],
      PermissionAssignmentParseError.invalidPermissionCode,
      rowIndex: 0,
    );

    reject(
      'D15 - rejects null permission code',
      [row(code: null)],
      PermissionAssignmentParseError.invalidPermissionCode,
      rowIndex: 0,
    );

    reject(
      'D16 - rejects boolean permission code',
      [row(code: true)],
      PermissionAssignmentParseError.invalidPermissionCode,
      rowIndex: 0,
    );

    reject(
      'D17 - rejects empty permission code',
      [row(code: '')],
      PermissionAssignmentParseError.invalidPermissionCode,
      rowIndex: 0,
    );

    reject(
      'D18 - rejects trailing permission whitespace',
      [row(code: 'dashboard.view ')],
      PermissionAssignmentParseError.invalidPermissionCode,
      rowIndex: 0,
    );

    reject(
      'D19 - rejects unknown module',
      [row(code: 'unknown.view')],
      PermissionAssignmentParseError.unknownPermission,
      rowIndex: 0,
    );

    reject(
      'D20 - rejects unknown action',
      [row(code: 'projects.delete')],
      PermissionAssignmentParseError.unknownPermission,
      rowIndex: 0,
    );

    reject(
      'D21 - rejects uppercase permission code',
      [row(code: 'DASHBOARD.VIEW')],
      PermissionAssignmentParseError.unknownPermission,
      rowIndex: 0,
    );

    reject(
      'D22 - rejects additional code segment',
      [row(code: 'dashboard.view.extra')],
      PermissionAssignmentParseError.unknownPermission,
      rowIndex: 0,
    );

    reject(
      'D23 - rejects duplicate mapping',
      [
        row(),
        row(),
      ],
      PermissionAssignmentParseError.duplicateAssignment,
      rowIndex: 1,
    );

    reject(
      'D24 - rejects entire response with invalid later row',
      [
        row(),
        row(code: 'projects.update'),
        row(code: 'unknown.approve'),
      ],
      PermissionAssignmentParseError.unknownPermission,
      rowIndex: 2,
    );
  });

  // ==========================================
  // GROUP E
  // Exhaustive known code parsing
  //
  // 8 role codes
  // 11 module codes
  // 10 action codes
  //
  // 880 tests
  //
  // Recognition only, not authorization.
  // ==========================================

  group('E - Exhaustive known code parsing', () {
    const roleCodes = [
      'system_admin',
      'management',
      'unit_head',
      'technical_officer',
      'administration',
      'finance',
      'operational_support',
      'viewer',
    ];

    const moduleCodes = [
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

    const actionCodes = [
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

    for (final roleCode in roleCodes) {
      for (final moduleCode in moduleCodes) {
        for (final actionCode in actionCodes) {
          final permissionCode =
              '$moduleCode.$actionCode';

          test(
            '$roleCode parses $permissionCode',
            () {
              final snapshot =
                  PermissionAssignmentParser.parse([
                row(
                  role: roleCode,
                  code: permissionCode,
                ),
              ]);

              expect(
                snapshot.assignmentCount,
                1,
              );

              expect(
                snapshot.effectivePermissionCount,
                1,
              );

              final value =
                  snapshot.assignments.single;

              expect(
                value.roleCode,
                roleCode,
              );

              expect(
                value.permissionCode,
                permissionCode,
              );

              expect(
                value.code,
                '$roleCode:$permissionCode',
              );

              expect(
                value.permission.module.code,
                moduleCode,
              );

              expect(
                value.permission.action.code,
                actionCode,
              );

              expect(
                snapshot.contains(
                  role: value.role,
                  permission: value.permission,
                ),
                isTrue,
              );

              expect(
                snapshot.permissionsFor(
                  value.role,
                ),
                {value.permission},
              );
            },
          );
        }
      }
    }
  });
}
