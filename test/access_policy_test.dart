import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/security/role_permission_matrix.dart';
import 'package:upp_one/core/security/access_policy.dart';

const userId = 'test-user-a';

const dashboardView = UserPermission(
  module: AccessModule.dashboard,
  action: AccessAction.view,
);

const projectUpdate = UserPermission(
  module: AccessModule.projects,
  action: AccessAction.update,
);

const accountManage = UserPermission(
  module: AccessModule.accounts,
  action: AccessAction.manage,
);

const financeUpdate = UserPermission(
  module: AccessModule.finance,
  action: AccessAction.update,
);

UserAccessProfile createProfile({
  Set<UserRole> roles = const {
    UserRole.technicalOfficer,
  },
  UserAccessStatus status =
      UserAccessStatus.active,
  String id = userId,
}) {
  return UserAccessProfile(
    userId: id,
    roles: roles,
    status: status,
  );
}

AccessPolicy createPolicy({
  Set<UserRole> roles = const {
    UserRole.technicalOfficer,
  },
  UserAccessStatus status =
      UserAccessStatus.active,
  String? currentId = userId,
  bool authenticated = true,
  bool verified = true,
}) {
  return AccessPolicy(
    currentUserId: currentId,
    isAuthenticated: authenticated,
    isProfileVerified: verified,
    profile: createProfile(
      roles: roles,
      status: status,
    ),
  );
}

