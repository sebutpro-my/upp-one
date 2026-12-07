import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/permission_verification_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/permission_verification_service.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

// ============================================
// INDEPENDENT APPROVED MATRIX
// ============================================

const modules = [
  'dashboard',
  'correspondence',
  'documents',
  'tasks',
  'projects',
  'finance',
  'activities',
  'reports',
  'accounts',
  'settings',
  'audit',
];

const roleReference = <UserRole, List<String>>{
  UserRole.systemAdmin: [
    'view',
    '',
    '',
    '',
    '',
    '',
    '',
    '',
    'view create update manage',
    'view manage',
    'view export',
  ],

  UserRole.management: [
    'view',
    'view review approve',
    'view review approve',
    'view assign review',
    'view review approve',
    'view review approve',
    'view review approve',
    'view review approve export',
    'view',
    '',
    'view',
  ],

  UserRole.unitHead: [
    'view',
    'view assign review approve archive export',
    'view review assign approve archive export manage',
    'view create update assign review approve',
    'view assign review approve',
    'view review approve',
    'view create update review approve',
    'view review export approve',
    'view',
    'view manage',
    'view',
  ],

  UserRole.technicalOfficer: [
    'view',
    'view create update',
    'view create update export review',
    'view update',
    'view create update export',
    'view update',
    'view create update',
    'view create update export',
    '',
    '',
    '',
  ],

  UserRole.administration: [
    'view',
    'view create update archive export',
    'view create update archive export',
    'view update',
    'view',
    '',
    'view create update',
    'view create update export',
    '',
    '',
    '',
  ],

  UserRole.finance: [
    'view',
    'view',
    'view create update review export',
    'view update',
    'view',
    'view create update review export',
    'view',
    'view create update review export',
    '',
    '',
    '',
  ],

  UserRole.operationalSupport: [
    'view',
    'view update',
    'view',
    'view update',
    '',
    '',
    'view',
    '',
    '',
    '',
    '',
  ],

  UserRole.viewer: [
    'view',
    'view',
    'view',
    'view',
    'view',
    '',
    'view',
    'view',
    '',
    '',
    '',
  ],
};

const originalRoles = <UserRole>{
  UserRole.systemAdmin,
  UserRole.technicalOfficer,
};

const originalIdentity = AccessSessionIdentity(
  userId: 'user-001',
  sessionId: 'session-001',
);

const differentIdentity = AccessSessionIdentity(
  userId: 'user-002',
  sessionId: 'session-002',
);

const differentSession = AccessSessionIdentity(
  userId: 'user-001',
  sessionId: 'session-002',
);

// ============================================
// TEST FIXTURES
// ============================================

Map<String, Object?> profileData({
  String userId = 'user-001',
  UserAccessStatus status =
      UserAccessStatus.active,
  Set<UserRole> roles = originalRoles,
  bool reversed = false,
}) {
  final roleRows = [
    for (final role in roles)
      {
        'role_code': role.code,
      },
  ];

  return {
    'user_id': userId,
    'status': status.code,
    'user_role_assignments': reversed
        ? roleRows.reversed.toList()
        : roleRows,
  };
}

Map<String, Object?> permissionRow(
  String role,
  String permission,
) {
  return {
    'role_code': role,
    'permission_code': permission,
  };
}

List<Map<String, Object?>> referenceRows(
  Set<UserRole> roles,
) {
  final result = <Map<String, Object?>>[];

  for (final role in roles) {
    final values = roleReference[role]!;

    for (var index = 0;
        index < modules.length;
        index++) {
      if (values[index].isEmpty) {
        continue;
      }

      for (final action
          in values[index].split(' ')) {
        result.add(
          permissionRow(
            role.code,
            '${modules[index]}.$action',
          ),
        );
      }
    }
  }

  return result;
}

void expectReady(
  AccessProfileResult result, {
  Set<UserRole> roles = originalRoles,
}) {
  expect(result.isReady, isTrue);
  expect(result.isDenied, isFalse);
  expect(result.hasError, isFalse);
  expect(result.profile, isNotNull);

  final profile = result.profile!;

  expect(profile.userId, 'user-001');

  expect(
    profile.status,
    UserAccessStatus.active,
  );

  expect(profile.roles, roles);

  expect(
    profile.isEligibleForAccess,
    isTrue,
  );
}

