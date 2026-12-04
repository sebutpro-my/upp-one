import '../models/user_access_profile.dart';
import '../models/user_permission.dart';
import 'role_permission_matrix.dart';

enum AccessDenialReason {
  none,
  unauthenticated,
  unverifiedProfile,
  missingProfile,
  identityMismatch,
  inactiveAccount,
  missingRoles,
  permissionDenied,
  emptyPermissionRequest,
}

class AccessDecision {
  final bool isAllowed;

  final AccessDenialReason reason;

  const AccessDecision._({
    required this.isAllowed,
    required this.reason,
  });

  const AccessDecision.allowed()
      : this._(
          isAllowed: true,
          reason: AccessDenialReason.none,
        );

  const AccessDecision.denied(
    AccessDenialReason reason,
  ) : this._(
          isAllowed: false,
          reason: reason,
        );

  bool get isDenied => !isAllowed;

  String get message {
    switch (reason) {
      case AccessDenialReason.none:
        return 'Akses dibenarkan.';

      case AccessDenialReason.unauthenticated:
        return 'Sila Log Masuk terlebih dahulu.';

      case AccessDenialReason.unverifiedProfile:
        return 'Profil akses belum disahkan.';

      case AccessDenialReason.missingProfile:
        return 'Profil akses tidak ditemui.';

      case AccessDenialReason.identityMismatch:
        return 'Identiti pengguna tidak sepadan.';

      case AccessDenialReason.inactiveAccount:
        return 'Akaun pengguna tidak aktif.';

      case AccessDenialReason.missingRoles:
        return 'Peranan pengguna belum ditetapkan.';

      case AccessDenialReason.permissionDenied:
        return 'Anda tidak mempunyai kebenaran '
            'untuk tindakan ini.';

      case AccessDenialReason.emptyPermissionRequest:
        return 'Permintaan kebenaran tidak sah.';
    }
  }
}

class AccessPolicy {
  final String? currentUserId;

  final bool isAuthenticated;

  final bool isProfileVerified;

  final UserAccessProfile? profile;

  const AccessPolicy({
    required this.currentUserId,
    required this.isAuthenticated,
    required this.isProfileVerified,
    required this.profile,
  });

  AccessDecision evaluateEligibility() {
    final userId = currentUserId;

    if (!isAuthenticated ||
        userId == null ||
        userId.trim().isEmpty) {
      return const AccessDecision.denied(
        AccessDenialReason.unauthenticated,
      );
    }

    final accessProfile = profile;

    if (accessProfile == null) {
      return const AccessDecision.denied(
        AccessDenialReason.missingProfile,
      );
    }

    if (!isProfileVerified) {
      return const AccessDecision.denied(
        AccessDenialReason.unverifiedProfile,
      );
    }

    if (!accessProfile.matchesIdentity(userId)) {
      return const AccessDecision.denied(
        AccessDenialReason.identityMismatch,
      );
    }

    if (!accessProfile.isActive) {
      return const AccessDecision.denied(
        AccessDenialReason.inactiveAccount,
      );
    }

    if (!accessProfile.hasRoles) {
      return const AccessDecision.denied(
        AccessDenialReason.missingRoles,
      );
    }

    return const AccessDecision.allowed();
  }

  bool get isEligibleForAccess =>
      evaluateEligibility().isAllowed;

  Set<UserPermission> get effectivePermissions {
    if (!isEligibleForAccess) {
      return const <UserPermission>{};
    }

    return RolePermissionMatrix.permissionsForRoles(
      profile!.roles,
    );
  }

  AccessDecision evaluate(
    UserPermission permission,
  ) {
    final eligibility = evaluateEligibility();

    if (eligibility.isDenied) {
      return eligibility;
    }

    if (!effectivePermissions.contains(permission)) {
      return const AccessDecision.denied(
        AccessDenialReason.permissionDenied,
      );
    }

    return const AccessDecision.allowed();
  }

  bool allows({
    required AccessModule module,
    required AccessAction action,
  }) {
    return evaluate(
      UserPermission(
        module: module,
        action: action,
      ),
    ).isAllowed;
  }

  AccessDecision evaluateAny(
    Set<UserPermission> permissions,
  ) {
    final eligibility = evaluateEligibility();

    if (eligibility.isDenied) {
      return eligibility;
    }

    if (permissions.isEmpty) {
      return const AccessDecision.denied(
        AccessDenialReason.emptyPermissionRequest,
      );
    }

    final available = effectivePermissions;

    if (!permissions.any(available.contains)) {
      return const AccessDecision.denied(
        AccessDenialReason.permissionDenied,
      );
    }

    return const AccessDecision.allowed();
  }

  AccessDecision evaluateAll(
    Set<UserPermission> permissions,
  ) {
    final eligibility = evaluateEligibility();

    if (eligibility.isDenied) {
      return eligibility;
    }

    if (permissions.isEmpty) {
      return const AccessDecision.denied(
        AccessDenialReason.emptyPermissionRequest,
      );
    }

    if (!effectivePermissions.containsAll(permissions)) {
      return const AccessDecision.denied(
        AccessDenialReason.permissionDenied,
      );
    }

    return const AccessDecision.allowed();
  }

  Set<AccessModule> get accessibleModules {
    final modules = effectivePermissions
        .where(
          (permission) =>
              permission.action == AccessAction.view,
        )
        .map(
          (permission) => permission.module,
        );

    return Set<AccessModule>.unmodifiable(
      modules,
    );
  }
}
