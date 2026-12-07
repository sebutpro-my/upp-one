import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/permission_verification_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/security/permission_assignment_parser.dart';
import 'package:upp_one/core/security/permission_parity_validator.dart';
import 'package:upp_one/core/services/permission_verification_service.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/core/services/supabase_permission_service.dart';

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

const differentUser = AccessSessionIdentity(
  userId: 'user-002',
  sessionId: 'session-001',
);

const differentSession = AccessSessionIdentity(
  userId: 'user-001',
  sessionId: 'session-002',
);

const invalidIdentity = AccessSessionIdentity(
  userId: '',
  sessionId: 'session-001',
);

// ============================================
// TEST HELPERS
// ============================================

Map<String, Object?> row(
  Object? role,
  Object? permission,
) {
  return {
    'role_code': role,
    'permission_code': permission,
  };
}

List<Map<String, Object?>> referenceRows(
  Set<UserRole> roles,
) {
  final rows = <Map<String, Object?>>[];

  for (final role in roles) {
    final values = roleReference[role]!;

    for (var i = 0; i < modules.length; i++) {
      if (values[i].isEmpty) {
        continue;
      }

      for (final action in values[i].split(' ')) {
        rows.add(
          row(
            role.code,
            '${modules[i]}.$action',
          ),
        );
      }
    }
  }

  return rows;
}

UserAccessProfile makeProfile({
  Set<UserRole> roles = originalRoles,
  UserAccessStatus status =
      UserAccessStatus.active,
  String userId = 'user-001',
}) {
  return UserAccessProfile(
    userId: userId,
    roles: roles,
    status: status,
  );
}

PermissionVerificationResult modelResult({
  UserAccessProfile? profile,
  Object? data,
}) {
  final parity =
      PermissionParityValidator.validate(
    profile: profile ?? makeProfile(),
    snapshot: PermissionAssignmentParser.parse(
      data ?? referenceRows(originalRoles),
    ),
  );

  return PermissionVerificationResult.fromParity(
    parity,
  );
}

void expectVerified(
  PermissionVerificationResult result, {
  required int assignments,
  required int permissions,
}) {
  expect(
    result.status,
    PermissionVerificationStatus.verified,
  );

  expect(result.isVerified, isTrue);
  expect(result.isBlocked, isFalse);
  expect(result.isRejected, isFalse);
  expect(result.isFailed, isFalse);
  expect(result.error, isNull);
  expect(result.hasParityResult, isTrue);
  expect(result.parityResult?.isMatched, isTrue);
  expect(result.parityErrors, isEmpty);

  expect(
    result.expectedAssignmentCount,
    assignments,
  );

  expect(
    result.actualAssignmentCount,
    assignments,
  );

  expect(
    result.expectedPermissionCount,
    permissions,
  );

  expect(
    result.actualPermissionCount,
    permissions,
  );

  expect(result.missingRoleCount, 0);
  expect(result.unexpectedRoleCount, 0);
  expect(result.missingAssignmentCount, 0);
  expect(result.unexpectedAssignmentCount, 0);
  expect(result.missingPermissionCount, 0);
  expect(result.unexpectedPermissionCount, 0);
}

void expectBlocked(
  PermissionVerificationResult result,
  PermissionVerificationError error, {
  required bool rejected,
  bool hasParity = false,
}) {
  expect(result.isVerified, isFalse);
  expect(result.isBlocked, isTrue);
  expect(result.isRejected, rejected);
  expect(result.isFailed, !rejected);
  expect(result.error, error);

  expect(
    result.status,
    rejected
        ? PermissionVerificationStatus.rejected
        : PermissionVerificationStatus.failed,
  );

  expect(
    result.hasParityResult,
    hasParity,
  );

  if (!hasParity) {
    expect(result.parityResult, isNull);
    expect(result.parityErrors, isEmpty);

    expect(result.expectedAssignmentCount, isNull);
    expect(result.actualAssignmentCount, isNull);

    expect(result.expectedPermissionCount, isNull);
    expect(result.actualPermissionCount, isNull);

    expect(result.missingRoleCount, isNull);
    expect(result.unexpectedRoleCount, isNull);

    expect(result.missingAssignmentCount, isNull);
    expect(result.unexpectedAssignmentCount, isNull);

    expect(result.missingPermissionCount, isNull);
    expect(result.unexpectedPermissionCount, isNull);
  }
}