void expectBlocked(
  AccessProfileResult result, {
  AccessProfileError? error,
  bool? denied,
}) {
  expect(result.isReady, isFalse);

  expect(
    result.isDenied || result.hasError,
    isTrue,
  );

  if (error != null) {
    expect(result.error, error);
  }

  if (denied != null) {
    expect(result.isDenied, denied);
  }
}

// ============================================
// INTEGRATION TEST HARNESS
// ============================================

class VerifiedProfileHarness {
  bool serviceReady = true;

  bool recoveryRestricted = false;

  AccessSessionIdentity? identity =
      originalIdentity;

  Object? initialData = profileData();

  Object? finalData = profileData();

  Object? permissionData =
      referenceRows(originalRoles);

  int profileReadCount = 0;

  int verificationCount = 0;

  int permissionReadCount = 0;

  Duration? verificationBudget;

  AccessSessionIdentity?
      verificationIdentity;

  UserAccessProfile?
      verificationProfile;

  PermissionVerificationResult?
      lastVerification;

  PermissionVerificationResult?
      forcedVerification;

  final events = <String>[];

  void Function(int)? afterProfileRead;

  void Function()? afterVerification;

  Future<Object?> Function(int)?
      profileReader;

  Future<Object?> Function()?
      permissionReader;

  AccessSessionIdentity? Function()?
      customIdentityProvider;

  Future<PermissionVerificationResult>
      Function()? customVerification;

  void useRoles(Set<UserRole> roles) {
    initialData = profileData(
      roles: roles,
    );

    finalData = profileData(
      roles: roles,
    );

    permissionData = referenceRows(
      roles,
    );
  }

  Future<AccessProfileResult> fetch({
    Duration timeout =
        SupabaseAccessProfileService.requestTimeout,
  }) {
    return SupabaseAccessProfileService
        .fetchVerifiedWith(

      isServiceReady: () =>
          serviceReady,

      isRecoveryRestricted: () =>
          recoveryRestricted,

      identityProvider: () {
        if (customIdentityProvider != null) {
          return customIdentityProvider!();
        }

        return identity;
      },

      readProfile: ({
        required String userId,
      }) async {
        profileReadCount++;

        final number = profileReadCount;

        events.add('profile-$number');

        expect(userId, 'user-001');

        final Object? data;

        if (profileReader != null) {
          data = await profileReader!(
            number,
          );
        } else {
          data = number == 1
              ? initialData
              : finalData;
        }

        afterProfileRead?.call(
          number,
        );

        return data;
      },

      verifyPermissions: ({
        required UserAccessProfile profile,

        required AccessSessionIdentity
            expectedIdentity,

        required Duration timeout,
      }) async {
        verificationCount++;

        events.add('verify');

        verificationBudget = timeout;

        verificationIdentity =
            expectedIdentity;

        verificationProfile = profile;

        final PermissionVerificationResult
            result;

        if (customVerification != null) {
          result = await customVerification!();

        } else if (forcedVerification != null) {
          result = forcedVerification!;

        } else {
          result = await
              PermissionVerificationService
                  .verifyWith(
            profile: profile,

            expectedIdentity:
                expectedIdentity,

            isServiceReady: () =>
                serviceReady,

            isRecoveryRestricted: () =>
                recoveryRestricted,

            identityProvider: () =>
                identity,

            readPermissions: ({
              required AccessSessionIdentity
                  expectedIdentity,

              required Duration timeout,
            }) {
              permissionReadCount++;

              events.add('permissions');

              if (permissionReader != null) {
                return permissionReader!();
              }

              return Future<Object?>.value(
                permissionData,
              );
            },

            timeout: timeout,
          );
        }

        lastVerification = result;

        afterVerification?.call();

        return result;
      },

      timeout: timeout,
    );
  }
}

// ============================================
// AUTOMATED TESTS
// ============================================

