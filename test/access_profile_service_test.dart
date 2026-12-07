import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/security/access_policy.dart';
import 'package:upp_one/core/security/access_profile_parser.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

const userId = 'test-user-a';

const sessionId = 'test-session-a';

Map<String, dynamic> profileData({
  String id = userId,
  String status = 'active',
  List<String> roles = const [
    'system_admin',
    'technical_officer',
  ],
}) {
  return {
    'user_id': id,
    'status': status,
    'user_role_assignments': roles
        .map(
          (role) => {
            'role_code': role,
          },
        )
        .toList(),
  };
}

AccessProfileResult parse(Object? data) {
  return AccessProfileParser.parse(
    expectedUserId: userId,
    data: data,
  );
}

class ServiceFixture {
  bool serviceReady = true;

  bool recoveryRestricted = false;

  int readCalls = 0;

  String? requestedUserId;

  AccessSessionIdentity? identity =
      const AccessSessionIdentity(
    userId: userId,
    sessionId: sessionId,
  );

  Object? data = profileData();

  Future<Object?> Function()? customRead;

  Future<AccessProfileResult> fetch({
    Duration timeout =
        const Duration(seconds: 15),
  }) {
    return SupabaseAccessProfileService.fetchWith(
      isServiceReady: () => serviceReady,
      isRecoveryRestricted: () =>
          recoveryRestricted,
      identityProvider: () => identity,
      readProfile: ({
        required String userId,
      }) async {
        readCalls++;

        requestedUserId = userId;

        final action = customRead;

        if (action != null) {
          return action();
        }

        return data;
      },
      timeout: timeout,
    );
  }
}

