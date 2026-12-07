import '../models/user_role.dart';
import '../models/user_permission.dart';

class RolePermissionMatrix {
  RolePermissionMatrix._();

  // UPP ONE — Revised Permission Matrix
  // Module H-E3A-1I-2
  //
  // Eight approved user roles.
  // Explicit permissions only.
  // Unassigned permissions are denied.
  //
  // Record-level access, field-level access,
  // approval stages and session authorization
  // require separate server-side enforcement.

  static const _matrix =
      <UserRole, Map<AccessModule, Set<AccessAction>>>{

    // ========================================
    // 1. PENTADBIR SISTEM
    // Total: 9 permissions
    // ========================================

    UserRole.systemAdmin: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.accounts: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.manage,
      },
      AccessModule.settings: {
        AccessAction.view,
        AccessAction.manage,
      },
      AccessModule.audit: {
        AccessAction.view,
        AccessAction.export,
      },
    },

    // ========================================
    // 2. PENGURUSAN
    // Total: 25 permissions
    // Reserved for future authorized use.
    // ========================================

    UserRole.management: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.assign,
        AccessAction.review,
      },
      AccessModule.projects: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.finance: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.activities: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.reports: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.approve,
        AccessAction.export,
      },
      AccessModule.accounts: {
        AccessAction.view,
      },
      AccessModule.audit: {
        AccessAction.view,
      },
    },

    // ========================================
    // 3. KETUA UNIT
    // Penolong Pengarah Pembangunan
    // Total: 40 permissions
    // ========================================

    UserRole.unitHead: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.assign,
        AccessAction.review,
        AccessAction.approve,
        AccessAction.archive,
        AccessAction.export,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.assign,
        AccessAction.approve,
        AccessAction.archive,
        AccessAction.export,
        AccessAction.manage,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.assign,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.projects: {
        AccessAction.view,
        AccessAction.assign,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.finance: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.activities: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.review,
        AccessAction.approve,
      },
      AccessModule.reports: {
        AccessAction.view,
        AccessAction.review,
        AccessAction.export,
        AccessAction.approve,
      },
      AccessModule.accounts: {
        AccessAction.view,
      },
      AccessModule.settings: {
        AccessAction.view,
        AccessAction.manage,
      },
      AccessModule.audit: {
        AccessAction.view,
      },
    },

    // ========================================
    // 4. PEGAWAI TEKNIKAL
    // Penolong Jurutera
    // Total: 24 permissions
    // ========================================

    UserRole.technicalOfficer: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.export,
        AccessAction.review,
      },
      AccessModule.tasks: {
        AccessAction.view,
        AccessAction.update,
      },
      AccessModule.projects: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.export,
      },
      AccessModule.finance: {
        AccessAction.view,
        AccessAction.update,
      },
      AccessModule.activities: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
      },
      AccessModule.reports: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.export,
      },
    },

    // ========================================
    // 5. PENTADBIRAN
    // Kerani / Pembantu Tadbir
    // Total: 21 permissions
    // ========================================

    UserRole.administration: {
      AccessModule.dashboard: {
        AccessAction.view,
      },
      AccessModule.correspondence: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.archive,
        AccessAction.export,
      },
      AccessModule.documents: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.archive,
        AccessAction.export,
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
        AccessAction.create,
        AccessAction.update,
        AccessAction.export,
      },
    },

    // ========================================
    // 6. KEWANGAN
    // Pembantu Kewangan
    // Total: 21 permissions
    // ========================================

    UserRole.finance: {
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
        AccessAction.review,
        AccessAction.export,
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
        AccessAction.review,
        AccessAction.export,
      },
      AccessModule.activities: {
        AccessAction.view,
      },
      AccessModule.reports: {
        AccessAction.view,
        AccessAction.create,
        AccessAction.update,
        AccessAction.review,
        AccessAction.export,
      },
    },

    // ========================================
    // 7. SOKONGAN OPERASI
    // Penghantar Surat / Pembantu Am
    // Total: 7 permissions
    // ========================================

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

    // ========================================
    // 8. PEMERHATI
    // Read-only access
    // Total: 7 permissions
    // ========================================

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

  // ==========================================
  // PERMISSIONS FOR A SINGLE ROLE
  // ==========================================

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

  // ==========================================
  // UNION OF PERMISSIONS
  // ==========================================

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

  // ==========================================
  // EXPLICIT PERMISSION CHECK
  // DEFAULT DENY
  // ==========================================

  static bool allows({
    required UserRole role,
    required UserPermission permission,
  }) {
    return _matrix[role]?[permission.module]
            ?.contains(permission.action) ??
        false;
  }
}