class VerificationHarness {
  bool serviceReady = true;

  bool recoveryRestricted = false;

  AccessSessionIdentity? identity =
      originalIdentity;

  AccessSessionIdentity expectedIdentity =
      originalIdentity;

  UserAccessProfile profile = makeProfile();

  Object? response =
      referenceRows(originalRoles);

  int readCount = 0;
  int serviceChecks = 0;
  int recoveryChecks = 0;
  int identityChecks = 0;

  Duration? receivedTimeout;

  AccessSessionIdentity? receivedIdentity;

  Future<Object?> Function()? onRead;

  bool Function(int)? onServiceCheck;

  bool Function(int)? onRecoveryCheck;

  AccessSessionIdentity? Function(int)?
      onIdentityCheck;

  Future<PermissionVerificationResult> verify({
    Duration timeout =
        PermissionVerificationService.requestTimeout,
  }) {
    return PermissionVerificationService.verifyWith(
      profile: profile,
      expectedIdentity: expectedIdentity,

      isServiceReady: () {
        serviceChecks++;

        return onServiceCheck?.call(
              serviceChecks,
            ) ??
            serviceReady;
      },

      isRecoveryRestricted: () {
        recoveryChecks++;

        return onRecoveryCheck?.call(
              recoveryChecks,
            ) ??
            recoveryRestricted;
      },

      identityProvider: () {
        identityChecks++;

        if (onIdentityCheck != null) {
          return onIdentityCheck!(
            identityChecks,
          );
        }

        return identity;
      },

      readPermissions: ({
        required AccessSessionIdentity
            expectedIdentity,
        required Duration timeout,
      }) {
        readCount++;

        receivedTimeout = timeout;

        receivedIdentity =
            expectedIdentity;

        if (onRead != null) {
          return onRead!();
        }

        return Future<Object?>.value(
          response,
        );
      },

      timeout: timeout,
    );
  }
}

// ============================================
// AUTOMATED TESTS
// ============================================

