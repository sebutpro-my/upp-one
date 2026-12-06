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

const testInterval =
    Duration(milliseconds: 200);

const observationPeriod =
    Duration(milliseconds: 450);

Future<void> waitUntil(
  bool Function() condition,
) async {
  final stopwatch = Stopwatch()..start();

  while (!condition()) {
    if (stopwatch.elapsed >=
        const Duration(seconds: 3)) {
      throw TimeoutException(
        'Expected runtime condition was not reached.',
      );
    }

    await Future<void>.delayed(
      const Duration(milliseconds: 10),
    );
  }
}

void periodicTest(
  String description,
  Future<void> Function() body,
) {
  test(
    description,
    body,
    timeout: const Timeout(
      Duration(seconds: 10),
    ),
  );
}

class PeriodicRuntimeFixture {
  PeriodicRuntimeFixture({
    Duration? interval = testInterval,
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

  Future<void> observe() async {
    await Future<void>.delayed(
      observationPeriod,
    );
  }

  Future<void> dispose() async {
    if (disposed) {
      return;
    }

    disposed = true;

    await runtime.dispose();

    await authEvents.close();

    recovery.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Periodic Access Profile Runtime', () {
    periodicTest(
      'Default interval is 60 seconds and timer revalidates',
      () async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          expect(
            SupabaseAccessProfileRuntime
                .defaultPeriodicInterval,
            const Duration(seconds: 60),
          );

          await fixture.runtime.start();

          expect(fixture.fetchCalls, 1);

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );

          await waitUntil(
            () =>
                fixture.fetchCalls >= 2 &&
                !fixture.runtime.controller
                    .isRequestInProgress,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );

          await waitUntil(
            () => fixture.fetchCalls >= 3,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Pending revalidation prevents overlapping checks',
      () async {
        final fixture =
            PeriodicRuntimeFixture();

        final pending =
            Completer<AccessProfileResult>();

        try {
          await fixture.runtime.start();

          fixture.customFetch =
              () => pending.future;

          await waitUntil(
            () => fixture.runtime.controller
                .isRevalidating,
          );

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );

          await fixture.observe();

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime.controller
                .isRevalidating,
            isTrue,
          );

          fixture.customFetch = null;

          pending.complete(
            fixture.readyProfile(),
          );

          await waitUntil(
            () =>
                fixture.fetchCalls >= 3 &&
                !fixture.runtime.controller
                    .isRequestInProgress,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              fixture.readyProfile(),
            );
          }

          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Inactive periodic result revokes access',
      () async {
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

          await waitUntil(
            () =>
                fixture.runtime.controller
                    .result.error ==
                AccessProfileError
                    .inactiveAccount,
          );

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await fixture.observe();

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Background pauses timer and resume refreshes',
      () async {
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

          final previousCalls =
              fixture.fetchCalls;

          await fixture.observe();

          expect(
            fixture.fetchCalls,
            previousCalls,
          );

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.resumed,
          );

          await waitUntil(
            () =>
                fixture.fetchCalls >
                    previousCalls &&
                fixture.runtime
                    .allowsProtectedContent,
          );

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );

          await waitUntil(
            () =>
                fixture.fetchCalls >=
                previousCalls + 2,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Background startup does not schedule checks',
      () async {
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

          await fixture.observe();

          expect(fixture.fetchCalls, 0);

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.resumed,
          );

          await waitUntil(
            () =>
                fixture.fetchCalls >= 1 &&
                fixture.runtime
                    .allowsProtectedContent,
          );

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Sign out cancels timer despite stale identity',
      () async {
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

          final previousCalls =
              fixture.fetchCalls;

          await fixture.observe();

          expect(
            fixture.fetchCalls,
            previousCalls,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Password recovery cancels periodic checks',
      () async {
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

          final previousCalls =
              fixture.fetchCalls;

          await fixture.observe();

          expect(
            fixture.fetchCalls,
            previousCalls,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Recovery notifier pauses and restores timer',
      () async {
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

          final previousCalls =
              fixture.fetchCalls;

          await fixture.observe();

          expect(
            fixture.fetchCalls,
            previousCalls,
          );

          fixture.recovery.value = false;

          await waitUntil(
            () =>
                fixture.fetchCalls >
                    previousCalls &&
                fixture.runtime
                    .allowsProtectedContent,
          );

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Authentication stream failure cancels timer',
      () async {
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

          final previousCalls =
              fixture.fetchCalls;

          await fixture.observe();

          expect(
            fixture.fetchCalls,
            previousCalls,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    periodicTest(
      'Runtime disposal cancels scheduled checks',
      () async {
        final fixture =
            PeriodicRuntimeFixture();

        try {
          await fixture.runtime.start();

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isTrue,
          );

          await fixture.dispose();

          expect(
            fixture.runtime
                .isPeriodicCheckScheduled,
            isFalse,
          );

          expect(
            fixture.runtime.isStarted,
            isFalse,
          );

          final previousCalls =
              fixture.fetchCalls;

          await fixture.observe();

          expect(
            fixture.fetchCalls,
            previousCalls,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );
  });
}
