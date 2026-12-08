import '../models/access_profile_result.dart';
import '../models/user_access_profile.dart';
import '../models/user_role.dart';

class AccessProfileParser {
  AccessProfileParser._();

  static AccessProfileResult parse({
    required String expectedUserId,
    required Object? data,
  }) {
    if (expectedUserId.trim().isEmpty ||
        expectedUserId != expectedUserId.trim()) {
      return const AccessProfileResult.denied(
        error: AccessProfileError.unauthenticated,
      );
    }

    if (data == null) {
      return const AccessProfileResult.denied(
        error: AccessProfileError.missingProfile,
      );
    }

    if (data is! Map<String, dynamic>) {
      return const AccessProfileResult.failed(
        error: AccessProfileError.invalidData,
      );
    }

    final userId = data['user_id'];

    final statusCode = data['status'];

    final assignments =
        data['user_role_assignments'];

    if (userId is! String ||
        statusCode is! String ||
        assignments is! List) {
      return const AccessProfileResult.failed(
        error: AccessProfileError.invalidData,
      );
    }

    if (userId != expectedUserId) {
      return const AccessProfileResult.denied(
        error: AccessProfileError.identityMismatch,
      );
    }

    final status =
        UserAccessStatus.fromCode(statusCode);

    if (status == null) {
      return const AccessProfileResult.failed(
        error: AccessProfileError.invalidData,
      );
    }

    if (status != UserAccessStatus.active) {
      return AccessProfileResult.denied(
        error: AccessProfileError.inactiveAccount,
        isPendingActivation: status == UserAccessStatus.pending,
      );
    }

    final roles = <UserRole>{};

    for (final assignment in assignments) {
      if (assignment is! Map<String, dynamic>) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.invalidData,
        );
      }

      final roleCode = assignment['role_code'];

      if (roleCode is! String) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.invalidData,
        );
      }

      final role = UserRole.fromCode(roleCode);

      if (role == null || !roles.add(role)) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.invalidData,
        );
      }
    }

    if (roles.isEmpty) {
      return const AccessProfileResult.denied(
        error: AccessProfileError.missingRoles,
      );
    }

    return AccessProfileResult.ready(
      UserAccessProfile(
        userId: userId,
        roles: roles,
        status: status,
      ),
    );
  }
}
