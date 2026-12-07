import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/core/services/supabase_permission_service.dart';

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

Map<String, Object?> permissionRow({
  String role = 'technical_officer',
  String permission = 'dashboard.view',
}) {
  return {
    'role_code': role,
    'permission_code': permission,
  };
}

Matcher permissionError(
  PermissionReadError error,
) {
  return isA<PermissionReadException>()
      .having(
    (exception) => exception.error,
    'error',
    error,
  );
}

class PermissionServiceHarness {
  bool serviceReady = true;

  bool recoveryRestricted = false;

  AccessSessionIdentity? identity =
      originalIdentity;

  Object? response = <Object?>[
    permissionRow(),
  ];

  int readCount = 0;

  Future<Object?> Function()? onRead;

  AccessSessionIdentity? Function()?
      onIdentity;

  Future<List<Map<String, Object?>>> fetch({
    AccessSessionIdentity expectedIdentity =
        originalIdentity,
    Duration timeout =
        SupabasePermissionService.requestTimeout,
  }) {
    return SupabasePermissionService.fetchWith(
      expectedIdentity: expectedIdentity,

      isServiceReady: () => serviceReady,

      isRecoveryRestricted: () =>
          recoveryRestricted,

      identityProvider: () {
        if (onIdentity != null) {
          return onIdentity!();
        }

        return identity;
      },

      readPermissions: () {
        readCount++;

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

void main() {
  late PermissionServiceHarness harness;

  setUp(() {
    harness = PermissionServiceHarness();
  });

  // ==========================================
  // GROUP A
  // Valid permission responses
  // 6 tests
  // ==========================================

  group('A - Valid permission responses', () {
    test('A01 - accepts empty response',
        () async {
      harness.response = <Object?>[];

      final result = await harness.fetch();

      expect(result, isEmpty);
      expect(harness.readCount, 1);
    });

    test('A02 - reads a single permission',
        () async {
      harness.response = [
        permissionRow(),
      ];

      final result = await harness.fetch();

      expect(result, hasLength(1));

      expect(
        result.single['role_code'],
        'technical_officer',
      );

      expect(
        result.single['permission_code'],
        'dashboard.view',
      );

      expect(harness.readCount, 1);
    });

    test('A03 - preserves multiple rows',
        () async {
      harness.response = [
        permissionRow(),
        permissionRow(
          permission: 'projects.update',
        ),
        permissionRow(
          role: 'system_admin',
          permission: 'accounts.manage',
        ),
      ];

      final result = await harness.fetch();

      expect(result, hasLength(3));

      expect(result, harness.response);
      expect(harness.readCount, 1);
    });

    test(
      'A04 - preserves shared permissions '
      'across different roles',
      () async {
        harness.response = [
          permissionRow(
            role: 'system_admin',
          ),
          permissionRow(
            role: 'technical_officer',
          ),
        ];

        final result = await harness.fetch();

        expect(result, hasLength(2));

        expect(
          result[0]['role_code'],
          'system_admin',
        );

        expect(
          result[1]['role_code'],
          'technical_officer',
        );

        expect(
          result[0]['permission_code'],
          'dashboard.view',
        );

        expect(
          result[1]['permission_code'],
          'dashboard.view',
        );
      },
    );

    test(
      'A05 - preserves unknown nonempty codes '
      'for subsequent semantic validation',
      () async {
        harness.response = [
          permissionRow(
            role: 'unknown_role',
            permission: 'unknown.permission',
          ),
        ];

        final result = await harness.fetch();

        expect(result, hasLength(1));

        expect(
          result.single['role_code'],
          'unknown_role',
        );

        expect(
          result.single['permission_code'],
          'unknown.permission',
        );
      },
    );

    test(
      'A06 - preserves duplicate mappings '
      'for subsequent parity validation',
      () async {
        harness.response = [
          permissionRow(),
          permissionRow(),
        ];

        final result = await harness.fetch();

        expect(result, hasLength(2));
        expect(result[0], result[1]);
      },
    );
  });

  // ==========================================
  // GROUP B
  // Pre-request security checks
  // 8 tests
  // ==========================================

  group('B - Pre-request security', () {
    test('B01 - rejects unavailable service',
        () async {
      harness.serviceReady = false;

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError
                .serviceUnavailable,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });

    test('B02 - rejects recovery session',
        () async {
      harness.recoveryRestricted = true;

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError
                .recoveryRestricted,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });

    test('B03 - rejects missing identity',
        () async {
      harness.identity = null;

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError
                .unauthenticated,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });

    test('B04 - rejects invalid identity',
        () async {
      harness.identity = invalidIdentity;

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError
                .unauthenticated,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });

    test('B05 - rejects invalid expected identity',
        () async {
      await expectLater(
        harness.fetch(
          expectedIdentity: invalidIdentity,
        ),
        throwsA(
          permissionError(
            PermissionReadError
                .unauthenticated,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });

    test('B06 - rejects different user',
        () async {
      harness.identity = differentUser;

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.sessionChanged,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });

    test('B07 - rejects different session',
        () async {
      harness.identity = differentSession;

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.sessionChanged,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });

    test('B08 - handles identity provider failure',
        () async {
      harness.onIdentity = () {
        throw StateError(
          'Identity provider unavailable',
        );
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.requestFailed,
          ),
        ),
      );

      expect(harness.readCount, 0);
    });
  });

  // ==========================================
  // GROUP C
  // Post-request security checks
  // 6 tests
  // ==========================================

  group('C - Post-request security', () {
    test(
      'C01 - rejects service becoming unavailable',
      () async {
        harness.onRead = () async {
          harness.serviceReady = false;

          return harness.response;
        };

        await expectLater(
          harness.fetch(),
          throwsA(
            permissionError(
              PermissionReadError
                  .serviceUnavailable,
            ),
          ),
        );

        expect(harness.readCount, 1);
      },
    );

    test(
      'C02 - rejects recovery restriction '
      'during request',
      () async {
        harness.onRead = () async {
          harness.recoveryRestricted = true;

          return harness.response;
        };

        await expectLater(
          harness.fetch(),
          throwsA(
            permissionError(
              PermissionReadError
                  .recoveryRestricted,
            ),
          ),
        );

        expect(harness.readCount, 1);
      },
    );

    test('C03 - rejects logout during request',
        () async {
      harness.onRead = () async {
        harness.identity = null;

        return harness.response;
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.sessionChanged,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });

    test('C04 - rejects changed user identity',
        () async {
      harness.onRead = () async {
        harness.identity = differentUser;

        return harness.response;
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.sessionChanged,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });

    test('C05 - rejects changed session identity',
        () async {
      harness.onRead = () async {
        harness.identity = differentSession;

        return harness.response;
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.sessionChanged,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });

    test('C06 - rejects invalid replacement identity',
        () async {
      harness.onRead = () async {
        harness.identity = invalidIdentity;

        return harness.response;
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.sessionChanged,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });
  });

  // ==========================================
  // GROUP D
  // Malformed response validation
  // 14 tests
  // ==========================================

  group('D - Response validation', () {
    final invalidResponses = <String, Object?>{
      'D01 - rejects null response':
          null,

      'D02 - rejects map instead of list':
          permissionRow(),

      'D03 - rejects string instead of list':
          'invalid response',

      'D04 - rejects null row':
          <Object?>[null],

      'D05 - rejects string row':
          <Object?>['dashboard.view'],

      'D06 - rejects list row':
          <Object?>[
        ['technical_officer', 'dashboard.view'],
      ],

      'D07 - rejects missing role code':
          <Object?>[
        {
          'permission_code': 'dashboard.view',
        },
      ],

      'D08 - rejects missing permission code':
          <Object?>[
        {
          'role_code': 'technical_officer',
        },
      ],

      'D09 - rejects non-string role code':
          <Object?>[
        {
          'role_code': 123,
          'permission_code': 'dashboard.view',
        },
      ],

      'D10 - rejects non-string permission code':
          <Object?>[
        {
          'role_code': 'technical_officer',
          'permission_code': true,
        },
      ],

      'D11 - rejects empty role code':
          <Object?>[
        permissionRow(role: ''),
      ],

      'D12 - rejects empty permission code':
          <Object?>[
        permissionRow(permission: ''),
      ],

      'D13 - rejects whitespace in role boundaries':
          <Object?>[
        permissionRow(
          role: ' technical_officer',
        ),
      ],

      'D14 - rejects whitespace in permission boundaries':
          <Object?>[
        permissionRow(
          permission: 'dashboard.view ',
        ),
      ],
    };

    for (final entry in invalidResponses.entries) {
      test(entry.key, () async {
        harness.response = entry.value;

        await expectLater(
          harness.fetch(),
          throwsA(
            permissionError(
              PermissionReadError.invalidData,
            ),
          ),
        );

        expect(harness.readCount, 1);
      });
    }
  });

  // ==========================================
  // GROUP E
  // Timeout and exception handling
  // 6 tests
  // ==========================================

  group('E - Timeout and exception handling', () {
    test('E01 - rejects timed-out request',
        () async {
      final completer = Completer<Object?>();

      harness.onRead = () =>
          completer.future;

      await expectLater(
        harness.fetch(
          timeout: const Duration(
            milliseconds: 10,
          ),
        ),
        throwsA(
          permissionError(
            PermissionReadError.timeout,
          ),
        ),
      );

      expect(harness.readCount, 1);

      // A late response must not change
      // the already failed request.
      completer.complete(
        [permissionRow()],
      );

      await Future<void>.delayed(
        Duration.zero,
      );

      expect(harness.readCount, 1);
    });

    test('E02 - handles synchronous read failure',
        () async {
      harness.onRead = () {
        throw StateError(
          'Synchronous read failure',
        );
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.requestFailed,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });

    test('E03 - handles asynchronous read failure',
        () async {
      harness.onRead = () async {
        throw StateError(
          'Asynchronous read failure',
        );
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.requestFailed,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });

    test('E04 - preserves typed permission errors',
        () async {
      harness.onRead = () async {
        throw const PermissionReadException(
          PermissionReadError.invalidData,
        );
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.invalidData,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });

    test('E05 - handles TimeoutException',
        () async {
      harness.onRead = () async {
        throw TimeoutException(
          'Supabase timeout',
        );
      };

      await expectLater(
        harness.fetch(),
        throwsA(
          permissionError(
            PermissionReadError.timeout,
          ),
        ),
      );

      expect(harness.readCount, 1);
    });

    test(
      'E06 - handles post-request identity failure',
      () async {
        var identityCalls = 0;

        harness.onIdentity = () {
          identityCalls++;

          if (identityCalls > 1) {
            throw StateError(
              'Identity no longer available',
            );
          }

          return originalIdentity;
        };

        await expectLater(
          harness.fetch(),
          throwsA(
            permissionError(
              PermissionReadError.requestFailed,
            ),
          ),
        );

        expect(identityCalls, 2);
        expect(harness.readCount, 1);
      },
    );
  });

  // ==========================================
  // GROUP F
  // Immutability and data isolation
  // 4 tests
  // ==========================================

  group('F - Immutability and data isolation', () {
    test('F01 - returned list is immutable',
        () async {
      final result = await harness.fetch();

      expect(
        () => result.add(permissionRow()),
        throwsA(isA<UnsupportedError>()),
      );

      expect(
        () => result.clear(),
        throwsA(isA<UnsupportedError>()),
      );

      expect(result, hasLength(1));
    });

    test('F02 - returned row is immutable',
        () async {
      final result = await harness.fetch();

      expect(
        () => result.single['permission_code'] =
            'projects.approve',
        throwsA(isA<UnsupportedError>()),
      );

      expect(
        result.single['permission_code'],
        'dashboard.view',
      );
    });

    test('F03 - isolates original source map',
        () async {
      final source = permissionRow();

      harness.response = [source];

      final result = await harness.fetch();

      source['role_code'] = 'unit_head';

      source['permission_code'] =
          'projects.approve';

      expect(
        result.single['role_code'],
        'technical_officer',
      );

      expect(
        result.single['permission_code'],
        'dashboard.view',
      );
    });

    test('F04 - isolates original source list',
        () async {
      final source = <Map<String, Object?>>[
        permissionRow(),
      ];

      harness.response = source;

      final result = await harness.fetch();

      source.add(
        permissionRow(
          role: 'unit_head',
          permission: 'projects.approve',
        ),
      );

      source.clear();

      expect(result, hasLength(1));

      expect(
        result.single['permission_code'],
        'dashboard.view',
      );
    });
  });
}
