import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

import 'supabase_access_profile_freshness_test.dart'
    as base;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Runtime Race Conditions', () {
    late base.RuntimeFreshnessFixture fixture;

    setUp(() {
      fixture = base.RuntimeFreshnessFixture();

      addTearDown(fixture.dispose);
    });

    base.freshnessTest(
      'Watchdog protects pending initial startup',
      () async {
        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final starting =
            fixture.runtime.start();

        try {
          await base.waitUntil(
            () => fixture.runtime.controller
                .isRequestInProgress,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isTrue,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          fixture.identity =
              const AccessSessionIdentity(
            userId: base.userId,
            sessionId: 'startup-new-session',
          );

          await base.waitUntil(
            () =>
                fixture.runtime.controller
                    .result.error ==
                AccessProfileError.sessionChanged,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await starting;

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          expect(
            fixture.runtime.controller.profile,
            isNull,
          );
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              fixture.readyProfile(),
            );
          }

          await starting;
        }
      },
    );

    base.freshnessTest(
      'Token refresh supersedes pending silent check',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            controller.revalidate();

        try {
          expect(
            controller.isRevalidating,
            isTrue,
          );

          fixture.customFetch = () async {
            return const AccessProfileResult
                .denied(
              error: AccessProfileError
                  .inactiveAccount,
            );
          };

          fixture.authEvents.add(
            AuthChangeEvent.tokenRefreshed,
          );

          await base.waitUntil(
            () =>
                controller.result.error ==
                AccessProfileError.inactiveAccount,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(fixture.fetchCalls, 3);

          expect(
            controller.result.error,
            AccessProfileError.inactiveAccount,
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

          await checking;
        }
      },
    );

    base.freshnessTest(
      'Sign out rejects pending silent response',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            controller.revalidate();

        try {
          fixture.authEvents.add(
            AuthChangeEvent.signedOut,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isFalse,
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

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(controller.profile, isNull);

          expect(
            controller.lastVerifiedAt,
            isNull,
          );

          await fixture.runtime.refresh();

          expect(fixture.fetchCalls, 2);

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

          await checking;
        }
      },
    );

    base.freshnessTest(
      'Background and resume reject previous response',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            controller.revalidate();

        try {
          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.paused,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isFalse,
          );

          fixture.customFetch = () async {
            return const AccessProfileResult
                .denied(
              error: AccessProfileError
                  .inactiveAccount,
            );
          };

          fixture.runtime
              .didChangeAppLifecycleState(
            AppLifecycleState.resumed,
          );

          await base.waitUntil(
            () =>
                controller.result.error ==
                AccessProfileError.inactiveAccount,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(fixture.fetchCalls, 3);

          expect(
            controller.result.error,
            AccessProfileError.inactiveAccount,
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

          await checking;
        }
      },
    );

    base.freshnessTest(
      'Password recovery overrides silent verification',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            controller.revalidate();

        try {
          fixture.authEvents.add(
            AuthChangeEvent.passwordRecovery,
          );

          expect(
            fixture.runtime
                .isFreshnessWatchdogScheduled,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(
            controller.result.error,
            AccessProfileError.recoveryRestricted,
          );

          fixture.customFetch = null;

          await fixture.runtime.refresh();

          expect(fixture.fetchCalls, 2);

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

          await checking;
        }
      },
    );

    base.freshnessTest(
      'New session replaces previous pending verification',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            controller.revalidate();

        try {
          fixture.identity =
              const AccessSessionIdentity(
            userId: base.userId,
            sessionId: 'replacement-session',
          );

          fixture.customFetch = null;

          fixture.authEvents.add(
            AuthChangeEvent.signedIn,
          );

          await base.waitUntil(
            () =>
                fixture.fetchCalls >= 3 &&
                fixture.runtime
                    .allowsProtectedContent,
          );

          final verifiedProfile =
              controller.profile;

          pending.complete(
            const AccessProfileResult.denied(
              error: AccessProfileError
                  .inactiveAccount,
            ),
          );

          await checking;

          expect(
            identical(
              controller.profile,
              verifiedProfile,
            ),
            isTrue,
          );

          expect(controller.isReady, isTrue);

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

          await checking;
        }
      },
    );

    base.freshnessTest(
      'Auth stream failure rejects pending response',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            controller.revalidate();

        try {
          fixture.authEvents.addError(
            StateError(
              'Simulated auth stream failure',
            ),
            StackTrace.current,
          );

          expect(
            fixture.runtime.isHealthy,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(
            controller.result.error,
            AccessProfileError.serviceUnavailable,
          );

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

          await fixture.runtime.refresh();

          expect(fixture.fetchCalls, 2);
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              fixture.readyProfile(),
            );
          }

          await checking;
        }
      },
    );

    base.freshnessTest(
      'Replacement runtime requires fresh verification',
      () async {
        await fixture.runtime.start();

        fixture.authEvents.addError(
          StateError(
            'Simulated runtime failure',
          ),
          StackTrace.current,
        );

        expect(
          fixture.runtime.isHealthy,
          isFalse,
        );

        expect(
          fixture.runtime
              .allowsProtectedContent,
          isFalse,
        );

        await fixture.dispose();

        final replacement =
            base.RuntimeFreshnessFixture();

        final pending =
            Completer<AccessProfileResult>();

        replacement.customFetch =
            () => pending.future;

        final starting =
            replacement.runtime.start();

        try {
          await base.waitUntil(
            () => replacement.runtime.controller
                .isRequestInProgress,
          );

          expect(
            replacement.runtime
                .allowsProtectedContent,
            isFalse,
          );

          pending.complete(
            replacement.readyProfile(),
          );

          await starting;

          expect(
            replacement.runtime.isHealthy,
            isTrue,
          );

          expect(
            replacement.runtime
                .allowsProtectedContent,
            isTrue,
          );

          expect(
            replacement.fetchCalls,
            1,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              replacement.readyProfile(),
            );
          }

          await starting;

          await replacement.dispose();
        }
      },
    );
  });
}
