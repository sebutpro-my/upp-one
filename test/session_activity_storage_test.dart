import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/services/session_activity_storage.dart';

const sessionA = 'test-session-a';
const sessionB = 'test-session-b';

final referenceTime = DateTime.utc(
  2026,
  12,
  4,
  8,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );
  });

  test(
    'Missing activity record returns null',
    () async {
      final record =
          await SessionActivityStorage.read(
        sessionId: sessionA,
      );

      expect(record, isNull);
    },
  );

  test(
    'Activity timestamp can be saved and restored',
    () async {
      await SessionActivityStorage.saveActivity(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionA,
      );

      expect(record, isNotNull);
      expect(record!.sessionId, sessionA);

      expect(
        record.lastActivityAt,
        referenceTime,
      );

      expect(
        record.terminationPending,
        isFalse,
      );
    },
  );

  test(
    'New activity updates existing timestamp',
    () async {
      final updatedTime = referenceTime.add(
        const Duration(minutes: 10),
      );

      await SessionActivityStorage.saveActivity(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage.saveActivity(
        sessionId: sessionA,
        lastActivityAt: updatedTime,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionA,
      );

      expect(
        record!.lastActivityAt,
        updatedTime,
      );
    },
  );

  test(
    'Older activity cannot overwrite new timestamp',
    () async {
      await SessionActivityStorage.saveActivity(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      await expectLater(
        SessionActivityStorage.saveActivity(
          sessionId: sessionA,
          lastActivityAt:
              referenceTime.subtract(
            const Duration(minutes: 5),
          ),
        ),
        throwsStateError,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionA,
      );

      expect(
        record!.lastActivityAt,
        referenceTime,
      );
    },
  );

  test(
    'Different sessions have isolated activity records',
    () async {
      final secondTime = referenceTime.add(
        const Duration(minutes: 15),
      );

      await SessionActivityStorage.saveActivity(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage.saveActivity(
        sessionId: sessionB,
        lastActivityAt: secondTime,
      );

      final first =
          await SessionActivityStorage.read(
        sessionId: sessionA,
      );

      final second =
          await SessionActivityStorage.read(
        sessionId: sessionB,
      );

      expect(
        first!.lastActivityAt,
        referenceTime,
      );

      expect(
        second!.lastActivityAt,
        secondTime,
      );
    },
  );

  test(
    'Termination pending is persisted',
    () async {
      await SessionActivityStorage.saveActivity(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage
          .markTerminationPending(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionA,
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
    'Pending termination prevents activity reset',
    () async {
      await SessionActivityStorage
          .markTerminationPending(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      await expectLater(
        SessionActivityStorage.saveActivity(
          sessionId: sessionA,
          lastActivityAt:
              referenceTime.add(
            const Duration(minutes: 1),
          ),
        ),
        throwsStateError,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionA,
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
    'Unconfirmed termination cannot clear record',
    () async {
      await SessionActivityStorage
          .markTerminationPending(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      await expectLater(
        SessionActivityStorage.clear(
          sessionId: sessionA,
          sessionTerminationConfirmed: false,
        ),
        throwsStateError,
      );

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionA,
      );

      expect(
        record!.terminationPending,
        isTrue,
      );
    },
  );

  test(
    'Confirmed termination clears only its own record',
    () async {
      await SessionActivityStorage.saveActivity(
        sessionId: sessionA,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage.saveActivity(
        sessionId: sessionB,
        lastActivityAt: referenceTime,
      );

      await SessionActivityStorage.clear(
        sessionId: sessionA,
        sessionTerminationConfirmed: true,
      );

      final first =
          await SessionActivityStorage.read(
        sessionId: sessionA,
      );

      final second =
          await SessionActivityStorage.read(
        sessionId: sessionB,
      );

      expect(first, isNull);
      expect(second, isNotNull);
    },
  );

  test(
    'Invalid identifiers and corrupted records are rejected',
    () async {
      expect(
        () => SessionActivityStorage.storageKey(
          '',
        ),
        throwsArgumentError,
      );

      expect(
        () => SessionActivityStorage.storageKey(
          'invalid/session',
        ),
        throwsArgumentError,
      );

      final preferences =
          await SharedPreferences.getInstance();

      final key =
          SessionActivityStorage.storageKey(
        sessionA,
      );

      await preferences.setString(
        key,
        'invalid json',
      );

      await expectLater(
        SessionActivityStorage.read(
          sessionId: sessionA,
        ),
        throwsFormatException,
      );

      await preferences.setString(
        key,
        '{"version":1,"sessionId":"wrong-session",'
        '"lastActivityAt":"2026-12-04T08:00:00Z",'
        '"terminationPending":false}',
      );

      await expectLater(
        SessionActivityStorage.read(
          sessionId: sessionA,
        ),
        throwsFormatException,
      );
    },
  );
}
