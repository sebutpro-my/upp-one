import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/controllers/session_controller.dart';
import 'package:upp_one/core/controllers/inactivity_controller.dart';
import 'package:upp_one/core/controllers/session_coordinator.dart';
import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/models/sign_out_result.dart';
import 'package:upp_one/core/services/session_activity_storage.dart';
import 'package:upp_one/core/services/supabase_auth_state_service.dart';

const testSessionId = 'test-session-id';

class CoordinatorFixture {
  DateTime now = DateTime.utc(
    2026, 12, 4, 8,
  );

  bool? exists = true;

  String? currentId = testSessionId;

  bool failLogout = false;

  int logoutCalls = 0;

  final events =
      StreamController<SessionAuthSignal>
          .broadcast(sync: true);

  late final AuthSessionInfo session =
      AuthSessionInfo(
    userId: 'test-user',
    email: 'ujian@example.com',
    expiresAt: now.add(
      const Duration(hours: 2),
    ),
  );

  late final SessionController
      sessionController = SessionController(
    sessionProvider: () =>
        exists == true ? session : null,
    sessionExists: () => exists,
    authEvents: () => events.stream,
    clock: () => now,
  );

  late final InactivityController
      inactivityController =
          InactivityController(
    clock: () => now,
  );

  late final SessionCoordinator coordinator =
      SessionCoordinator(
    sessionId: testSessionId,
    sessionController: sessionController,
    inactivityController: inactivityController,
    currentSessionId: () => currentId,
    sessionExists: () => exists,
    clock: () => now,
    signOutAction: () async {
      logoutCalls++;

      if (failLogout) {
        return const SignOutResult.failed(
          error: SignOutError.networkError,
        );
      }

      exists = false;
      currentId = null;

      events.add(
        SessionAuthSignal.signedOut,
      );

      return const SignOutResult.signedOut();
    },
  );

  Future<void> start({
    bool isNewSession = true,
  }) async {
    sessionController.start();

    await coordinator.start(
      isNewSession: isNewSession,
    );

    await coordinator.settled;
  }

  Future<void> advance(
    Duration duration,
  ) async {
    now = now.add(duration);

    inactivityController.recheck();

    await coordinator.settled;
  }

  Future<SessionActivityRecord?> read() {
    return SessionActivityStorage.read(
      sessionId: testSessionId,
    );
  }

  void dispose() {
    coordinator.dispose();

    inactivityController.dispose();

    sessionController.dispose();

    unawaited(events.close());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CoordinatorFixture fixture;

  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    fixture = CoordinatorFixture();
  });

  tearDown(() {
    fixture.dispose();
  });

  test(
    'New session creates persistent activity record',
    () async {
      await fixture.start();

      final record = await fixture.read();

      expect(record, isNotNull);

      expect(
        record!.lastActivityAt,
        fixture.now,
      );

      expect(
        fixture.coordinator.isStorageReady,
        isTrue,
      );

      expect(
        fixture.coordinator
            .allowsProtectedContent,
        isTrue,
      );
    },
  );

  test(
    'Restored session preserves previous deadline',
    () async {
      final previousActivity =
          fixture.now.subtract(
        const Duration(minutes: 27),
      );

      await SessionActivityStorage.saveActivity(
        sessionId: testSessionId,
        lastActivityAt: previousActivity,
      );

      await fixture.start(
        isNewSession: false,
      );

      expect(
        fixture.inactivityController.isWarning,
        isTrue,
      );

      expect(
        fixture.inactivityController.remaining,
        const Duration(minutes: 3),
      );

      expect(
        fixture.coordinator
            .allowsProtectedContent,
        isFalse,
      );
    },
  );

  test(
    'Missing restored activity blocks access',
    () async {
      await fixture.start(
        isNewSession: false,
      );

      expect(
        fixture.coordinator.isStorageReady,
        isFalse,
      );

      expect(
        fixture.coordinator.errorMessage,
        isNotNull,
      );

      expect(await fixture.read(), isNull);
    },
  );

  test(
    'User activity updates persistent timestamp',
    () async {
      await fixture.start();

      await fixture.advance(
        const Duration(minutes: 10),
      );

      await fixture.coordinator.recordActivity();

      final record = await fixture.read();

      expect(
        record!.lastActivityAt,
        fixture.now,
      );

      expect(
        fixture.inactivityController.remaining,
        const Duration(minutes: 30),
      );
    },
  );

  test(
    'Explicit continuation persists new deadline',
    () async {
      await fixture.start();

      await fixture.advance(
        const Duration(minutes: 25),
      );

      await fixture.coordinator.continueSession();

      final record = await fixture.read();

      expect(
        record!.lastActivityAt,
        fixture.now,
      );

      expect(
        fixture.inactivityController.isActive,
        isTrue,
      );

      expect(
        fixture.coordinator
            .allowsProtectedContent,
        isTrue,
      );
    },
  );

  test(
    'Inactivity expiry automatically ends session',
    () async {
      await fixture.start();

      await fixture.advance(
        const Duration(minutes: 30),
      );

      expect(fixture.logoutCalls, 1);

      expect(
        fixture.coordinator.isEnded,
        isTrue,
      );

      expect(fixture.exists, isFalse);

      expect(await fixture.read(), isNull);

      expect(
        fixture.coordinator
            .allowsProtectedContent,
        isFalse,
      );
    },
  );

  test(
    'Failed logout preserves pending termination',
    () async {
      fixture.failLogout = true;

      await fixture.start();

      await fixture.advance(
        const Duration(minutes: 30),
      );

      final record = await fixture.read();

      expect(
        record!.terminationPending,
        isTrue,
      );

      expect(
        fixture.coordinator
            .isTerminationPending,
        isTrue,
      );

      expect(
        fixture.coordinator.isEnded,
        isFalse,
      );

      expect(
        fixture.coordinator
            .allowsProtectedContent,
        isFalse,
      );
    },
  );

  test(
    'Pending termination can be retried safely',
    () async {
      fixture.failLogout = true;

      await fixture.start();

      await fixture.coordinator.logout();

      expect(
        fixture.coordinator
            .isTerminationPending,
        isTrue,
      );

      fixture.failLogout = false;

      await fixture.coordinator.retryTermination();

      expect(fixture.logoutCalls, 2);

      expect(
        fixture.coordinator.isEnded,
        isTrue,
      );

      expect(await fixture.read(), isNull);
    },
  );

  test(
    'Restored pending termination resumes logout',
    () async {
      await SessionActivityStorage
          .markTerminationPending(
        sessionId: testSessionId,
        lastActivityAt: fixture.now,
      );

      await fixture.start(
        isNewSession: false,
      );

      expect(fixture.logoutCalls, 1);

      expect(
        fixture.coordinator.isEnded,
        isTrue,
      );

      expect(await fixture.read(), isNull);
    },
  );

  test(
    'Changed session identity prevents incorrect logout',
    () async {
      await fixture.start();

      fixture.currentId =
          'different-session-id';

      expect(
        fixture.coordinator
            .allowsProtectedContent,
        isFalse,
      );

      await fixture.coordinator.logout();

      expect(fixture.logoutCalls, 0);

      expect(
        fixture.coordinator.isEnded,
        isFalse,
      );

      expect(
        fixture.coordinator
            .isTerminationPending,
        isTrue,
      );
    },
  );
}
