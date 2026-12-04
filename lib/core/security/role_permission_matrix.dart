import '../models/user_role.dart';
import '../models/user_permission.dart';

class RolePermissionMatrix {
  RolePermissionMatrix._();

  static const _matrix =
      <UserRole, Map<AccessModule, Set<AccessAction>>>{
    UserRole.systemAdmin: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.accounts: {
        AccessAction.view,
        AccessAction.manage,
      },
      AccessModule.settings: {
        AccessAction.view,
        AccessAction.manage,
      },
      AccessModule.audit: {
        AccessAction.view,
      },
    },

    UserRole.management: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.assign,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.review,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.assign,
      },
      AccessModule.projects: {
        AccessAction.view,
        AccessAction.review,
      },
      AccessModule.finance: {
        AccessAction.view,
        AccessAction.review,
      },
      AccessModule.activities: {
        AccessAction.view,
        AccessAction.review,
      },
      AccessModule.reports: {
        AccessAction.view,
        AccessAction.export,
      },
      AccessModule.audit: {
        AccessAction.view,
      },
    },

    UserRole.unitHead: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.assign,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.review,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.assign,
        AccessAction.review,
      },
      AccessModule.projects: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.assign,
      },
      AccessModule.finance: {
        AccessAction.view,
      },
      AccessModule.activities: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.review,
      },
      AccessModule.reports: {
        AccessAction.view,
        AccessAction.export,
      },
    },

    UserRole.technicalOfficer: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.update,
      },
      AccessModule.projects: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
      },
      AccessModule.finance: {
        AccessAction.view,
      },
      AccessModule.activities: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
      },
      AccessModule.reports: {
        AccessAction.view,
      },
    },

    UserRole.administration: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.archive,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.archive,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.update,
      },
      AccessModule.projects: {
        AccessAction.view,
      },
      AccessModule.activities: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
      },
      AccessModule.reports: {
        AccessAction.view,
      },
    },

    UserRole.finance: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
      },
      AccessModule.documents: {
        AccessAction.view,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.update,
      },
      AccessModule.projects: {
        AccessAction.view,
      },
      AccessModule.finance: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.export,
      },
      AccessModule.activities: {
        AccessAction.view,
      },
      AccessModule.reports: {
        AccessAction.view,
        AccessAction.export,
      },
    },

    UserRole.operationalSupport: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.update,
      },
      AccessModule.documents: {
        AccessAction.view,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.update,
      },
      AccessModule.activities: {
        AccessAction.view,
      },
    },

    UserRole.viewer: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
      },
      AccessModule.documents: {
        AccessAction.view,
      },
      AccessModule.tasks: {
        AccessAction.view,
      },
      AccessModule.projects: {
        AccessAction.view,
      },
      AccessModule.activities: {
        AccessAction.view,
      },
      AccessModule.reports: {
        AccessAction.view,
      },
    },
  };

  static Set<UserPermission> permissionsFor(
    UserRole role,
  ) {
    final modules = _matrix[role];

    if (modules == null) {
      return const <UserPermission>{};
    }

    final permissions = <UserPermission>{};

    for (final entry in modules.entries) {
      for (final action in entry.value) {
        permissions.add(
          UserPermission(
            module: entry.key,
            action: action,
          ),
        );
      }
    }

    return Set<UserPermission>.unmodifiable(
      permissions,
    );
  }

  static Set<UserPermission> permissionsForRoles(
    Set<UserRole> roles,
  ) {
    final permissions = <UserPermission>{};

    for (final role in roles) {
      permissions.addAll(
        permissionsFor(role),
      );
    }

    return Set<UserPermission>.unmodifiable(
      permissions,
    );
  }

  static bool allows({
    required UserRole role,
    required UserPermission permission,
  }) {
    return _matrix[role]?[permission.module]
            ?.contains(permission.action) ??
        false;
  }
}
