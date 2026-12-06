import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/supabase_access_profile_runtime.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

const userId = 'periodic-test-user';

const sessionId = 'periodic-test-session';

class PeriodicRuntimeFixture {
  PeriodicRuntimeFixture({
    Duration? interval =
        const Duration(seconds: 60),
    bool initiallyForeground = true,
  }) {
    runtime =
        SupabaseAccessProfileRuntime
            .withDependencies(
      authEvents: authEvents.stream,
      recoveryChanges: recovery,
      identityProvider: () => identity,
      isRecoveryRestricted: () =>
          recovery.value,
      fetchProfile: fetch,
      initiallyForeground: initiallyForeground,
      periodicInterval: interval,
    );
  }

  final authEvents =
      StreamController<AuthChangeEvent>
          .broadcast(sync: true);

  final recovery = ValueNotifier<bool>(false);

  AccessSessionIdentity? identity =
      const AccessSessionIdentity(
    userId: userId,
    sessionId: sessionId,
  );

  late final SupabaseAccessProfileRuntime
      runtime;

  int fetchCalls = 0;

  bool disposed = false;

  Future<AccessProfileResult> Function()?
      customFetch;

  AccessProfileResult readyProfile() {
    return AccessProfileResult.ready(
      UserAccessProfile(
        userId: userId,
        roles: const {
          UserRole.technicalOfficer,
        },
        status: UserAccessStatus.active,
      ),
    );
  }

  Future<AccessProfileResult> fetch() async {
    fetchCalls++;

    final action = customFetch;

    if (action != null) {
      return await action();
    }

    return readyProfile();
  }

  Future<void> advance(
    WidgetTester tester,
    Duration duration,
  ) async {
    await tester.pump(duration);

    await tester.pump();
  }

  Future<void> dispose(
    WidgetTester tester,
  ) async {
    if (disposed) {
      return;
    }

    disposed = true;

    final closing = runtime.dispose();

    await tester.pump();

    await closing;

    final streamClosing = authEvents.close();

    await tester.pump();

    await streamClosing;

    recovery.dispose();
 }
}

void main() {
  group(
    'Periodic Access Profile Runtime',
    () {
    testWidgets(
      'Periodic timer revalidates after 60 seconds',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          expect(fixture.fetchCalls, 1);

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 59),
          );

          expect(fixture.fetchCalls, 1);

          await fixture.advance(
            tester,
            const Duration(seconds: 1),
          );

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 60),
          );

          expect(fixture.fetchCalls, 3);
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Pending revalidation prevents overlapping checks',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture(
          interval:
              const Duration(seconds: 5),
        );

        final pending =
            Completer<AccessProfileResult>();

        try {
          await fixture.runtime.start();

          fixture.customFetch =
              () => pending.future;

          await fixture.advance(
            tester,
            const Duration(seconds: 5),
          );

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime.controller
                .isRevalidating,
            isTrue,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 5),
          );

          expect(fixture.fetchCalls, 2);

          fixture.customFetch = null;

          pending.complete(
            fixture.readyProfile(),
          );

          await tester.pump();

          await fixture.advance(
            tester,
            const Duration(seconds: 5),
          );

          expect(fixture.fetchCalls, 3);
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              fixture.readyProfile(),
            );
          }

          await fixture.dispose(tester);

          await tester.pump();
        }
      },
    );

    testWidgets(
      'Inactive periodic result revokes access',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          fixture.customFetch = () async {
            return const AccessProfileResult
                .denied(
              error: AccessProfileError
                  .inactiveAccount,
            );
          };

          await fixture.advance(
            tester,
            const Duration(seconds: 60),
          );

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime.controller
                .result.error,
            AccessProfileError.inactiveAccount,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 60),
          );

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Background pauses timer and resume refreshes',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.paused,
          );

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 120),
          );

          expect(fixture.fetchCalls, 1);

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.resumed,
          );

          await tester.pump();

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 60),
          );

          expect(fixture.fetchCalls, 3);
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Background startup does not schedule checks',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture(
          initiallyForeground: false,
        );

        try {
          await fixture.runtime.start();

          expect(fixture.fetchCalls, 0);

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 120),
          );

          expect(fixture.fetchCalls, 0);

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.resumed,
          );

          await tester.pump();

          expect(fixture.fetchCalls, 1);

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Sign out cancels timer despite stale identity',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          fixture.authEvents.add(
            AuthChangeEvent.signedOut,
          );

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 120),
          );

          expect(fixture.fetchCalls, 1);
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Password recovery cancels periodic checks',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          fixture.authEvents.add(
            AuthChangeEvent.passwordRecovery,
          );

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 120),
          );

          expect(fixture.fetchCalls, 1);
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Recovery notifier pauses and restores timer',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          fixture.recovery.value = true;

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 120),
          );

          expect(fixture.fetchCalls, 1);

          fixture.recovery.value = false;

          await tester.pump();

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Authentication stream failure cancels timer',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          fixture.authEvents.addError(
            StateError(
              'Simulated auth stream failure.',
            ),
            StackTrace.current,
          );

          expect(
            fixture.runtime.isHealthy,
            isFalse,
          );

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 120),
          );

          expect(fixture.fetchCalls, 1);

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          await fixture.dispose(tester);
        }
      },
    );

    testWidgets(
      'Runtime disposal cancels scheduled checks',
      (tester) async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );

          await fixture.dispose(tester);

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          expect(
            fixture.runtime.isStarted,
            isFalse,
          );

          await fixture.advance(
            tester,
            const Duration(seconds: 120),
          );

          expect(fixture.fetchCalls, 1);

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          await fixture.dispose(tester);
        }
      }, 
    );
  },
    timeout: const Timeout(
      Duration(seconds: 30),
    ),
  );
}
