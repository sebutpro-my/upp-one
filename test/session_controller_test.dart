import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/session_controller.dart';
import 'package:upp_one/core/models/app_session_state.dart';
import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/services/supabase_auth_state_service.dart';

class SessionFixture {
  DateTime now = DateTime.utc(
    2026,
    12,
    4,
    8,
  );

  bool? exists = false;

  AuthSessionInfo? session;

  bool throwOnRead = false;

  bool throwOnWatch = false;

  int watchCalls = 0;

  bool disposed = false;

  final events =
      StreamController<SessionAuthSignal>(
    sync: true,
  );

  late final SessionController controller =
      SessionController(
    sessionProvider: () {
      if (throwOnRead) {
        throw StateError(
          'Simulated session read failure',
        );
      }

      return session;
    },
    sessionExists: () => exists,
    authEvents: () {
      watchCalls++;

      if (throwOnWatch) {
        throw StateError(
          'Simulated stream failure',
        );
      }

      return events.stream;
    },
    clock: () => now,
  );

  void establishSession({
    Duration lifetime =
        const Duration(hours: 1),
  }) {
    exists = true;

    session = AuthSessionInfo(
      userId: 'test-user-id',
      email: 'ujian@example.com',
      expiresAt: now.add(lifetime),
    );
  }

  void removeSession() {
    exists = false;
    session = null;
  }

  void emit(SessionAuthSignal signal) {
    events.add(signal);
  }

  void disposeController() {
    if (!disposed) {
      disposed = true;
      controller.dispose();
    }
  }

  Future<void> dispose() async {
    disposeController();

    if (!events.isClosed) {
      await events.close();
    }
  }
}

void main() {
  group('SessionController initial validation', () {
    test(
      'Initial state is checking and blocked',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        expect(
          fixture.controller.isChecking,
          isTrue,
        );

        expect(
          fixture.controller.isStarted,
          isFalse,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Startup without session is unauthenticated',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.controller.start();

        expect(
          fixture.controller.isUnauthenticated,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Startup restores valid local session',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.controller.start();

        expect(
          fixture.controller.isActive,
          isTrue,
        );

        expect(
          fixture.controller.state.session,
          same(fixture.session),
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isTrue,
        );
      },
    );

    test(
      'Unknown session existence blocks access',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.exists = null;

        fixture.controller.start();

        expect(
          fixture.controller.isUnavailable,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Incomplete session information blocks access',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.exists = true;
        fixture.session = null;

        fixture.controller.start();

        expect(
          fixture.controller.state.reason,
          SessionEndReason.invalidSession,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );
  });

  group('SessionController authentication events', () {
    test(
      'Signed in event restores valid session',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.controller.start();

        fixture.establishSession();

        fixture.emit(
          SessionAuthSignal.signedIn,
        );

        expect(
          fixture.controller.isActive,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isTrue,
        );
      },
    );

    test(
      'Signed out event removes active access',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.controller.start();

        fixture.removeSession();

        fixture.emit(
          SessionAuthSignal.signedOut,
        );

        expect(
          fixture.controller.isUnauthenticated,
          isTrue,
        );

        expect(
          fixture.controller.state.reason,
          SessionEndReason.authStateChanged,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Signed out event blocks inconsistent local session',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.controller.start();

        fixture.emit(
          SessionAuthSignal.signedOut,
        );

        expect(
          fixture.controller.isUnavailable,
          isTrue,
        );

        fixture.emit(
          SessionAuthSignal.tokenRefreshed,
        );

        fixture.controller.recheck();

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Password recovery blocks normal application access',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.controller.start();

        fixture.emit(
          SessionAuthSignal.passwordRecovery,
        );

        fixture.emit(
          SessionAuthSignal.tokenRefreshed,
        );

        expect(
          fixture.controller.isUnavailable,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );
  });

  group('SessionController token handling', () {
    test(
      'Expired session is rejected at startup',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession(
          lifetime: Duration.zero,
        );

        fixture.controller.start();

        expect(
          fixture.controller.state.reason,
          SessionEndReason.sessionExpired,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Expiry blocks access before next state update',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.controller.start();

        fixture.now = fixture.now.add(
          const Duration(hours: 1),
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );

        fixture.controller.recheck();

        expect(
          fixture.controller.state.reason,
          SessionEndReason.sessionExpired,
        );
      },
    );

    test(
      'Token refresh updates expiry information',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.controller.start();

        fixture.now = fixture.now.add(
          const Duration(minutes: 50),
        );

        fixture.establishSession();

        fixture.emit(
          SessionAuthSignal.tokenRefreshed,
        );

        expect(
          fixture.controller.state.session
              ?.expiresAt,
          fixture.now.add(
            const Duration(hours: 1),
          ),
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isTrue,
        );
      },
    );
  });

  group('SessionController errors and lifecycle', () {
    test(
      'Session read failure blocks access',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.throwOnRead = true;

        fixture.controller.start();

        expect(
          fixture.controller.isUnavailable,
          isTrue,
        );

        fixture.throwOnRead = false;

        fixture.controller.recheck();

        expect(
          fixture.controller.isActive,
          isTrue,
        );
      },
    );

    test(
      'Stream error blocks access until valid event',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();
        fixture.controller.start();

        fixture.events.addError(
          StateError('Simulated stream error'),
          StackTrace.current,
        );

        fixture.controller.recheck();

        expect(
          fixture.controller.isUnavailable,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );

        fixture.emit(
          SessionAuthSignal.tokenRefreshed,
        );

        expect(
          fixture.controller.isActive,
          isTrue,
        );
      },
    );

    test(
      'Start is idempotent and disposal cancels listener',
      () {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession();

        int notifications = 0;

        fixture.controller.addListener(() {
          notifications++;
        });

        fixture.controller.start();
        fixture.controller.start();

        expect(fixture.watchCalls, 1);

        expect(
          fixture.events.hasListener,
          isTrue,
        );

        final previousCount = notifications;

        fixture.disposeController();

        fixture.controller.start();
        fixture.controller.recheck();

        fixture.emit(
          SessionAuthSignal.signedOut,
        );

        expect(
          fixture.events.hasListener,
          isFalse,
        );

        expect(
          notifications,
          previousCount,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    testWidgets(
      'Expiry timer triggers session validation',
      (tester) async {
        final fixture = SessionFixture();

        addTearDown(fixture.dispose);

        fixture.establishSession(
          lifetime: const Duration(
            seconds: 10,
          ),
        );

        fixture.controller.start();

        expect(
          fixture.controller.isActive,
          isTrue,
        );

        fixture.now = fixture.now.add(
          const Duration(seconds: 10),
        );

        await tester.pump(
          const Duration(seconds: 10),
        );

        expect(
          fixture.controller.isUnavailable,
          isTrue,
        );

        expect(
          fixture.controller.state.reason,
          SessionEndReason.sessionExpired,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );
  });
}