void main() {
  group('Access Profile Result', () {
    test('Idle result provides no profile', () {
      const result = AccessProfileResult.idle();

      expect(result.isIdle, isTrue);
      expect(result.isReady, isFalse);
      expect(result.profile, isNull);
    });

    test('Loading result provides no access', () {
      const result =
          AccessProfileResult.loading();

      expect(result.isLoading, isTrue);
      expect(result.isReady, isFalse);
      expect(result.profile, isNull);
    });

    test('Ready result rejects ineligible profile',
        () {
      final profile = UserAccessProfile(
        userId: userId,
        roles: {UserRole.systemAdmin},
        status: UserAccessStatus.suspended,
      );

      expect(
        () => AccessProfileResult.ready(profile),
        throwsArgumentError,
      );
    });

    test('Denied and failed results provide no access',
        () {
      const denied =
          AccessProfileResult.denied(
        error: AccessProfileError.inactiveAccount,
      );

      const failed =
          AccessProfileResult.failed(
        error: AccessProfileError.requestFailed,
      );

      for (final result in [denied, failed]) {
        expect(result.isReady, isFalse);
        expect(result.hasError, isTrue);
        expect(result.profile, isNull);
        expect(result.message, isNotEmpty);
      }
    });
  });

  group('Access Profile Parser', () {
    test('Valid profile supports multiple roles',
        () {
      final result = parse(profileData());

      expect(result.isReady, isTrue);

      expect(result.profile!.userId, userId);

      expect(
        result.profile!.roles,
        {
          UserRole.systemAdmin,
          UserRole.technicalOfficer,
        },
      );
    });

    test('Missing profile is denied', () {
      expect(
        parse(null).error,
        AccessProfileError.missingProfile,
      );
    });

    test('Mismatched identity is denied', () {
      final result = parse(
        profileData(id: 'another-user'),
      );

      expect(result.isDenied, isTrue);

      expect(
        result.error,
        AccessProfileError.identityMismatch,
      );
    });

    test('All non active statuses deny access',
        () {
      for (final status in [
        'inactive',
        'suspended',
        'pending',
      ]) {
        expect(
          parse(
            profileData(status: status),
          ).error,
          AccessProfileError.inactiveAccount,
        );
      }
    });

    test('Unknown status is rejected', () {
      expect(
        parse(
          profileData(status: 'unknown'),
        ).error,
        AccessProfileError.invalidData,
      );
    });

    test('Profile without roles is denied', () {
      expect(
        parse(
          profileData(roles: []),
        ).error,
        AccessProfileError.missingRoles,
      );
    });

    test('Unknown role invalidates entire profile',
        () {
      final result = parse(
        profileData(
          roles: [
            'technical_officer',
            'unknown_role',
          ],
        ),
      );

      expect(result.isReady, isFalse);
      expect(result.profile, isNull);

      expect(
        result.error,
        AccessProfileError.invalidData,
      );
    });

    test('Duplicate roles are rejected', () {
      expect(
        parse(
          profileData(
            roles: [
              'system_admin',
              'system_admin',
            ],
          ),
        ).error,
        AccessProfileError.invalidData,
      );
    });

    test('Malformed database data is rejected',
        () {
      final invalidData = <Object?>[
        [],
        'invalid',
        <String, dynamic>{},
        {
          'user_id': userId,
          'status': 'active',
          'user_role_assignments': null,
        },
        {
          'user_id': userId,
          'status': 'active',
          'user_role_assignments': [
            {'role_code': 123},
          ],
        },
      ];

      for (final data in invalidData) {
        expect(
          parse(data).error,
          AccessProfileError.invalidData,
        );
      }
    });

    test('Verified parsed profile works with Access Policy',
        () {
      final result = parse(profileData());

      final policy = AccessPolicy(
        currentUserId: userId,
        isAuthenticated: true,
        isProfileVerified: result.isReady,
        profile: result.profile,
      );

      expect(
        policy.allows(
          module: AccessModule.accounts,
          action: AccessAction.manage,
        ),
        isTrue,
      );

      expect(
        policy.allows(
          module: AccessModule.projects,
          action: AccessAction.update,
        ),
        isTrue,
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
  });

  group('Supabase Access Profile Service', () {
    late ServiceFixture fixture;

    setUp(() {
      fixture = ServiceFixture();
    });

    test('Valid request loads matching profile',
        () async {
      final result = await fixture.fetch();

      expect(result.isReady, isTrue);
      expect(fixture.readCalls, 1);
      expect(fixture.requestedUserId, userId);
      expect(result.profile!.roles.length, 2);
    });

    test('Unavailable service prevents database read',
        () async {
      fixture.serviceReady = false;

      final result = await fixture.fetch();

      expect(
        result.error,
        AccessProfileError.serviceUnavailable,
      );

      expect(fixture.readCalls, 0);
    });

    test('Recovery restriction prevents database read',
        () async {
      fixture.recoveryRestricted = true;

      final result = await fixture.fetch();

      expect(
        result.error,
        AccessProfileError.recoveryRestricted,
      );

      expect(fixture.readCalls, 0);
    });

    test('Missing session prevents database read',
        () async {
      fixture.identity = null;

      final result = await fixture.fetch();

      expect(
        result.error,
        AccessProfileError.unauthenticated,
      );

      expect(fixture.readCalls, 0);
    });

    test('Invalid session identity is rejected',
        () async {
      fixture.identity =
          const AccessSessionIdentity(
        userId: userId,
        sessionId: '',
      );

      final result = await fixture.fetch();

      expect(
        result.error,
        AccessProfileError.unauthenticated,
      );

      expect(fixture.readCalls, 0);
    });

    test('Changed user rejects pending result',
        () async {
      fixture.customRead = () async {
        fixture.identity =
            const AccessSessionIdentity(
          userId: 'another-user',
          sessionId: 'another-session',
        );

        return profileData();
      };

      final result = await fixture.fetch();

      expect(
        result.error,
        AccessProfileError.sessionChanged,
      );

      expect(result.profile, isNull);
    });

    test('Changed session for same user is rejected',
        () async {
      fixture.customRead = () async {
        fixture.identity =
            const AccessSessionIdentity(
          userId: userId,
          sessionId: 'another-session',
        );

        return profileData();
      };

      expect(
        (await fixture.fetch()).error,
        AccessProfileError.sessionChanged,
      );
    });

    test('Recovery starting during request rejects result',
        () async {
      fixture.customRead = () async {
        fixture.recoveryRestricted = true;

        return profileData();
      };

      final result = await fixture.fetch();

      expect(
        result.error,
        AccessProfileError.recoveryRestricted,
      );

      expect(result.profile, isNull);
    });

    test('Database failure returns safe error',
        () async {
      fixture.customRead = () async {
        throw StateError(
          'Database request failed.',
        );
      };

      final result = await fixture.fetch();

      expect(
        result.error,
        AccessProfileError.requestFailed,
      );

      expect(result.profile, isNull);
    });

    test('Timed out request cannot provide access',
        () async {
      final pending = Completer<Object?>();

      fixture.customRead = () =>
          pending.future;

      final result = await fixture.fetch(
        timeout: const Duration(
          milliseconds: 20,
        ),
      );

      expect(
        result.error,
        AccessProfileError.timeout,
      );

      expect(result.profile, isNull);

      pending.complete(profileData());
    });
  });
}
