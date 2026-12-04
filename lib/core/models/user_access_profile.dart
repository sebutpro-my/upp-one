import 'user_role.dart';

enum UserAccessStatus {
  active('active', 'Aktif'),
  inactive('inactive', 'Tidak Aktif'),
  suspended('suspended', 'Digantung'),
  pending('pending', 'Menunggu Pengaktifan');

  final String code;

  final String label;

  const UserAccessStatus(
    this.code,
    this.label,
  );

  static UserAccessStatus? fromCode(
    String? code,
  ) {
    for (final status in values) {
      if (status.code == code) {
        return status;
      }
    }

    return null;
  }
}

class UserAccessProfile {
  final String userId;

  final Set<UserRole> roles;

  final UserAccessStatus status;

  UserAccessProfile({
    required this.userId,
    required Set<UserRole> roles,
    required this.status,
  }) : roles = Set<UserRole>.unmodifiable(
          roles,
        ) {
    if (userId.trim().isEmpty) {
      throw ArgumentError(
        'User identifier is required.',
      );
    }

    if (userId != userId.trim()) {
      throw ArgumentError(
        'Invalid user identifier.',
      );
    }
  }

  bool get isActive =>
      status == UserAccessStatus.active;

  bool get hasRoles => roles.isNotEmpty;

  bool get isEligibleForAccess =>
      isActive && hasRoles;

  bool matchesIdentity(
    String? currentUserId,
  ) {
    return currentUserId != null &&
        currentUserId == userId;
  }

  bool hasRole(UserRole role) {
    return isEligibleForAccess &&
        roles.contains(role);
  }

  bool hasAnyRole(
    Set<UserRole> requiredRoles,
  ) {
    if (!isEligibleForAccess ||
        requiredRoles.isEmpty) {
      return false;
    }

    return requiredRoles.any(
      roles.contains,
    );
  }

  bool hasAllRoles(
    Set<UserRole> requiredRoles,
  ) {
    if (!isEligibleForAccess ||
        requiredRoles.isEmpty) {
      return false;
    }

    return roles.containsAll(
      requiredRoles,
    );
  }
}
