import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_access_profile.dart';

const testUserId = 'test-user-a';

UserAccessProfile createProfile({
  String userId = testUserId,
  Set<UserRole> roles = const {
    UserRole.technicalOfficer,
  },
  UserAccessStatus status =
      UserAccessStatus.active,
}) {
  return UserAccessProfile(
    userId: userId,
    roles: roles,
    status: status,
  );
}

void main() {
  group('User Role', () {
    test('All eight roles have unique codes', () {
      expect(UserRole.values.length, 8);

      final codes = UserRole.values
          .map((role) => role.code)
          .toSet();

      expect(codes.length, 8);
    });

    test('All role codes support round trip', () {
      for (final role in UserRole.values) {
        expect(
          UserRole.fromCode(role.code),
          role,
        );

        expect(
          role.label.isNotEmpty,
          isTrue,
        );
      }
    });

    test('Unknown roles are rejected', () {
      for (final code in <String?>[
        null,
        '',
        'unknown',
        'SYSTEM_ADMIN',
        ' system_admin ',
      ]) {
        expect(
          UserRole.fromCode(code),
          isNull,
        );
      }
    });

    test('Administrative roles remain distinct', () {
      expect(
        UserRole.systemAdmin,
        isNot(UserRole.management),
      );

      expect(
        UserRole.unitHead,
        isNot(UserRole.technicalOfficer),
      );
    });
  });

  group('User Permission', () {
    test('Access module codes are unique', () {
      final codes = AccessModule.values
          .map((module) => module.code)
          .toSet();

      expect(
        codes.length,
        AccessModule.values.length,
      );

      expect(codes.length, 11);
    });

    test('Access action codes are unique', () {
      final codes = AccessAction.values
          .map((action) => action.code)
          .toSet();

      expect(
        codes.length,
        AccessAction.values.length,
      );

      expect(codes.length, 10);
    });

    test('Permission generates stable code', () {
      const permission = UserPermission(
        module: AccessModule.projects,
        action: AccessAction.update,
      );

      expect(
        permission.code,
        'projects.update',
      );
    });

    test('All module action combinations round trip',
        () {
      for (final module in AccessModule.values) {
        for (final action in AccessAction.values) {
          final permission = UserPermission(
            module: module,
            action: action,
          );

          expect(
            UserPermission.fromCode(
              permission.code,
            ),
            permission,
          );
        }
      }
    });

    test('Unknown module or action is rejected',
        () {
      expect(
        UserPermission.fromCode(
          'unknown.view',
        ),
        isNull,
      );

      expect(
        UserPermission.fromCode(
          'projects.unknown',
        ),
        isNull,
      );
    });

    test('Malformed permission codes are rejected',
        () {
      for (final code in <String?>[
        null,
        '',
        'projects',
        '.view',
        'projects.',
        'projects.update.extra',
        ' projects.update ',
        '*.*',
      ]) {
        expect(
          UserPermission.fromCode(code),
          isNull,
        );
      }
    });

    test('Equivalent permissions share equality',
        () {
      const first = UserPermission(
        module: AccessModule.documents,
        action: AccessAction.view,
      );

      final second =
          UserPermission.fromCode(
        'documents.view',
      );

      expect(first, second);

      expect(
        first.hashCode,
        second.hashCode,
      );
    });

    test('Different permissions remain distinct',
        () {
      const view = UserPermission(
        module: AccessModule.projects,
        action: AccessAction.view,
      );

      const update = UserPermission(
        module: AccessModule.projects,
        action: AccessAction.update,
      );

      const otherModule = UserPermission(
        module: AccessModule.finance,
        action: AccessAction.view,
      );

      expect(view, isNot(update));

      expect(
        view,
        isNot(otherModule),
      );

      expect(
        {view, update, otherModule}.length,
        3,
      );
    });
  });

  group('User Access Profile', () {
    test('Active profile with role is eligible',
        () {
      final profile = createProfile();

      expect(profile.isActive, isTrue);
      expect(profile.hasRoles, isTrue);

      expect(
        profile.isEligibleForAccess,
        isTrue,
      );

      expect(
        profile.hasRole(
          UserRole.technicalOfficer,
        ),
        isTrue,
      );
    });

    test('Non active profiles deny role access',
        () {
      for (final status in [
        UserAccessStatus.inactive,
        UserAccessStatus.suspended,
        UserAccessStatus.pending,
      ]) {
        final profile = createProfile(
          status: status,
        );

        expect(
          profile.isEligibleForAccess,
          isFalse,
        );

        expect(
          profile.hasRole(
            UserRole.technicalOfficer,
          ),
          isFalse,
        );

        expect(
          profile.hasAnyRole({
            UserRole.technicalOfficer,
          }),
          isFalse,
        );

        expect(
          profile.hasAllRoles({
            UserRole.technicalOfficer,
          }),
          isFalse,
        );
      }
    });

    test('Profile without roles is not eligible',
        () {
      final profile = createProfile(
        roles: <UserRole>{},
      );

      expect(profile.isActive, isTrue);
      expect(profile.hasRoles, isFalse);

      expect(
        profile.isEligibleForAccess,
        isFalse,
      );
    });

    test('Multiple assigned roles are supported',
        () {
      final profile = createProfile(
        roles: {
          UserRole.technicalOfficer,
          UserRole.unitHead,
        },
      );

      expect(
        profile.hasAllRoles({
          UserRole.technicalOfficer,
          UserRole.unitHead,
        }),
        isTrue,
      );

      expect(
        profile.hasRole(
          UserRole.systemAdmin,
        ),
        isFalse,
      );
    });

    test('Any and all role checks are distinct',
        () {
      final profile = createProfile();

      final requiredRoles = {
        UserRole.technicalOfficer,
        UserRole.management,
      };

      expect(
        profile.hasAnyRole(requiredRoles),
        isTrue,
      );

      expect(
        profile.hasAllRoles(requiredRoles),
        isFalse,
      );

      expect(
        profile.hasAnyRole(
          <UserRole>{},
        ),
        isFalse,
      );

      expect(
        profile.hasAllRoles(
          <UserRole>{},
        ),
        isFalse,
      );
    });

    test('Profile roles cannot be modified externally',
        () {
      final originalRoles = {
        UserRole.technicalOfficer,
      };

      final profile = createProfile(
        roles: originalRoles,
      );

      originalRoles.add(
        UserRole.systemAdmin,
      );

      expect(
        profile.roles.contains(
          UserRole.systemAdmin,
        ),
        isFalse,
      );

      expect(
        () => profile.roles.add(
          UserRole.management,
        ),
        throwsUnsupportedError,
      );
    });

    test('Profile requires matching user identity',
        () {
      final profile = createProfile();

      expect(
        profile.matchesIdentity(testUserId),
        isTrue,
      );

      expect(
        profile.matchesIdentity(
          'different-user',
        ),
        isFalse,
      );

      expect(
        profile.matchesIdentity(null),
        isFalse,
      );
    });

    test('Invalid identity and status are rejected',
        () {
      for (final id in [
        '',
        '   ',
        ' test-user ',
      ]) {
        expect(
          () => createProfile(userId: id),
          throwsArgumentError,
        );
      }

      for (final status
          in UserAccessStatus.values) {
        expect(
          UserAccessStatus.fromCode(
            status.code,
          ),
          status,
        );
      }

      expect(
        UserAccessStatus.fromCode(
          'unknown',
        ),
        isNull,
      );

      expect(
        UserAccessStatus.fromCode(null),
        isNull,
      );
    });
  });
}