void main() {
  late VerifiedProfileHarness harness;

  setUp(() {
    harness = VerifiedProfileHarness();
  });

  // ==========================================
  // GROUP A
  // Successful integration
  // 5 tests
  // ==========================================

  group('A - Successful integration', () {
    test('A01 - original account is verified',
        () async {
      final result = await harness.fetch();

      expectReady(result);

      expect(harness.profileReadCount, 2);
      expect(harness.verificationCount, 1);
      expect(harness.permissionReadCount, 1);

      expect(
        harness.lastVerification?.isVerified,
        isTrue,
      );

      expect(
        harness.lastVerification
            ?.actualAssignmentCount,
        33,
      );

      expect(
        harness.lastVerification
            ?.actualPermissionCount,
        32,
      );

      expect(
        harness.events,
        [
          'profile-1',
          'verify',
          'permissions',
          'profile-2',
        ],
      );
    });

    test('A02 - accepts reversed profile role order',
        () async {
      harness.finalData = profileData(
        reversed: true,
      );

      final result = await harness.fetch();

      expectReady(result);

      expect(harness.profileReadCount, 2);
      expect(harness.verificationCount, 1);
    });

    test('A03 - accepts reversed permission order',
        () async {
      harness.permissionData =
          referenceRows(originalRoles)
              .reversed
              .toList();

      final result = await harness.fetch();

      expectReady(result);

      expect(harness.profileReadCount, 2);
      expect(harness.permissionReadCount, 1);
    });

    test('A04 - forwards profile identity and budget',
        () async {
      const budget = Duration(seconds: 5);

      final result = await harness.fetch(
        timeout: budget,
      );

      expectReady(result);

      expect(
        originalIdentity.matches(
          harness.verificationIdentity,
        ),
        isTrue,
      );

      expect(
        harness.verificationProfile?.userId,
        'user-001',
      );

      expect(
        harness.verificationProfile?.roles,
        originalRoles,
      );

      final remaining =
          harness.verificationBudget!;

      expect(
        remaining.inMicroseconds,
        greaterThan(0),
      );

      expect(
        remaining.inMicroseconds,
        lessThanOrEqualTo(
          budget.inMicroseconds,
        ),
      );
    });

    test('A05 - verifies all eight roles',
        () async {
      final roles =
          UserRole.values.toSet();

      harness.useRoles(roles);

      final result = await harness.fetch();

      expectReady(
        result,
        roles: roles,
      );

      expect(
        harness.lastVerification
            ?.actualAssignmentCount,
        154,
      );

      expect(
        harness.lastVerification
            ?.actualPermissionCount,
        56,
      );

      expect(harness.profileReadCount, 2);
      expect(harness.permissionReadCount, 1);
    });
  });

  // ==========================================
  // GROUP B
  // Initial security
  // 6 tests
  // ==========================================

  group('B - Initial security', () {
    void reject(
      String name,
      void Function(VerifiedProfileHarness) setup,
      AccessProfileError error, {
      required bool denied,
    }) {
      test(name, () async {
        setup(harness);

        final result = await harness.fetch();

        expectBlocked(
          result,
          error: error,
          denied: denied,
        );

        expect(harness.profileReadCount, 0);
        expect(harness.verificationCount, 0);
        expect(harness.permissionReadCount, 0);
      });
    }

    reject(
      'B01 - unavailable service',
      (h) => h.serviceReady = false,
      AccessProfileError.serviceUnavailable,
      denied: false,
    );

    reject(
      'B02 - recovery restricted',
      (h) => h.recoveryRestricted = true,
      AccessProfileError.recoveryRestricted,
      denied: true,
    );

    reject(
      'B03 - missing session identity',
      (h) => h.identity = null,
      AccessProfileError.unauthenticated,
      denied: true,
    );

    reject(
      'B04 - invalid user identifier',
      (h) => h.identity =
          const AccessSessionIdentity(
        userId: '',
        sessionId: 'session-001',
      ),
      AccessProfileError.unauthenticated,
      denied: true,
    );

    reject(
      'B05 - invalid session identifier',
      (h) => h.identity =
          const AccessSessionIdentity(
        userId: 'user-001',
        sessionId: ' ',
      ),
      AccessProfileError.unauthenticated,
      denied: true,
    );

    reject(
      'B06 - identity provider exception',
      (h) => h.customIdentityProvider = () {
        throw StateError(
          'Identity unavailable',
        );
      },
      AccessProfileError.requestFailed,
      denied: false,
    );
  });

  // ==========================================
  // GROUP C
  // Initial profile rejection
  // 6 tests
  // ==========================================

  group('C - Initial profile rejection', () {
    final invalidProfiles = <String, Object?>{
      'C01 - missing profile':
          null,

      'C02 - invalid profile structure':
          'invalid profile',

      'C03 - profile belongs to another user':
          profileData(
        userId: 'user-002',
      ),

      'C04 - inactive initial profile':
          profileData(
        status: UserAccessStatus.inactive,
      ),

      'C05 - suspended initial profile':
          profileData(
        status: UserAccessStatus.suspended,
      ),

      'C06 - active profile without roles':
          profileData(
        roles: {},
      ),
    };

    for (final entry in invalidProfiles.entries) {
      test(entry.key, () async {
        harness.initialData = entry.value;

        final result = await harness.fetch();

        expectBlocked(result);

        expect(harness.profileReadCount, 1);
        expect(harness.verificationCount, 0);
        expect(harness.permissionReadCount, 0);

        expect(
          harness.events,
          ['profile-1'],
        );
      });
    }
  });

  // ==========================================
  // GROUP D
  // Verification failure mapping
  // 9 tests
  // ==========================================

  group('D - Verification failure mapping', () {
    void reject(
      String name,
      PermissionVerificationResult verification,
      AccessProfileError expectedError, {
      required bool denied,
    }) {
      test(name, () async {
        harness.forcedVerification =
            verification;

        final result = await harness.fetch();

        expectBlocked(
          result,
          error: expectedError,
          denied: denied,
        );

        expect(harness.profileReadCount, 1);
        expect(harness.verificationCount, 1);
        expect(harness.permissionReadCount, 0);

        expect(
          harness.events,
          [
            'profile-1',
            'verify',
          ],
        );
      });
    }

    reject(
      'D01 - account not eligible',
      PermissionVerificationResult
          .accountNotEligible,
      AccessProfileError.invalidData,
      denied: false,
    );

    reject(
      'D02 - recovery restricted',
      PermissionVerificationResult
          .recoveryRestricted,
      AccessProfileError.recoveryRestricted,
      denied: true,
    );

    reject(
      'D03 - unauthenticated',
      PermissionVerificationResult
          .unauthenticated,
      AccessProfileError.unauthenticated,
      denied: true,
    );

    reject(
      'D04 - session changed',
      PermissionVerificationResult
          .sessionChanged,
      AccessProfileError.sessionChanged,
      denied: true,
    );

    reject(
      'D05 - service unavailable',
      PermissionVerificationResult
          .serviceUnavailable,
      AccessProfileError.serviceUnavailable,
      denied: false,
    );

    reject(
      'D06 - invalid permission response',
      PermissionVerificationResult
          .invalidResponse,
      AccessProfileError.invalidData,
      denied: false,
    );

    reject(
      'D07 - permission timeout',
      PermissionVerificationResult.timeout,
      AccessProfileError.timeout,
      denied: false,
    );

    reject(
      'D08 - permission request failed',
      PermissionVerificationResult
          .requestFailed,
      AccessProfileError.requestFailed,
      denied: false,
    );

    test('D09 - actual permission parity mismatch',
        () async {
      harness.permissionData =
          referenceRows(originalRoles)
            ..add(
              permissionRow(
                'technical_officer',
                'projects.approve',
              ),
            );

      final result = await harness.fetch();

      expectBlocked(
        result,
        error: AccessProfileError.invalidData,
        denied: false,
      );

      expect(
        harness.lastVerification?.error,
        PermissionVerificationError
            .parityMismatch,
      );

      expect(
        harness.lastVerification
            ?.unexpectedAssignmentCount,
        1,
      );

      expect(harness.profileReadCount, 1);
      expect(harness.verificationCount, 1);
      expect(harness.permissionReadCount, 1);
    });
  });

  // ==========================================
  // GROUP E
  // Changed final profile
  // 8 tests
  // ==========================================

  group('E - Final profile consistency', () {
    final changedProfiles = <String, Object?>{
      'E01 - profile removed':
          null,

      'E02 - account becomes inactive':
          profileData(
        status: UserAccessStatus.inactive,
      ),

      'E03 - account becomes suspended':
          profileData(
        status: UserAccessStatus.suspended,
      ),

      'E04 - account becomes pending':
          profileData(
        status: UserAccessStatus.pending,
      ),

      'E05 - all roles removed':
          profileData(
        roles: {},
      ),

      'E06 - additional role assigned':
          profileData(
        roles: {
          ...originalRoles,
          UserRole.unitHead,
        },
      ),

      'E07 - existing role removed':
          profileData(
        roles: {
          UserRole.technicalOfficer,
        },
      ),

      'E08 - role replaced with same role count':
          profileData(
        roles: {
          UserRole.systemAdmin,
          UserRole.finance,
        },
      ),
    };

    for (final entry in changedProfiles.entries) {
      test(entry.key, () async {
        harness.finalData = entry.value;

        final result = await harness.fetch();

        expectBlocked(result);

        expect(
          harness.lastVerification
              ?.isVerified,
          isTrue,
        );

        expect(harness.profileReadCount, 2);
        expect(harness.verificationCount, 1);
        expect(harness.permissionReadCount, 1);

        expect(
          harness.events,
          [
            'profile-1',
            'verify',
            'permissions',
            'profile-2',
          ],
        );
      });
    }
  });

  // ==========================================
  // GROUP F
  // Session changes during integration
  //
  // 3 stages x 3 changes
  // 9 tests
  // ==========================================

  group('F - Session security during integration', () {
    final securityChanges =
        <String, void Function(
          VerifiedProfileHarness
        )>{
      'service unavailable':
          (h) => h.serviceReady = false,

      'recovery restricted':
          (h) => h.recoveryRestricted = true,

      'session replaced':
          (h) => h.identity = differentSession,
    };

    const expectedErrors = {
      'service unavailable':
          AccessProfileError.serviceUnavailable,

      'recovery restricted':
          AccessProfileError.recoveryRestricted,

      'session replaced':
          AccessProfileError.sessionChanged,
    };

    for (final entry
        in securityChanges.entries) {
      for (var stage = 1;
          stage <= 3;
          stage++) {
        final currentStage = stage;

        test(
          'Stage $currentStage: ${entry.key}',
          () async {
            if (currentStage == 1) {
              harness.afterProfileRead =
                  (number) {
                if (number == 1) {
                  entry.value(harness);
                }
              };

            } else if (currentStage == 2) {
              harness.afterVerification = () {
                entry.value(harness);
              };

            } else {
              harness.afterProfileRead =
                  (number) {
                if (number == 2) {
                  entry.value(harness);
                }
              };
            }

            final result =
                await harness.fetch();

            expectBlocked(
              result,
              error: expectedErrors[entry.key],
              denied:
                  entry.key !=
                  'service unavailable',
            );

            expect(
              harness.profileReadCount,
              currentStage == 3 ? 2 : 1,
            );

            expect(
              harness.verificationCount,
              currentStage == 1 ? 0 : 1,
            );

            expect(
              harness.permissionReadCount,
              currentStage == 1 ? 0 : 1,
            );
          },
        );
      }
    }
  });

  // ==========================================
  // GROUP G
  // Timeout and exceptions
  // 7 tests
  // ==========================================

  group('G - Timeout and exceptions', () {
    test('G01 - rejects zero timeout',
        () async {
      final result = await harness.fetch(
        timeout: Duration.zero,
      );

      expectBlocked(
        result,
        error: AccessProfileError.timeout,
        denied: false,
      );

      expect(harness.profileReadCount, 0);
      expect(harness.verificationCount, 0);
    });

    test('G02 - rejects negative timeout',
        () async {
      final result = await harness.fetch(
        timeout: const Duration(
          seconds: -1,
        ),
      );

      expectBlocked(
        result,
        error: AccessProfileError.timeout,
        denied: false,
      );

      expect(harness.profileReadCount, 0);
      expect(harness.verificationCount, 0);
    });

    test('G03 - first profile read times out',
        () async {
      final completer =
          Completer<Object?>();

      harness.profileReader = (_) =>
          completer.future;

      final result = await harness.fetch(
        timeout: const Duration(
          milliseconds: 100,
        ),
      );

      expectBlocked(
        result,
        error: AccessProfileError.timeout,
        denied: false,
      );

      expect(harness.profileReadCount, 1);
      expect(harness.verificationCount, 0);

      completer.complete(
        profileData(),
      );

      await Future<void>.delayed(
        Duration.zero,
      );

      expect(result.isReady, isFalse);
      expect(harness.verificationCount, 0);
    });

    test('G04 - verification exceeds total budget',
        () async {
      final completer =
          Completer<Object?>();

      harness.permissionReader = () =>
          completer.future;

      final result = await harness.fetch(
        timeout: const Duration(
          milliseconds: 100,
        ),
      );

      expectBlocked(
        result,
        error: AccessProfileError.timeout,
        denied: false,
      );

      expect(harness.profileReadCount, 1);
      expect(harness.verificationCount, 1);

      completer.complete(
        referenceRows(originalRoles),
      );

      await Future<void>.delayed(
        Duration.zero,
      );

      expect(result.isReady, isFalse);
      expect(harness.profileReadCount, 1);
    });

    test('G05 - final profile read times out',
        () async {
      final completer =
          Completer<Object?>();

      harness.profileReader = (number) {
        if (number == 1) {
          return Future<Object?>.value(
            profileData(),
          );
        }

        return completer.future;
      };

      final result = await harness.fetch(
        timeout: const Duration(
          milliseconds: 100,
        ),
      );

      expectBlocked(
        result,
        error: AccessProfileError.timeout,
        denied: false,
      );

      expect(harness.profileReadCount, 2);
      expect(harness.verificationCount, 1);

      completer.complete(
        profileData(),
      );

      await Future<void>.delayed(
        Duration.zero,
      );

      expect(result.isReady, isFalse);
    });

    test('G06 - verification callback throws',
        () async {
      harness.customVerification = () {
        throw StateError(
          'Verification unavailable',
        );
      };

      final result = await harness.fetch();

      expectBlocked(
        result,
        error: AccessProfileError.requestFailed,
        denied: false,
      );

      expect(harness.profileReadCount, 1);
      expect(harness.verificationCount, 1);
    });

    test('G07 - final profile request fails',
        () async {
      harness.profileReader = (number) async {
        if (number == 1) {
          return profileData();
        }

        throw StateError(
          'Final profile request failed',
        );
      };

      final result = await harness.fetch();

      expectBlocked(
        result,
        error: AccessProfileError.requestFailed,
        denied: false,
      );

      expect(
        harness.lastVerification
            ?.isVerified,
        isTrue,
      );

      expect(harness.profileReadCount, 2);
      expect(harness.verificationCount, 1);
    });
  });

  // ==========================================
  // GROUP H
  // Exhaustive role combinations
  //
  // 255 tests
  //
  // Each test verifies:
  // 1. Correct profile and permissions.
  // 2. Changed permission snapshot.
  // 3. Changed final profile.
  // ==========================================

  group('H - Exhaustive role combinations', () {
    final allRoles =
        roleReference.keys.toList();

    for (var mask = 1; mask < 256; mask++) {
      final roles = <UserRole>{
        for (var index = 0;
            index < allRoles.length;
            index++)
          if ((mask & (1 << index)) != 0)
            allRoles[index],
      };

      test('H - role combination $mask',
          () async {
        // ====================================
        // 1. Valid integration
        // ====================================

        final validHarness =
            VerifiedProfileHarness();

        validHarness.useRoles(roles);

        final rows =
            referenceRows(roles);

        final valid =
            await validHarness.fetch();

        expectReady(
          valid,
          roles: roles,
        );

        expect(
          validHarness.profileReadCount,
          2,
        );

        expect(
          validHarness.verificationCount,
          1,
        );

        expect(
          validHarness.permissionReadCount,
          1,
        );

        expect(
          validHarness.lastVerification
              ?.actualAssignmentCount,
          rows.length,
        );

        // ====================================
        // 2. Permission snapshot mutation
        // ====================================

        final mismatchHarness =
            VerifiedProfileHarness();

        mismatchHarness.useRoles(roles);

        mismatchHarness.permissionData = [
          ...rows,

          permissionRow(
            roles.first.code,
            'dashboard.restore',
          ),
        ];

        final mismatch =
            await mismatchHarness.fetch();

        expectBlocked(
          mismatch,
          error: AccessProfileError.invalidData,
          denied: false,
        );

        expect(
          mismatchHarness.lastVerification
              ?.error,
          PermissionVerificationError
              .parityMismatch,
        );

        expect(
          mismatchHarness.profileReadCount,
          1,
        );

        expect(
          mismatchHarness.verificationCount,
          1,
        );

        // ====================================
        // 3. Changed final profile
        // ====================================

        final changedHarness =
            VerifiedProfileHarness();

        changedHarness.useRoles(roles);

        final changedRoles = {...roles}
          ..remove(roles.first);

        changedHarness.finalData =
            profileData(
          roles: changedRoles,
        );

        final changed =
            await changedHarness.fetch();

        expectBlocked(changed);

        expect(
          changedHarness.lastVerification
              ?.isVerified,
          isTrue,
        );

        expect(
          changedHarness.profileReadCount,
          2,
        );

        expect(
          changedHarness.verificationCount,
          1,
        );

        expect(
          changedHarness.permissionReadCount,
          1,
        );

        expect(valid.isReady, isTrue);
        expect(mismatch.isReady, isFalse);
        expect(changed.isReady, isFalse);
      });
    }
  });
}
