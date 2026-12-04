import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/services/session_activity_storage.dart';

import 'session_coordinator_test.dart'
    as coordinator_test;

const sessionId =
    coordinator_test.testSessionId;

final referenceTime = DateTime.utc(
  2026, 12, 4, 8,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );
  });

  test(
    'Separate termination marker overrides activity record',
    () async {
      await SessionActivityStorage.saveActivity(
        sessionId: sessionId,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage
          .markTerminationPending(
        sessionId: sessionId,
        lastActivityAt: referenceTime,
      );

      final preferences =
          await SharedPreferences.getInstance();

      await preferences.reload();

      expect(
        preferences.containsKey(
          SessionActivityStorage
              .terminationKey(sessionId),
        ),
        isTrue,
      );

      await preferences.setString(
        SessionActivityStorage
            .storageKey(sessionId),
        jsonEncode({
          'version': 1,
          'sessionId': sessionId,
          'lastActivityAt': referenceTime
              .add(
                const Duration(minutes: 5),
              )
              .toIso8601String(),
          'terminationPending': false,
        }),
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      expect(
        record!.terminationPending,
        isTrue,
      );
    },
  );

  test(
    'Corrupted activity does not prevent termination marker',
    () async {
      final preferences =
          await SharedPreferences.getInstance();

      await preferences.setString(
        SessionActivityStorage
            .storageKey(sessionId),
        'corrupted-json',
      );

      await SessionActivityStorage
          .markTerminationPending(
        sessionId: sessionId,
        lastActivityAt: referenceTime,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      expect(
        record!.terminationPending,
        isTrue,
      );

      expect(
        record.lastActivityAt,
        referenceTime,
      );
    },
  );

  test(
    'Corrupted termination marker can be repaired',
    () async {
      final preferences =
          await SharedPreferences.getInstance();

      await preferences.setString(
        SessionActivityStorage
            .terminationKey(sessionId),
        'invalid-timestamp',
      );

      await expectLater(
        SessionActivityStorage.read(
          sessionId: sessionId,
        ),
        throwsFormatException,
      );

      await SessionActivityStorage
          .markTerminationPending(
        sessionId: sessionId,
        lastActivityAt: referenceTime,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      expect(
        record!.terminationPending,
        isTrue,
      );
    },
  );

  test(
    'Queued activity cannot override pending termination',
    () async {
      final termination =
          SessionActivityStorage
              .markTerminationPending(
        sessionId: sessionId,
        lastActivityAt: referenceTime,
      );

      final activity =
          SessionActivityStorage.saveActivity(
        sessionId: sessionId,
        lastActivityAt: referenceTime.add(
          const Duration(minutes: 1),
        ),
      );

      final rejected = expectLater(
        activity,
        throwsStateError,
      );

      await termination;
      await rejected;

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      expect(
        record!.terminationPending,
        isTrue,
      );
    },
  );

  test(
    'Legacy pending termination remains compatible',
    () async {
      final preferences =
          await SharedPreferences.getInstance();

      await preferences.setString(
        SessionActivityStorage
            .storageKey(sessionId),
        jsonEncode({
          'version': 1,
          'sessionId': sessionId,
          'lastActivityAt':
              referenceTime.toIso8601String(),
          'terminationPending': true,
        }),
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      expect(
        record!.terminationPending,
        isTrue,
      );

      await expectLater(
        SessionActivityStorage.saveActivity(
          sessionId: sessionId,
          lastActivityAt: referenceTime,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'Confirmed termination clears activity and marker',
    () async {
      await SessionActivityStorage.saveActivity(
        sessionId: sessionId,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage
          .markTerminationPending(
        sessionId: sessionId,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage.clear(
        sessionId: sessionId,
        sessionTerminationConfirmed: true,
      );

      final preferences =
          await SharedPreferences.getInstance();

      await preferences.reload();

      expect(
        preferences.containsKey(
          SessionActivityStorage
              .storageKey(sessionId),
        ),
        isFalse,
      );

      expect(
        preferences.containsKey(
          SessionActivityStorage
              .terminationKey(sessionId),
        ),
        isFalse,
      );

      expect(
        await SessionActivityStorage.read(
          sessionId: sessionId,
        ),
        isNull,
      );
    },
  );

  test(
    'Corrupted restored session can still log out',
    () async {
      final fixture =
          coordinator_test.CoordinatorFixture();

      try {
        final preferences =
            await SharedPreferences.getInstance();

        await preferences.setString(
          SessionActivityStorage
              .storageKey(sessionId),
          'invalid-json',
        );

        await fixture.start(
          isNewSession: false,
        );

        expect(
          fixture.coordinator
              .allowsProtectedContent,
          isFalse,
        );

        await fixture.coordinator.logout();

        expect(fixture.logoutCalls, 1);

        expect(fixture.exists, isFalse);

        expect(
          fixture.coordinator.isEnded,
          isTrue,
        );

        expect(await fixture.read(), isNull);
      } finally {
        fixture.dispose();
      }
    },
  );

  test(
    'Future activity timestamp blocks restored session',
    () async {
      final fixture =
          coordinator_test.CoordinatorFixture();

      try {
        await SessionActivityStorage
            .saveActivity(
          sessionId: sessionId,
          lastActivityAt: fixture.now.add(
            const Duration(minutes: 10),
          ),
        );

        await fixture.start(
          isNewSession: false,
        );

        expect(
          fixture.coordinator.isStorageReady,
          isFalse,
        );

        expect(
          fixture.coordinator
              .allowsProtectedContent,
          isFalse,
        );

        expect(
          fixture.coordinator.errorMessage,
          isNotNull,
        );

        await fixture.coordinator.logout();

        expect(fixture.logoutCalls, 1);
        expect(fixture.exists, isFalse);
      } finally {
        fixture.dispose();
      }
    },
  );
}
