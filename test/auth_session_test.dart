import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/services/supabase_session_service.dart';

final referenceTime = DateTime.utc(
  2026,
  12,
  3,
  12,
);

final futureExpiry = referenceTime.add(
  const Duration(hours: 1),
);

final pastExpiry = referenceTime.subtract(
  const Duration(minutes: 1),
);

const testUserId = 'test-user-001';
const testEmail = 'ujian@example.com';

AuthSessionInfo createActiveSession() {
  return AuthSessionInfo(
    userId: testUserId,
    email: testEmail,
    expiresAt: futureExpiry,
  );
}

SupabaseSessionReader createReader({
  required AuthSessionInfo? Function()
      sessionProvider,
  bool isReady = true,
  DateTime Function()? clock,
}) {
  return SupabaseSessionReader(
    isServiceReady: () => isReady,
    sessionProvider: sessionProvider,
    clock: clock ?? () => referenceTime,
  );
}

void main() {
  group('AuthSessionInfo identity validation', () {
    test(
      'Valid user ID and email form valid identity',
      () {
        final info = createActiveSession();

        expect(info.hasValidIdentity, isTrue);
      },
    );

    test(
      'Empty user ID is rejected',
      () {
        final info = AuthSessionInfo(
          userId: '',
          email: testEmail,
          expiresAt: futureExpiry,
        );

        expect(info.hasValidIdentity, isFalse);
      },
    );

    test(
      'Empty email is rejected',
      () {
        final info = AuthSessionInfo(
          userId: testUserId,
          email: '',
          expiresAt: futureExpiry,
        );

        expect(info.hasValidIdentity, isFalse);
      },
    );

    test(
      'Whitespace identity is rejected',
      () {
        final info = AuthSessionInfo(
          userId: '   ',
          email: '   ',
          expiresAt: futureExpiry,
        );

        expect(info.hasValidIdentity, isFalse);

        expect(
          info.isActiveAt(referenceTime),
          isFalse,
        );
      },
    );
  });

  group('AuthSessionInfo expiry validation', () {
    test(
      'Future expiry is available and not expired',
      () {
        final info = createActiveSession();

        expect(info.hasExpiry, isTrue);

        expect(
          info.isExpiredAt(referenceTime),
          isFalse,
        );
      },
    );

    test(
      'Valid identity with future expiry is active',
      () {
        final info = createActiveSession();

        expect(
          info.isActiveAt(referenceTime),
          isTrue,
        );
      },
    );

    test(
      'Past expiry is expired and inactive',
      () {
        final info = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
          expiresAt: pastExpiry,
        );

        expect(
          info.isExpiredAt(referenceTime),
          isTrue,
        );

        expect(
          info.isActiveAt(referenceTime),
          isFalse,
        );
      },
    );

    test(
      'Session expires exactly at expiry boundary',
      () {
        final info = createActiveSession();

        expect(
          info.isExpiredAt(futureExpiry),
          isTrue,
        );

        expect(
          info.isActiveAt(futureExpiry),
          isFalse,
        );

        expect(
          info.remainingDurationAt(futureExpiry),
          Duration.zero,
        );
      },
    );

    test(
      'Missing expiry is inactive',
      () {
        const info = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
        );

        expect(info.hasExpiry, isFalse);

        expect(
          info.isExpiredAt(referenceTime),
          isTrue,
        );

        expect(
          info.isActiveAt(referenceTime),
          isFalse,
        );
      },
    );

    test(
      'Invalid identity cannot be active',
      () {
        final info = AuthSessionInfo(
          userId: '',
          email: testEmail,
          expiresAt: futureExpiry,
        );

        expect(
          info.isActiveAt(referenceTime),
          isFalse,
        );
      },
    );

    test(
      'Remaining duration is calculated correctly',
      () {
        final info = createActiveSession();

        expect(
          info.remainingDurationAt(referenceTime),
          const Duration(hours: 1),
        );

        expect(
          info.remainingDurationAt(
            referenceTime.add(
              const Duration(minutes: 15),
            ),
          ),
          const Duration(minutes: 45),
        );
      },
    );

    test(
      'Expired session has zero remaining duration',
      () {
        final info = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
          expiresAt: pastExpiry,
        );

        expect(
          info.remainingDurationAt(referenceTime),
          Duration.zero,
        );
      },
    );

    test(
      'Missing expiry has no remaining duration',
      () {
        const info = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
        );

        expect(
          info.remainingDurationAt(referenceTime),
          isNull,
        );
      },
    );
  });

  group('Supabase session data conversion', () {
    test(
      'Unix timestamp converts to UTC DateTime',
      () {
        final timestamp =
            futureExpiry.millisecondsSinceEpoch ~/
                1000;

        final info =
            SupabaseSessionReader.fromSessionData(
          userId: testUserId,
          email: testEmail,
          expiresAt: timestamp,
        );

        expect(info, isNotNull);
        expect(info!.userId, testUserId);
        expect(info.email, testEmail);
        expect(info.expiresAt, futureExpiry);
        expect(info.expiresAt!.isUtc, isTrue);
      },
    );

    test(
      'User ID and email are trimmed',
      () {
        final info =
            SupabaseSessionReader.fromSessionData(
          userId: '  $testUserId  ',
          email: '  $testEmail  ',
          expiresAt:
              futureExpiry.millisecondsSinceEpoch ~/
                  1000,
        );

        expect(info, isNotNull);
        expect(info!.userId, testUserId);
        expect(info.email, testEmail);
      },
    );

    test(
      'Empty or whitespace user ID is rejected',
      () {
        final info =
            SupabaseSessionReader.fromSessionData(
          userId: '   ',
          email: testEmail,
          expiresAt:
              futureExpiry.millisecondsSinceEpoch ~/
                  1000,
        );

        expect(info, isNull);
      },
    );

    test(
      'Null email is rejected',
      () {
        final info =
            SupabaseSessionReader.fromSessionData(
          userId: testUserId,
          email: null,
          expiresAt:
              futureExpiry.millisecondsSinceEpoch ~/
                  1000,
        );

        expect(info, isNull);
      },
    );

    test(
      'Whitespace email is rejected',
      () {
        final info =
            SupabaseSessionReader.fromSessionData(
          userId: testUserId,
          email: '   ',
          expiresAt:
              futureExpiry.millisecondsSinceEpoch ~/
                  1000,
        );

        expect(info, isNull);
      },
    );

    test(
      'Non-positive expiry timestamps are rejected',
      () {
        for (final timestamp in [0, -1]) {
          final info =
              SupabaseSessionReader.fromSessionData(
            userId: testUserId,
            email: testEmail,
            expiresAt: timestamp,
          );

          expect(info, isNull);
        }
      },
    );

    test(
      'Missing expiry preserves identity but is inactive',
      () {
        final info =
            SupabaseSessionReader.fromSessionData(
          userId: testUserId,
          email: testEmail,
          expiresAt: null,
        );

        expect(info, isNotNull);
        expect(info!.hasValidIdentity, isTrue);
        expect(info.hasExpiry, isFalse);

        expect(
          info.isActiveAt(referenceTime),
          isFalse,
        );
      },
    );
  });

  group('SupabaseSessionReader behaviour', () {
    test(
      'Uninitialized service does not read session',
      () {
        int calls = 0;

        final reader = createReader(
          isReady: false,
          sessionProvider: () {
            calls++;
            return createActiveSession();
          },
        );

        expect(reader.currentSessionInfo, isNull);
        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
        expect(calls, 0);
      },
    );

    test(
      'Missing session returns null',
      () {
        final reader = createReader(
          sessionProvider: () => null,
        );

        expect(reader.currentSessionInfo, isNull);
        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
      },
    );

    test(
      'Session with invalid identity is rejected',
      () {
        final reader = createReader(
          sessionProvider: () {
            return AuthSessionInfo(
              userId: '',
              email: testEmail,
              expiresAt: futureExpiry,
            );
          },
        );

        expect(reader.currentSessionInfo, isNull);
        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
      },
    );

    test(
      'Valid unexpired session returns active info',
      () {
        final session = createActiveSession();

        final reader = createReader(
          sessionProvider: () => session,
        );

        expect(
          reader.currentSessionInfo,
          same(session),
        );

        expect(
          reader.activeSessionInfo,
          same(session),
        );

        expect(reader.hasActiveSession, isTrue);
      },
    );

    test(
      'Expired session remains readable but inactive',
      () {
        final session = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
          expiresAt: pastExpiry,
        );

        final reader = createReader(
          sessionProvider: () => session,
        );

        expect(
          reader.currentSessionInfo,
          same(session),
        );

        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
      },
    );

    test(
      'Session without expiry is readable but inactive',
      () {
        const session = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
        );

        final reader = createReader(
          sessionProvider: () => session,
        );

        expect(
          reader.currentSessionInfo,
          same(session),
        );

        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
      },
    );

    test(
      'Session provider exception is handled safely',
      () {
        final reader = createReader(
          sessionProvider: () {
            throw StateError(
              'Simulated session read failure',
            );
          },
        );

        expect(reader.currentSessionInfo, isNull);
        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
      },
    );

    test(
      'Service readiness exception is handled safely',
      () {
        final reader = SupabaseSessionReader(
          isServiceReady: () {
            throw StateError(
              'Simulated readiness failure',
            );
          },
          sessionProvider: createActiveSession,
          clock: () => referenceTime,
        );

        expect(reader.currentSessionInfo, isNull);
        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
      },
    );

    test(
      'Reader reflects updated and removed sessions',
      () {
        AuthSessionInfo? session =
            createActiveSession();

        final reader = createReader(
          sessionProvider: () => session,
        );

        expect(reader.hasActiveSession, isTrue);

        session = AuthSessionInfo(
          userId: 'test-user-002',
          email: 'ujian2@example.com',
          expiresAt: futureExpiry,
        );

        expect(
          reader.activeSessionInfo?.userId,
          'test-user-002',
        );

        expect(
          reader.activeSessionInfo?.email,
          'ujian2@example.com',
        );

        session = null;

        expect(reader.currentSessionInfo, isNull);
        expect(reader.activeSessionInfo, isNull);
        expect(reader.hasActiveSession, isFalse);
      },
    );

    test(
      'Reader detects expiry and renewed session data',
      () {
        DateTime clockTime = referenceTime;

        AuthSessionInfo session =
            createActiveSession();

        final reader = createReader(
          sessionProvider: () => session,
          clock: () => clockTime,
        );

        expect(reader.hasActiveSession, isTrue);

        clockTime = futureExpiry;

        expect(reader.hasActiveSession, isFalse);

        session = AuthSessionInfo(
          userId: testUserId,
          email: testEmail,
          expiresAt: clockTime.add(
            const Duration(hours: 1),
          ),
        );

        expect(reader.hasActiveSession, isTrue);
      },
    );
  });
}