void main() {
  group('Role Permission Matrix', () {
    test('All roles have explicit permissions', () {
      for (final role in UserRole.values) {
        expect(
          RolePermissionMatrix.permissionsFor(role),
          isNotEmpty,
        );
      }
    });

    test('All roles can view dashboard', () {
      for (final role in UserRole.values) {
        expect(
          RolePermissionMatrix.allows(
            role: role,
            permission: dashboardView,
          ),
          isTrue,
        );
      }
    });

    test('System administrator can manage accounts', () {
      expect(
        RolePermissionMatrix.allows(
          role: UserRole.systemAdmin,
          permission: accountManage,
        ),
        isTrue,
      );
    });

    test('System administrator has no implicit project access',
        () {
      final permissions =
          RolePermissionMatrix.permissionsFor(
        UserRole.systemAdmin,
      );

      expect(
        permissions.any(
          (p) => p.module == AccessModule.projects,
        ),
        isFalse,
      );
    });

    test('Technical officer can update projects', () {
      expect(
        RolePermissionMatrix.allows(
          role: UserRole.technicalOfficer,
          permission: projectUpdate,
        ),
        isTrue,
      );
    });

    test('Technical officer cannot manage accounts', () {
      expect(
        RolePermissionMatrix.allows(
          role: UserRole.technicalOfficer,
          permission: accountManage,
        ),
        isFalse,
      );
    });

    test('Finance role can update finance records', () {
      expect(
        RolePermissionMatrix.allows(
          role: UserRole.finance,
          permission: financeUpdate,
        ),
        isTrue,
      );
    });

    test('Administration can register and archive letters', () {
      for (final action in [
        AccessAction.create,
        AccessAction.archive,
      ]) {
        expect(
          RolePermissionMatrix.allows(
            role: UserRole.administration,
            permission: UserPermission(
              module: AccessModule.correspondence,
              action: action,
            ),
          ),
          isTrue,
        );
      }
    });

    test('Unit head can assign tasks', () {
      expect(
        RolePermissionMatrix.allows(
          role: UserRole.unitHead,
          permission: const UserPermission(
            module: AccessModule.tasks,
            action: AccessAction.assign,
          ),
        ),
        isTrue,
      );
    });

    test('Operational support cannot access finance', () {
      final permissions =
          RolePermissionMatrix.permissionsFor(
        UserRole.operationalSupport,
      );

      expect(
        permissions.any(
          (p) => p.module == AccessModule.finance,
        ),
        isFalse,
      );
    });

    test('Viewer permissions are read only', () {
      final permissions =
          RolePermissionMatrix.permissionsFor(
        UserRole.viewer,
      );

      expect(
        permissions.every(
          (p) => p.action == AccessAction.view,
        ),
        isTrue,
      );
    });

        test('Approval and restore follow approved matrix', () {
      for (final role in UserRole.values) {
        for (final module in AccessModule.values) {
          final approvalAllowed =
              (role == UserRole.unitHead &&
                  {
                    AccessModule.correspondence,
                    AccessModule.documents,
                    AccessModule.tasks,
                    AccessModule.projects,
                    AccessModule.finance,
                    AccessModule.activities,
                    AccessModule.reports,
                  }.contains(module)) ||
              (role == UserRole.management &&
                  {
                    AccessModule.correspondence,
                    AccessModule.documents,
                    AccessModule.projects,
                    AccessModule.finance,
                    AccessModule.activities,
                    AccessModule.reports,
                  }.contains(module));

          expect(
            RolePermissionMatrix.allows(
              role: role,
              permission: UserPermission(
                module: module,
                action: AccessAction.approve,
              ),
            ),
            approvalAllowed,
          );

          expect(
            RolePermissionMatrix.allows(
              role: role,
              permission: UserPermission(
                module: module,
                action: AccessAction.restore,
              ),
            ),
            isFalse,
          );
        }
      }
    });

    test('Multiple roles combine unique permissions', () {
      final permissions =
          RolePermissionMatrix.permissionsForRoles({
        UserRole.technicalOfficer,
        UserRole.systemAdmin,
      });

      final expected = {
        ...RolePermissionMatrix.permissionsFor(
          UserRole.technicalOfficer,
        ),
        ...RolePermissionMatrix.permissionsFor(
          UserRole.systemAdmin,
        ),
      };

      expect(permissions, expected);
      expect(permissions, contains(projectUpdate));
      expect(permissions, contains(accountManage));
    });

    test('Empty roles grant no permissions', () {
      expect(
        RolePermissionMatrix.permissionsForRoles(
          <UserRole>{},
        ),
        isEmpty,
      );
    });

    test('Permission matrix results are immutable', () {
      final permissions =
          RolePermissionMatrix.permissionsFor(
        UserRole.viewer,
      );

      expect(
        () => permissions.add(accountManage),
        throwsUnsupportedError,
      );

      final combined =
          RolePermissionMatrix.permissionsForRoles({
        UserRole.viewer,
      });

      expect(
        () => combined.clear(),
        throwsUnsupportedError,
      );
    });
  });

  group('Access Policy', () {
    test('Verified active user is eligible', () {
      final policy = createPolicy();

      expect(
        policy.isEligibleForAccess,
        isTrue,
      );

      expect(
        policy.evaluate(projectUpdate).isAllowed,
        isTrue,
      );
    });

    test('Unauthenticated user is denied', () {
      final policy = createPolicy(
        authenticated: false,
      );

      expect(
        policy.evaluate(dashboardView).reason,
        AccessDenialReason.unauthenticated,
      );

      expect(
        policy.effectivePermissions,
        isEmpty,
      );
    });

    test('Missing user identity is denied', () {
      for (final id in <String?>[
        null,
        '',
        '   ',
      ]) {
        final policy = createPolicy(
          currentId: id,
        );

        expect(
          policy.evaluate(dashboardView).reason,
          AccessDenialReason.unauthenticated,
        );
      }
    });

    test('Missing profile is denied', () {
      const policy = AccessPolicy(
        currentUserId: userId,
        isAuthenticated: true,
        isProfileVerified: true,
        profile: null,
      );

      expect(
        policy.evaluate(dashboardView).reason,
        AccessDenialReason.missingProfile,
      );
    });

    test('Unverified profile is denied', () {
      final policy = createPolicy(
        verified: false,
      );

      expect(
        policy.evaluate(projectUpdate).reason,
        AccessDenialReason.unverifiedProfile,
      );

      expect(
        policy.effectivePermissions,
        isEmpty,
      );
    });

    test('Mismatched identity is denied', () {
      final policy = createPolicy(
        currentId: 'different-user',
      );

      expect(
        policy.evaluate(dashboardView).reason,
        AccessDenialReason.identityMismatch,
      );

      expect(
        policy.accessibleModules,
        isEmpty,
      );
    });

    test('Inactive account is denied', () {
      for (final status in [
        UserAccessStatus.inactive,
        UserAccessStatus.suspended,
        UserAccessStatus.pending,
      ]) {
        final policy = createPolicy(
          status: status,
        );

        expect(
          policy.evaluate(dashboardView).reason,
          AccessDenialReason.inactiveAccount,
        );

        expect(
          policy.effectivePermissions,
          isEmpty,
        );
      }
    });

    test('User without roles is denied', () {
      final policy = createPolicy(
        roles: <UserRole>{},
      );

      expect(
        policy.evaluate(dashboardView).reason,
        AccessDenialReason.missingRoles,
      );
    });

        test('Unassigned permissions are denied', () {
      final policy = createPolicy();

      final decision =
          policy.evaluate(accountManage);

      expect(decision.isDenied, isTrue);

      expect(
        decision.reason,
        AccessDenialReason.permissionDenied,
      );

      expect(
        policy.allows(
          module: AccessModule.finance,
          action: AccessAction.update,
        ),
        isTrue,
      );

      expect(
        policy.allows(
          module: AccessModule.finance,
          action: AccessAction.approve,
        ),
        isFalse,
      );
    });

       test('Any permission succeeds when one is granted', () {
      final policy = createPolicy();

      expect(
        policy.evaluateAny({
          projectUpdate,
          accountManage,
        }).isAllowed,
        isTrue,
      );

      expect(
        policy.evaluateAny({
          financeUpdate,
          accountManage,
        }).isAllowed,
        isTrue,
      );

      expect(
        policy.evaluateAny({
          const UserPermission(
            module: AccessModule.finance,
            action: AccessAction.approve,
          ),
          accountManage,
        }).isDenied,
        isTrue,
      );
    });

    test('All permissions require every permission', () {
      final policy = createPolicy();

      expect(
        policy.evaluateAll({
          dashboardView,
          projectUpdate,
        }).isAllowed,
        isTrue,
      );

      expect(
        policy.evaluateAll({
          projectUpdate,
          accountManage,
        }).isDenied,
        isTrue,
      );
    });

    test('Empty permission requests are denied', () {
      final policy = createPolicy();

      expect(
        policy.evaluateAny(
          <UserPermission>{},
        ).reason,
        AccessDenialReason.emptyPermissionRequest,
      );

      expect(
        policy.evaluateAll(
          <UserPermission>{},
        ).reason,
        AccessDenialReason.emptyPermissionRequest,
      );
    });

        test('Assigned multiple roles combine permissions', () {
      final policy = createPolicy(
        roles: {
          UserRole.technicalOfficer,
          UserRole.systemAdmin,
        },
      );

      expect(
        policy.evaluateAll({
          projectUpdate,
          accountManage,
          financeUpdate,
        }).isAllowed,
        isTrue,
      );

      expect(
        policy.allows(
          module: AccessModule.finance,
          action: AccessAction.approve,
        ),
        isFalse,
      );
    });

    test('Invalid administrator profile grants no access', () {
      final policy = createPolicy(
        roles: {UserRole.systemAdmin},
        verified: false,
      );

      expect(
        policy.evaluate(accountManage).isDenied,
        isTrue,
      );

      expect(
        policy.evaluateAny({
          accountManage,
          dashboardView,
        }).isDenied,
        isTrue,
      );

      expect(
        policy.evaluateAll({
          accountManage,
        }).isDenied,
        isTrue,
      );
    });

    test('Accessible modules are accurate and immutable', () {
      final policy = createPolicy(
        roles: {UserRole.systemAdmin},
      );

      expect(
        policy.accessibleModules,
        {
          AccessModule.dashboard,
          AccessModule.accounts,
          AccessModule.settings,
          AccessModule.audit,
        },
      );

      expect(
        () => policy.accessibleModules.add(
          AccessModule.finance,
        ),
        throwsUnsupportedError,
      );

      expect(
        () => policy.effectivePermissions.add(
          financeUpdate,
        ),
        throwsUnsupportedError,
      );
    });
  });
}
