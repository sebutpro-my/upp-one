import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/supabase_access_profile_runtime.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

const userId = 'runtime-freshness-user';

const sessionId = 'runtime-freshness-session';

Future<void> waitUntil(
  bool Function() condition,
) async {
  final stopwatch = Stopwatch()..start();

  while (!condition()) {
    if (stopwatch.elapsed >=
        const Duration(seconds: 4)) {
      throw TimeoutException(
        'Freshness condition was not reached.',
      );
    }

    await Future<void>.delayed(
      const Duration(milliseconds: 10),
    );
  }
}

void freshnessTest(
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

class RuntimeFreshnessFixture {
  RuntimeFreshnessFixture() {
    runtime =
        SupabaseAccessProfileRuntime
            .withDependencies(
      authEvents: authEvents.stream,
      recoveryChanges: recovery,
      identityProvider: () => identity,
      isRecoveryRestricted: () =>
          recovery.value,
      fetchProfile: fetch,
      maxProfileAge:
          const Duration(seconds: 90),
      clock: () => now,
    );
  }

  DateTime now = DateTime.utc(
    2026, 12, 6, 8,
  );

  final authEvents =
      StreamController<AuthChangeEvent>
          .broadcast(sync: true);

  final recovery =
      ValueNotifier<bool>(false);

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

  void advance(Duration duration) {
    now = now.add(duration);
  }

  Future<void> observeWatchdog() async {
    await Future<void>.delayed(
      const Duration(milliseconds: 1200),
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

  group('Runtime Profile Freshness', () {
    freshnessTest(
      'Watchdog revokes expired profile and notifies',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        try {
          await fixture.runtime.start();

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isTrue,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );

          int notifications = 0;

          fixture.runtime.controller
              .addListener(() {
            notifications++;
          });

          fixture.advance(
            const Duration(seconds: 90),
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await waitUntil(
            () =>
                fixture.runtime.controller
                    .lastVerifiedAt ==
                null,
          );

          expect(
            notifications,
            greaterThanOrEqualTo(1),
          );

          expect(
            fixture.runtime.controller
                .result.error,
            AccessProfileError.timeout,
          );

          expect(
            fixture.runtime.controller
                .profile,
            isNull,
          );

          expect(fixture.fetchCalls, 1);
        } finally {
          await fixture.dispose();
        }
      },
    );

    freshnessTest(
      'Local watchdog does not fetch fresh profile',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        try {
          await fixture.runtime.start();

          fixture.advance(
            const Duration(seconds: 89),
          );

          await fixture.observeWatchdog();

          expect(fixture.fetchCalls, 1);

          expect(
            fixture.runtime.controller
                .isProfileFresh,
            isTrue,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    freshnessTest(
      'Full refresh restores expired runtime profile',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        try {
          await fixture.runtime.start();

          fixture.advance(
            const Duration(seconds: 90),
          );

          await waitUntil(
            () =>
                fixture.runtime.controller
                    .lastVerifiedAt ==
                null,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          await fixture.runtime.refresh();

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime.controller
                .lastVerifiedAt,
            fixture.now,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    freshnessTest(
      'Watchdog expiry rejects pending revalidation',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        final pending =
            Completer<AccessProfileResult>();

        try {
          await fixture.runtime.start();

          fixture.advance(
            const Duration(seconds: 85),
          );

          fixture.customFetch =
              () => pending.future;

          final checking =
              fixture.runtime.controller
                  .revalidate();

          expect(
            fixture.runtime.controller
                .isRevalidating,
            isTrue,
          );

          fixture.advance(
            const Duration(seconds: 5),
          );

          await waitUntil(
            () =>
                fixture.runtime.controller
                    .lastVerifiedAt ==
                null,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(
            fixture.runtime.controller
                .result.error,
            AccessProfileError.timeout,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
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

    freshnessTest(
      'Late response cannot renew expired profile',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        final pending =
            Completer<AccessProfileResult>();

        try {
          await fixture.runtime.start();

          fixture.advance(
            const Duration(seconds: 89),
          );

          fixture.customFetch =
              () => pending.future;

          final checking =
              fixture.runtime.controller
                  .revalidate();

          expect(
            fixture.runtime.controller
                .isRevalidating,
            isTrue,
          );

          fixture.advance(
            const Duration(seconds: 1),
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(
            fixture.runtime.controller
                .result.error,
            AccessProfileError.timeout,
          );

          expect(
            fixture.runtime.controller
                .lastVerifiedAt,
            isNull,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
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

    freshnessTest(
      'Background cancels watchdog and resume verifies',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        try {
          await fixture.runtime.start();

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.paused,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isFalse,
          );

          expect(
            fixture.runtime.controller
                .lastVerifiedAt,
            isNull,
          );

          fixture.advance(
            const Duration(minutes: 5),
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.resumed,
          );

          await waitUntil(
            () =>
                fixture.runtime
                    .allowsProtectedContent,
          );

          expect(fixture.fetchCalls, 2);

          expect(
            fixture.runtime.controller
                .lastVerifiedAt,
            fixture.now,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isTrue,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    freshnessTest(
      'Recovery and sign out cancel watchdog',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        try {
          await fixture.runtime.start();

          fixture.recovery.value = true;

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isFalse,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          fixture.recovery.value = false;

          await waitUntil(
            () =>
                fixture.runtime
                    .allowsProtectedContent,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isTrue,
          );

          fixture.authEvents.add(
            AuthChangeEvent.signedOut,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isFalse,
          );

          expect(
            fixture.runtime.controller
                .lastVerifiedAt,
            isNull,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          final previousCalls =
              fixture.fetchCalls;

          await fixture.observeWatchdog();

          expect(
            fixture.fetchCalls,
            previousCalls,
          );
        } finally {
          await fixture.dispose();
        }
      },
    );

    freshnessTest(
      'Disposal cancels freshness watchdog',
      () async {
        final fixture =
            RuntimeFreshnessFixture();

        try {
          await fixture.runtime.start();

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isTrue,
          );

          await fixture.dispose();

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isFalse,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          expect(
            fixture.runtime.controller
                .lastVerifiedAt,
            isNull,
          );

          fixture.advance(
            const Duration(minutes: 5),
          );

          await fixture.observeWatchdog();

          expect(fixture.fetchCalls, 1);
        } finally {
          await fixture.dispose();
        }
      },
    );
  });
}