void main() {
  late VerificationHarness harness;

  setUp(() {
    harness = VerificationHarness();
  });

  // ==========================================
  // GROUP A
  // Verification result model
  // 12 tests
  // ==========================================

  group('A - Verification result model', () {
    final rejectedResults = {
      PermissionVerificationError.accountNotEligible:
          PermissionVerificationResult.accountNotEligible,
      PermissionVerificationError.recoveryRestricted:
          PermissionVerificationResult.recoveryRestricted,
      PermissionVerificationError.unauthenticated:
          PermissionVerificationResult.unauthenticated,
      PermissionVerificationError.sessionChanged:
          PermissionVerificationResult.sessionChanged,
    };

    for (final entry in rejectedResults.entries) {
      test('A - rejected ${entry.key.name}', () {
        expectBlocked(
          entry.value,
          entry.key,
          rejected: true,
        );
      });
    }

    final failedResults = {
      PermissionVerificationError.serviceUnavailable:
          PermissionVerificationResult.serviceUnavailable,
      PermissionVerificationError.invalidResponse:
          PermissionVerificationResult.invalidResponse,
      PermissionVerificationError.timeout:
          PermissionVerificationResult.timeout,
      PermissionVerificationError.requestFailed:
          PermissionVerificationResult.requestFailed,
    };

    for (final entry in failedResults.entries) {
      test('A - failed ${entry.key.name}', () {
        expectBlocked(
          entry.value,
          entry.key,
          rejected: false,
        );
      });
    }

    test('A09 - matched parity becomes verified', () {
      final result = modelResult();

      expectVerified(
        result,
        assignments: 33,
        permissions: 32,
      );
    });

    test('A10 - mismatch preserves diagnostics', () {
      final result = modelResult(
        data: <Object?>[],
      );

      expectBlocked(
        result,
        PermissionVerificationError.parityMismatch,
        rejected: true,
        hasParity: true,
      );

      expect(result.expectedAssignmentCount, 33);
      expect(result.actualAssignmentCount, 0);
      expect(result.missingRoleCount, 2);
      expect(result.missingAssignmentCount, 33);
      expect(result.missingPermissionCount, 32);
      expect(result.parityErrors, isNotEmpty);
    });

    test('A11 - ineligible parity remains rejected', () {
      final result = modelResult(
        profile: makeProfile(
          status: UserAccessStatus.suspended,
        ),
        data: <Object?>[],
      );

      expectBlocked(
        result,
        PermissionVerificationError.accountNotEligible,
        rejected: true,
        hasParity: true,
      );

      expect(result.expectedAssignmentCount, 0);
      expect(result.actualAssignmentCount, 0);

      expect(
        result.parityErrors,
        {
          PermissionParityError.accountNotEligible,
        },
      );
    });

    test('A12 - diagnostic error sets are immutable', () {
      final result = modelResult(
        data: <Object?>[],
      );

      expect(result.parityErrors, isNotEmpty);

      expect(
        () => result.parityErrors.clear(),
        throwsA(isA<UnsupportedError>()),
      );

      expect(
        () => PermissionVerificationResult
            .timeout
            .parityErrors
            .add(
              PermissionParityError.missingRoles,
            ),
        throwsA(isA<UnsupportedError>()),
      );

      expect(result.isBlocked, isTrue);
    });
  });

  // ==========================================
  // GROUP B
  // Successful verification
  // 5 tests
  // ==========================================

  group('B - Successful verification', () {
    test('B01 - verifies original two-role account', () async {
      final result = await harness.verify();

      expectVerified(
        result,
        assignments: 33,
        permissions: 32,
      );

      expect(harness.readCount, 1);
      expect(harness.serviceChecks, 3);
      expect(harness.recoveryChecks, 3);
      expect(harness.identityChecks, 3);
    });

    test('B02 - verifies technical officer', () async {
      const roles = {
        UserRole.technicalOfficer,
      };

      harness.profile = makeProfile(
        roles: roles,
      );

      harness.response =
          referenceRows(roles);

      final result = await harness.verify();

      expectVerified(
        result,
        assignments: 24,
        permissions: 24,
      );
    });

    test('B03 - verifies all eight roles', () async {
      final roles = UserRole.values.toSet();

      harness.profile = makeProfile(
        roles: roles,
      );

      harness.response =
          referenceRows(roles);

      final result = await harness.verify();

      expectVerified(
        result,
        assignments: 154,
        permissions: 56,
      );
    });

    test('B04 - accepts reversed row order', () async {
      harness.response =
          referenceRows(originalRoles)
              .reversed
              .toList();

      final result = await harness.verify();

      expectVerified(
        result,
        assignments: 33,
        permissions: 32,
      );
    });

    test('B05 - forwards identity and timeout budget', () async {
      const budget = Duration(seconds: 5);

      final result = await harness.verify(
        timeout: budget,
      );

      expectVerified(
        result,
        assignments: 33,
        permissions: 32,
      );

      expect(
        originalIdentity.matches(
          harness.receivedIdentity,
        ),
        isTrue,
      );

      final received =
          harness.receivedTimeout!;

      expect(
        received.inMicroseconds,
        greaterThan(0),
      );

      expect(
        received.inMicroseconds,
        lessThanOrEqualTo(
          budget.inMicroseconds,
        ),
      );

      expect(harness.readCount, 1);
    });
  });

  // ==========================================
  // GROUP C
  // Pre-request security checks
  // 8 tests
  // ==========================================

  group('C - Pre-request security', () {
    void reject(
      String name,
      void Function(VerificationHarness) setup,
      PermissionVerificationError error, {
      bool rejected = true,
    }) {
      test(name, () async {
        setup(harness);

        final result = await harness.verify();

        expectBlocked(
          result,
          error,
          rejected: rejected,
        );

        expect(harness.readCount, 0);
      });
    }

    reject(
      'C01 - unavailable service',
      (h) => h.serviceReady = false,
      PermissionVerificationError.serviceUnavailable,
      rejected: false,
    );

    reject(
      'C02 - recovery restricted',
      (h) => h.recoveryRestricted = true,
      PermissionVerificationError.recoveryRestricted,
    );

    reject(
      'C03 - missing identity',
      (h) => h.identity = null,
      PermissionVerificationError.unauthenticated,
    );

    reject(
      'C04 - invalid current identity',
      (h) => h.identity = invalidIdentity,
      PermissionVerificationError.unauthenticated,
    );

    reject(
      'C05 - invalid expected identity',
      (h) => h.expectedIdentity = invalidIdentity,
      PermissionVerificationError.unauthenticated,
    );

    reject(
      'C06 - different user',
      (h) => h.identity = differentUser,
      PermissionVerificationError.sessionChanged,
    );

    reject(
      'C07 - different session',
      (h) => h.identity = differentSession,
      PermissionVerificationError.sessionChanged,
    );

    reject(
      'C08 - profile belongs to different user',
      (h) => h.profile = makeProfile(
        userId: 'user-002',
      ),
      PermissionVerificationError.sessionChanged,
    );
  });

  // ==========================================
  // GROUP D
  // Post-request security checks
  // 5 tests
  // ==========================================

  group('D - Post-request security', () {
    void reject(
      String name,
      void Function(VerificationHarness) change,
      PermissionVerificationError error, {
      bool rejected = true,
    }) {
      test(name, () async {
        harness.onRead = () async {
          change(harness);

          return harness.response;
        };

        final result = await harness.verify();

        expectBlocked(
          result,
          error,
          rejected: rejected,
        );

        expect(harness.readCount, 1);
      });
    }

    reject(
      'D01 - service lost during read',
      (h) => h.serviceReady = false,
      PermissionVerificationError.serviceUnavailable,
      rejected: false,
    );

    reject(
      'D02 - recovery begins during read',
      (h) => h.recoveryRestricted = true,
      PermissionVerificationError.recoveryRestricted,
    );

    reject(
      'D03 - logout during read',
      (h) => h.identity = null,
      PermissionVerificationError.sessionChanged,
    );

    reject(
      'D04 - user changes during read',
      (h) => h.identity = differentUser,
      PermissionVerificationError.sessionChanged,
    );

    reject(
      'D05 - session changes during read',
      (h) => h.identity = differentSession,
      PermissionVerificationError.sessionChanged,
    );
  });

  // ==========================================
  // GROUP E
  // Final security checks
  // 5 tests
  // ==========================================

  group('E - Final session security', () {
    test('E01 - service unavailable at final check', () async {
      harness.onServiceCheck =
          (count) => count < 3;

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.serviceUnavailable,
        rejected: false,
      );

      expect(harness.serviceChecks, 3);
      expect(harness.readCount, 1);
    });

    test('E02 - recovery restricted at final check', () async {
      harness.onRecoveryCheck =
          (count) => count >= 3;

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.recoveryRestricted,
        rejected: true,
      );

      expect(harness.recoveryChecks, 3);
      expect(harness.readCount, 1);
    });

    final finalIdentities =
        <String, AccessSessionIdentity?>{
      'E03 - logout at final check': null,
      'E04 - user changes at final check':
          differentUser,
      'E05 - session changes at final check':
          differentSession,
    };

    for (final entry in finalIdentities.entries) {
      test(entry.key, () async {
        harness.onIdentityCheck = (count) {
          return count >= 3
              ? entry.value
              : originalIdentity;
        };

        final result = await harness.verify();

        expectBlocked(
          result,
          PermissionVerificationError.sessionChanged,
          rejected: true,
        );

        expect(harness.identityChecks, 3);
        expect(harness.readCount, 1);
      });
    }
  });

  // ==========================================
  // GROUP F
  // Ineligible accounts
  // 4 tests
  // ==========================================

  group('F - Account eligibility', () {
    const statuses = [
      UserAccessStatus.inactive,
      UserAccessStatus.suspended,
      UserAccessStatus.pending,
    ];

    for (final status in statuses) {
      test('F - rejects ${status.code}', () async {
        harness.profile = makeProfile(
          status: status,
        );

        final result = await harness.verify();

        expectBlocked(
          result,
          PermissionVerificationError.accountNotEligible,
          rejected: true,
        );

        expect(harness.readCount, 0);
      });
    }

    test('F04 - active account without roles', () async {
      harness.profile = makeProfile(
        roles: {},
      );

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.accountNotEligible,
        rejected: true,
      );

      expect(harness.readCount, 0);
    });
  });

  // ==========================================
  // GROUP G
  // Parser error mapping
  // 7 tests
  // ==========================================

  group('G - Invalid permission response', () {
    final invalidResponses = <String, Object?>{
      'G01 - invalid response': null,

      'G02 - invalid row': [null],

      'G03 - invalid role code': [
        row(null, 'dashboard.view'),
      ],

      'G04 - invalid permission code': [
        row('technical_officer', ''),
      ],

      'G05 - unknown role': [
        row('super_admin', 'dashboard.view'),
      ],

      'G06 - unknown permission': [
        row('technical_officer', 'projects.delete'),
      ],

      'G07 - duplicate assignment': [
        row('technical_officer', 'dashboard.view'),
        row('technical_officer', 'dashboard.view'),
      ],
    };

    for (final entry in invalidResponses.entries) {
      test(entry.key, () async {
        harness.response = entry.value;

        final result = await harness.verify();

        expectBlocked(
          result,
          PermissionVerificationError.invalidResponse,
          rejected: false,
        );

        expect(harness.readCount, 1);
      });
    }
  });

  // ==========================================
  // GROUP H
  // Permission parity mismatch
  // 6 tests
  // ==========================================

  group('H - Permission parity mismatch', () {
    test('H01 - missing unique permission', () async {
      harness.response =
          referenceRows(originalRoles)
            ..removeWhere(
              (item) =>
                  item['role_code'] ==
                      'technical_officer' &&
                  item['permission_code'] ==
                      'projects.update',
            );

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.parityMismatch,
        rejected: true,
        hasParity: true,
      );

      expect(result.missingAssignmentCount, 1);
      expect(result.missingPermissionCount, 1);
      expect(result.actualAssignmentCount, 32);
      expect(result.actualPermissionCount, 31);
    });

    test('H02 - unexpected approval permission', () async {
      harness.response =
          referenceRows(originalRoles)
            ..add(
              row(
                'technical_officer',
                'projects.approve',
              ),
            );

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.parityMismatch,
        rejected: true,
        hasParity: true,
      );

      expect(result.unexpectedAssignmentCount, 1);
      expect(result.unexpectedPermissionCount, 1);
    });

    test('H03 - missing shared mapping', () async {
      harness.response =
          referenceRows(originalRoles)
            ..removeWhere(
              (item) =>
                  item['role_code'] ==
                      'system_admin' &&
                  item['permission_code'] ==
                      'dashboard.view',
            );

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.parityMismatch,
        rejected: true,
        hasParity: true,
      );

      expect(result.missingAssignmentCount, 1);
      expect(result.missingPermissionCount, 0);

      expect(
        result.parityResult
            ?.hasEffectivePermissionParity,
        isTrue,
      );

      expect(
        result.parityResult?.hasAssignmentParity,
        isFalse,
      );
    });

    test('H04 - equal counts with wrong contents', () async {
      final rows = referenceRows(originalRoles);

      final target = rows.firstWhere(
        (item) =>
            item['role_code'] ==
                'technical_officer' &&
            item['permission_code'] ==
                'projects.update',
      );

      target['permission_code'] =
          'projects.approve';

      harness.response = rows;

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.parityMismatch,
        rejected: true,
        hasParity: true,
      );

      expect(result.expectedAssignmentCount, 33);
      expect(result.actualAssignmentCount, 33);
      expect(result.expectedPermissionCount, 32);
      expect(result.actualPermissionCount, 32);

      expect(result.missingAssignmentCount, 1);
      expect(result.unexpectedAssignmentCount, 1);
    });

    test('H05 - unexpected role', () async {
      harness.response =
          referenceRows(originalRoles)
            ..add(
              row(
                'unit_head',
                'dashboard.view',
              ),
            );

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.parityMismatch,
        rejected: true,
        hasParity: true,
      );

      expect(result.unexpectedRoleCount, 1);
      expect(result.unexpectedAssignmentCount, 1);
      expect(result.unexpectedPermissionCount, 0);
    });

    test('H06 - empty server snapshot', () async {
      harness.response = <Object?>[];

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.parityMismatch,
        rejected: true,
        hasParity: true,
      );

      expect(result.missingRoleCount, 2);
      expect(result.missingAssignmentCount, 33);
      expect(result.missingPermissionCount, 32);
    });
  });

  // ==========================================
  // GROUP I
  // PermissionReadError mapping
  // 7 tests
  // ==========================================

  group('I - Permission read error mapping', () {
    const errorMapping = {
      PermissionReadError.serviceUnavailable:
          PermissionVerificationError.serviceUnavailable,

      PermissionReadError.recoveryRestricted:
          PermissionVerificationError.recoveryRestricted,

      PermissionReadError.unauthenticated:
          PermissionVerificationError.unauthenticated,

      PermissionReadError.sessionChanged:
          PermissionVerificationError.sessionChanged,

      PermissionReadError.invalidData:
          PermissionVerificationError.invalidResponse,

      PermissionReadError.timeout:
          PermissionVerificationError.timeout,

      PermissionReadError.requestFailed:
          PermissionVerificationError.requestFailed,
    };

    const rejectedErrors = {
      PermissionReadError.recoveryRestricted,
      PermissionReadError.unauthenticated,
      PermissionReadError.sessionChanged,
    };

    for (final entry in errorMapping.entries) {
      test('I - maps ${entry.key.name}', () async {
        harness.onRead = () async {
          throw PermissionReadException(
            entry.key,
          );
        };

        final result = await harness.verify();

        expectBlocked(
          result,
          entry.value,
          rejected: rejectedErrors.contains(
            entry.key,
          ),
        );

        expect(harness.readCount, 1);
      });
    }
  });

  // ==========================================
  // GROUP J
  // Timeout and unexpected exceptions
  // 6 tests
  // ==========================================

  group('J - Timeout and exceptions', () {
    test('J01 - rejects zero timeout', () async {
      final result = await harness.verify(
        timeout: Duration.zero,
      );

      expectBlocked(
        result,
        PermissionVerificationError.timeout,
        rejected: false,
      );

      expect(harness.readCount, 0);
    });

    test('J02 - rejects negative timeout', () async {
      final result = await harness.verify(
        timeout: const Duration(seconds: -1),
      );

      expectBlocked(
        result,
        PermissionVerificationError.timeout,
        rejected: false,
      );

      expect(harness.readCount, 0);
    });

    test('J03 - rejects late successful response', () async {
      final completer = Completer<Object?>();

      harness.onRead = () => completer.future;

      final result = await harness.verify(
        timeout: const Duration(milliseconds: 50),
      );

      expectBlocked(
        result,
        PermissionVerificationError.timeout,
        rejected: false,
      );

      expect(harness.readCount, 1);

      completer.complete(
        referenceRows(originalRoles),
      );

      await Future<void>.delayed(
        Duration.zero,
      );

      expect(result.isVerified, isFalse);
      expect(result.isBlocked, isTrue);

      expect(harness.serviceChecks, 1);
      expect(harness.identityChecks, 1);
      expect(harness.readCount, 1);
    });

    test('J04 - handles synchronous exception', () async {
      harness.onRead = () {
        throw StateError('Read failed');
      };

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.requestFailed,
        rejected: false,
      );

      expect(harness.readCount, 1);
    });

    test('J05 - handles asynchronous exception', () async {
      harness.onRead = () async {
        throw StateError('Network unavailable');
      };

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.requestFailed,
        rejected: false,
      );

      expect(harness.readCount, 1);
    });

    test('J06 - handles TimeoutException', () async {
      harness.onRead = () async {
        throw TimeoutException('Read timeout');
      };

      final result = await harness.verify();

      expectBlocked(
        result,
        PermissionVerificationError.timeout,
        rejected: false,
      );

      expect(harness.readCount, 1);
    });
  });

  // ==========================================
  // GROUP K
  // All nonempty role combinations
  //
  // 2^8 - 1 = 255 tests
  //
  // Each test:
  // 1. Verifies correct snapshot.
  // 2. Rejects modified snapshot.
  // ==========================================

  group('K - Exhaustive role combinations', () {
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

      test('K - role combination $mask', () async {
        final rows = referenceRows(roles);

        final uniquePermissions = rows
            .map(
              (item) =>
                  item['permission_code'],
            )
            .toSet();

        harness.profile = makeProfile(
          roles: roles,
        );

        harness.response = rows;

        final verified =
            await harness.verify();

        expectVerified(
          verified,
          assignments: rows.length,
          permissions: uniquePermissions.length,
        );

        expect(harness.readCount, 1);

        final modified = [
          ...rows,
          row(
            roles.first.code,
            'dashboard.restore',
          ),
        ];

        harness.response = modified;

        final blocked =
            await harness.verify();

        expectBlocked(
          blocked,
          PermissionVerificationError.parityMismatch,
          rejected: true,
          hasParity: true,
        );

        expect(
          blocked.unexpectedAssignmentCount,
          1,
        );

        expect(
          blocked.unexpectedPermissionCount,
          1,
        );

        expect(
          blocked.expectedAssignmentCount,
          rows.length,
        );

        expect(
          blocked.actualAssignmentCount,
          rows.length + 1,
        );

        expect(harness.readCount, 2);

        // A previous verified result must never
        // convert a new mismatch into success.

        expect(verified.isVerified, isTrue);
        expect(blocked.isVerified, isFalse);
        expect(blocked.isBlocked, isTrue);
      });
    }
  });
}
