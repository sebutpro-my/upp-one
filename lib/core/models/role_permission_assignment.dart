import 'user_permission.dart';
import 'user_role.dart';

class RolePermissionAssignment {
  final UserRole role;

  final UserPermission permission;

  const RolePermissionAssignment({
    required this.role,
    required this.permission,
  });

  String get roleCode => role.code;

  String get permissionCode => permission.code;

  String get code =>
      '$roleCode:$permissionCode';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }

    return other is RolePermissionAssignment &&
        other.role == role &&
        other.permission == permission;
  }

  @override
  int get hashCode => Object.hash(
        role,
        permission,
      );
}

class PermissionAssignmentSnapshot {
  final Set<RolePermissionAssignment> assignments;

  PermissionAssignmentSnapshot({
    required Set<RolePermissionAssignment>
        assignments,
  }) : assignments =
            Set<RolePermissionAssignment>.unmodifiable(
          assignments,
        );

  int get assignmentCount =>
      assignments.length;

  bool get isEmpty =>
      assignments.isEmpty;

  bool get isNotEmpty =>
      assignments.isNotEmpty;

  Set<UserRole> get roles {
    return Set<UserRole>.unmodifiable(
      assignments.map(
        (assignment) => assignment.role,
      ),
    );
  }

  Set<UserPermission> get effectivePermissions {
    return Set<UserPermission>.unmodifiable(
      assignments.map(
        (assignment) => assignment.permission,
      ),
    );
  }

  int get effectivePermissionCount =>
      effectivePermissions.length;

  Set<UserPermission> permissionsFor(
    UserRole role,
  ) {
    return Set<UserPermission>.unmodifiable(
      assignments
          .where(
            (assignment) =>
                assignment.role == role,
          )
          .map(
            (assignment) =>
                assignment.permission,
          ),
    );
  }

  bool contains({
    required UserRole role,
    required UserPermission permission,
  }) {
    return assignments.contains(
      RolePermissionAssignment(
        role: role,
        permission: permission,
      ),
    );
  }
}
