import '../models/role_permission_assignment.dart';
import '../models/user_permission.dart';
import '../models/user_role.dart';

enum PermissionAssignmentParseError {
  invalidResponse,
  invalidRow,
  invalidRoleCode,
  invalidPermissionCode,
  unknownRole,
  unknownPermission,
  duplicateAssignment,
}

class PermissionAssignmentParseException
    implements Exception {
  final PermissionAssignmentParseError error;

  final int? rowIndex;

  const PermissionAssignmentParseException(
    this.error, {
    this.rowIndex,
  });
}

class PermissionAssignmentParser {
  PermissionAssignmentParser._();

  static PermissionAssignmentSnapshot parse(
    Object? data,
  ) {
    if (data is! List) {
      throw const PermissionAssignmentParseException(
        PermissionAssignmentParseError
            .invalidResponse,
      );
    }

    final assignments =
        <RolePermissionAssignment>{};

    for (var index = 0;
        index < data.length;
        index++) {
      final row = data[index];

      if (row is! Map) {
        throw PermissionAssignmentParseException(
          PermissionAssignmentParseError
              .invalidRow,
          rowIndex: index,
        );
      }

      final roleCode = row['role_code'];

      final permissionCode =
          row['permission_code'];

      if (roleCode is! String ||
          roleCode.isEmpty ||
          roleCode != roleCode.trim()) {
        throw PermissionAssignmentParseException(
          PermissionAssignmentParseError
              .invalidRoleCode,
          rowIndex: index,
        );
      }

      if (permissionCode is! String ||
          permissionCode.isEmpty ||
          permissionCode !=
              permissionCode.trim()) {
        throw PermissionAssignmentParseException(
          PermissionAssignmentParseError
              .invalidPermissionCode,
          rowIndex: index,
        );
      }

      final role = _parseRole(
        roleCode,
      );

      if (role == null) {
        throw PermissionAssignmentParseException(
          PermissionAssignmentParseError
              .unknownRole,
          rowIndex: index,
        );
      }

      final permission =
          UserPermission.fromCode(
        permissionCode,
      );

      if (permission == null ||
          permission.code != permissionCode) {
        throw PermissionAssignmentParseException(
          PermissionAssignmentParseError
              .unknownPermission,
          rowIndex: index,
        );
      }

      final assignment =
          RolePermissionAssignment(
        role: role,
        permission: permission,
      );

      if (!assignments.add(assignment)) {
        throw PermissionAssignmentParseException(
          PermissionAssignmentParseError
              .duplicateAssignment,
          rowIndex: index,
        );
      }
    }

    return PermissionAssignmentSnapshot(
      assignments: assignments,
    );
  }

  static UserRole? _parseRole(
    String code,
  ) {
    for (final role in UserRole.values) {
      if (role.code == code) {
        return role;
      }
    }

    return null;
  }
}
