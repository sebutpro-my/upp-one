import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    as supabase;

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/services/session_activity_storage.dart';

import 'managed_session_page_test.dart' as base;

const retryKey = Key(
  'access_status_retry',
);

const logoutKey = Key(
  'access_status_logout',
);

base.ManagedSessionFixture createFixture() {
  SharedPreferences.setMockInitialValues(
    <String, Object>{},
  );

  final fixture =
      base.ManagedSessionFixture();

  fixture.profilePeriodicInterval =
      const Duration(seconds: 60);

  fixture.profileMaxAge =
      const Duration(seconds: 90);

  return fixture;
}

AccessProfileResult failedProfile() {
  return const AccessProfileResult.failed(
    error: AccessProfileError.requestFailed,
  );
}

Future<void> pressRetry(
  WidgetTester tester,
  base.ManagedSessionFixture fixture,
) async {
  final retry = find.byKey(retryKey);

  await tester.ensureVisible(retry);

  await tester.tap(retry);

  await fixture.flush(tester);
}

void main() {
  group(
    'Managed Session Recovery Security',
    () {
      testWidgets(
        'Repeated retry cannot overlap pending request',
        (tester) async {
          final fixture = createFixture();

          final pending =
              Completer<AccessProfileResult>();

          fixture.customProfileFetch =
              () async => failedProfile();

          try {
            await fixture.open(tester);

            expect(
              find.text(
                'Akses Tidak Dapat Disahkan',
              ),
              findsOneWidget,
            );

            final previousCalls =
                fixture.profileFetchCalls;

            fixture.customProfileFetch =
                () => pending.future;

            await pressRetry(tester, fixture);

            expect(
              fixture.runtime!.controller
                  .isRequestInProgress,
              isTrue,
            );

            expect(
              fixture.profileFetchCalls,
              previousCalls + 1,
            );

            final retry =
                find.byKey(retryKey);

            if (retry.evaluate().isNotEmpty) {
              await tester.tap(
                retry,
                warnIfMissed: false,
              );

              await fixture.flush(tester);
            }

            expect(
              fixture.profileFetchCalls,
              previousCalls + 1,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
            );

            pending.complete(
              fixture.readyProfile(),
            );

            await fixture.flush(tester);

            expect(
              fixture.runtime!
                  .allowsProtectedContent,
              isTrue,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsOneWidget,
            );
          } finally {
            if (!pending.isCompleted) {
              pending.complete(
                fixture.readyProfile(),
              );
            }

            await fixture.flush(tester);

            await fixture.close(tester);
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'Unhealthy runtime blocks protected page',
        (tester) async {
          final fixture = createFixture();

          final events =
              StreamController<
                  supabase.AuthChangeEvent>
                  .broadcast(sync: true);

          fixture.profileAuthEvents =
              events.stream;

          try {
            await fixture.open(tester);

            final runtime =
                fixture.runtime!;

            expect(
              runtime.allowsProtectedContent,
              isTrue,
            );

            events.addError(
              StateError(
                'Simulated runtime failure',
              ),
              StackTrace.current,
            );

            await fixture.flush(tester);

            expect(
              runtime.isHealthy,
              isFalse,
            );

            expect(
              runtime.allowsProtectedContent,
              isFalse,
            );

            expect(
              runtime.isPeriodicCheckScheduled,
              isFalse,
            );

            expect(
              runtime
                  .isFreshnessWatchdogScheduled,
              isFalse,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
            );

            expect(
              find.byKey(retryKey),
              findsOneWidget,
            );

            expect(
              find.byKey(logoutKey),
              findsOneWidget,
            );

            expect(fixture.exists, isTrue);

            expect(fixture.logoutCalls, 0);
          } finally {
            await fixture.close(tester);

            unawaited(events.close());

            await tester.pump();
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'Retry replaces unhealthy runtime and verifies profile',
        (tester) async {
          final fixture = createFixture();

          final events =
              StreamController<
                  supabase.AuthChangeEvent>
                  .broadcast(sync: true);

          fixture.profileAuthEvents =
              events.stream;

          final pending =
              Completer<AccessProfileResult>();

          try {
            await fixture.open(tester);

            final previousRuntime =
                fixture.runtime!;

            events.addError(
              StateError(
                'Simulated runtime failure',
              ),
              StackTrace.current,
            );

            await fixture.flush(tester);

            expect(
              previousRuntime.isHealthy,
              isFalse,
            );

            fixture.customProfileFetch =
                () => pending.future;

            await pressRetry(
              tester,
              fixture,
            );

            final replacement =
                fixture.runtime!;

            expect(
              identical(
                previousRuntime,
                replacement,
              ),
              isFalse,
            );

            expect(
              previousRuntime.isStarted,
              isFalse,
            );

            expect(
              replacement.controller
                  .isRequestInProgress,
              isTrue,
            );

            expect(
              replacement
                  .allowsProtectedContent,
              isFalse,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
            );

            pending.complete(
              fixture.readyProfile(),
            );

            await fixture.flush(tester);

            expect(
              replacement.isHealthy,
              isTrue,
            );

            expect(
              replacement
                  .allowsProtectedContent,
              isTrue,
            );

            expect(
              replacement
                  .isPeriodicCheckScheduled,
              isTrue,
            );

            expect(
              replacement
                  .isFreshnessWatchdogScheduled,
              isTrue,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsOneWidget,
            );

            expect(
              previousRuntime
                  .allowsProtectedContent,
              isFalse,
            );
          } finally {
            if (!pending.isCompleted) {
              pending.complete(
                fixture.readyProfile(),
              );
            }

            await fixture.flush(tester);

            await fixture.close(tester);

            unawaited(events.close());

            await tester.pump();
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'Failed replacement verification remains blocked',
        (tester) async {
          final fixture = createFixture();

          final events =
              StreamController<
                  supabase.AuthChangeEvent>
                  .broadcast(sync: true);

          fixture.profileAuthEvents =
              events.stream;

          try {
            await fixture.open(tester);

            final previousRuntime =
                fixture.runtime!;

            events.addError(
              StateError(
                'Simulated runtime failure',
              ),
              StackTrace.current,
            );

            await fixture.flush(tester);

            fixture.customProfileFetch =
                () async => failedProfile();

            await pressRetry(
              tester,
              fixture,
            );

            final replacement =
                fixture.runtime!;

            expect(
              identical(
                replacement,
                previousRuntime,
              ),
              isFalse,
            );

            expect(
              replacement.controller
                  .result.error,
              AccessProfileError.requestFailed,
            );

            expect(
              replacement
                  .allowsProtectedContent,
              isFalse,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
            );

            expect(
              find.byKey(retryKey),
              findsOneWidget,
            );

            fixture.customProfileFetch = null;

            await pressRetry(
              tester,
              fixture,
            );

            expect(
              replacement
                  .allowsProtectedContent,
              isTrue,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsOneWidget,
            );
          } finally {
            await fixture.close(tester);

            unawaited(events.close());

            await tester.pump();
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'Termination pending prevents profile recovery',
        (tester) async {
          final fixture = createFixture();

          fixture.failLogout = true;

          try {
            await fixture.open(tester);

            final runtime =
                fixture.runtime!;

            await fixture.advance(
              tester,
              const Duration(minutes: 30),
            );

            expect(fixture.logoutCalls, 1);

            expect(fixture.endedCalls, 0);

            expect(fixture.exists, isTrue);

            final record =
                await SessionActivityStorage.read(
              sessionId: base.sessionId,
            );

            expect(
              record?.terminationPending,
              isTrue,
            );

            final previousCalls =
                fixture.profileFetchCalls;

            fixture.customProfileFetch = null;

            await runtime.refresh();

            await fixture.flush(tester);

            expect(
              fixture.profileFetchCalls,
              previousCalls,
            );

            expect(
              runtime.allowsProtectedContent,
              isFalse,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
            );

            expect(
              find.byKey(retryKey),
              findsNothing,
            );

            expect(
              runtime.isPeriodicCheckScheduled,
              isFalse,
            );

            expect(
              runtime
                  .isFreshnessWatchdogScheduled,
              isFalse,
            );
          } finally {
            await fixture.close(tester);
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'Managed page disposal cancels both runtime timers',
        (tester) async {
          final fixture = createFixture();

          try {
            await fixture.open(tester);

            final runtime =
                fixture.runtime!;

            expect(
              runtime.isPeriodicCheckScheduled,
              isTrue,
            );

            expect(
              runtime
                  .isFreshnessWatchdogScheduled,
              isTrue,
            );

            final previousCalls =
                fixture.profileFetchCalls;

            await tester.pumpWidget(
              const SizedBox.shrink(),
            );

            await fixture.flush(tester);

            expect(
              runtime.isStarted,
              isFalse,
            );

            expect(
              runtime.isPeriodicCheckScheduled,
              isFalse,
            );

            expect(
              runtime
                  .isFreshnessWatchdogScheduled,
              isFalse,
            );

            expect(
              runtime.allowsProtectedContent,
              isFalse,
            );

            await tester.pump(
              const Duration(minutes: 3),
            );

            expect(
              fixture.profileFetchCalls,
              previousCalls,
            );
          } finally {
            await fixture.close(tester);
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );
    },
  );
}
