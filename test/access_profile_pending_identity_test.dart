import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

import 'supabase_access_profile_freshness_test.dart'
    as base;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Pending Profile Request Identity', () {
    late base.RuntimeFreshnessFixture fixture;

    setUp(() {
      fixture = base.RuntimeFreshnessFixture();

      addTearDown(fixture.dispose);
    });

    base.freshnessTest(
      'Identity change invalidates pending initial load',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        controller.clear();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final loading = controller.load();

        try {
          expect(controller.isLoading, isTrue);

          expect(
            controller.isRequestInProgress,
            isTrue,
          );

          fixture.identity =
              const AccessSessionIdentity(
            userId: 'different-user',
            sessionId: 'different-session',
          );

          controller.recheckIdentity();

          expect(
            controller.result.error,
            AccessProfileError.sessionChanged,
          );

          expect(
            controller.isRequestInProgress,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await loading;

          expect(
            controller.profile,
            isNull,
          );

          expect(
            controller.allowsProtectedContent,
            isFalse,
          );
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              fixture.readyProfile(),
            );
          }

          await loading;
        }
      },
    );

    base.freshnessTest(
      'Same user with new session invalidates pending refresh',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final refreshing = controller.refresh();

        try {
          fixture.identity =
              const AccessSessionIdentity(
            userId: base.userId,
            sessionId: 'new-session-id',
          );

          controller.recheckIdentity();

          expect(
            controller.result.error,
            AccessProfileError.sessionChanged,
          );

          expect(
            controller.isRequestInProgress,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await refreshing;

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

          await refreshing;
        }
      },
    );

    base.freshnessTest(
      'Returning to original identity cannot revive invalidated request',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final originalIdentity =
            fixture.identity;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final refreshing = controller.refresh();

        try {
          fixture.identity =
              const AccessSessionIdentity(
            userId: base.userId,
            sessionId: 'temporary-session',
          );

          controller.recheckIdentity();

          fixture.identity = originalIdentity;

          pending.complete(
            fixture.readyProfile(),
          );

          await refreshing;

          expect(
            controller.result.error,
            AccessProfileError.sessionChanged,
          );

          expect(
            controller.profile,
            isNull,
          );

          expect(
            controller.allowsProtectedContent,
            isFalse,
          );
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              fixture.readyProfile(),
            );
          }

          await refreshing;
        }
      },
    );

    base.freshnessTest(
      'Watchdog invalidates pending request after session change',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final refreshing = controller.refresh();

        try {
          expect(
            controller.lastVerifiedAt,
            isNull,
          );

          expect(
            controller.isRequestInProgress,
            isTrue,
          );

          fixture.identity =
              const AccessSessionIdentity(
            userId: base.userId,
            sessionId: 'watchdog-new-session',
          );

          await base.waitUntil(
            () =>
                controller.result.error ==
                AccessProfileError.sessionChanged,
          );

          expect(
            controller.isRequestInProgress,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await refreshing;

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

          await refreshing;
        }
      },
    );

    base.freshnessTest(
      'Old response cannot interrupt newer pending request',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final first =
            Completer<AccessProfileResult>();

        final second =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => first.future;

        final firstRequest =
            controller.refresh();

        fixture.identity =
            const AccessSessionIdentity(
          userId: base.userId,
          sessionId: 'replacement-session',
        );

        controller.recheckIdentity();

        fixture.customFetch =
            () => second.future;

        final secondRequest =
            controller.refresh();

        try {
          first.complete(
            fixture.readyProfile(),
          );

          await firstRequest;

          expect(
            controller.isRequestInProgress,
            isTrue,
          );

          expect(controller.isLoading, isTrue);

          expect(
            controller.allowsProtectedContent,
            isFalse,
          );

          second.complete(
            fixture.readyProfile(),
          );

          await secondRequest;

          expect(controller.isReady, isTrue);

          expect(
            controller.isRequestInProgress,
            isFalse,
          );

          expect(
            fixture.runtime
                .allowsProtectedContent,
            isTrue,
          );
        } finally {
          if (!first.isCompleted) {
            first.complete(
              fixture.readyProfile(),
            );
          }

          if (!second.isCompleted) {
            second.complete(
              fixture.readyProfile(),
            );
          }

          await firstRequest;

          await secondRequest;
        }
      },
    );

    base.freshnessTest(
      'Missing identity cancels pending verification',
      () async {
        await fixture.runtime.start();

        final controller =
            fixture.runtime.controller;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final refreshing = controller.refresh();

        try {
          fixture.identity = null;

          controller.recheckIdentity();

          expect(
            controller.result.error,
            AccessProfileError.unauthenticated,
          );

          expect(
            controller.isRequestInProgress,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await refreshing;

          expect(
            controller.lastVerifiedAt,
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

          await refreshing;
        }
      },
    );
  });
}
