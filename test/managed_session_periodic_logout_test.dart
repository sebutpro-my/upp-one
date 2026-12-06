import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/services/session_activity_storage.dart';

import 'managed_session_page_test.dart' as base;

base.ManagedSessionFixture createFixture() {
  SharedPreferences.setMockInitialValues(
    <String, Object>{},
  );

  final fixture =
      base.ManagedSessionFixture();

  fixture.profilePeriodicInterval =
      const Duration(seconds: 1);

  fixture.profileMaxAge =
      const Duration(seconds: 90);

  return fixture;
}

Future<void> advanceMinutes(
  base.ManagedSessionFixture fixture,
  WidgetTester tester,
  int minutes,
) async {
  for (int i = 0; i < minutes; i++) {
    await fixture.advance(
      tester,
      const Duration(minutes: 1),
    );
  }
}

void main() {
  group(
    'Managed Session Periodic Auto Logout',
    () {
      testWidgets(
        'Periodic profile checks do not prevent inactivity warning',
        (tester) async {
          final fixture = createFixture();

          try {
            await fixture.open(tester);

            expect(
              find.text('Log Masuk Berjaya'),
              findsOneWidget,
            );

            expect(
              fixture.runtime!
                  .isPeriodicCheckScheduled,
              isTrue,
            );

            expect(
              fixture.runtime!
                  .isFreshnessWatchdogScheduled,
              isTrue,
            );

            await advanceMinutes(
              fixture,
              tester,
              24,
            );

            expect(
              fixture.profileFetchCalls,
              greaterThan(1),
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsOneWidget,
            );

            expect(fixture.logoutCalls, 0);

            await advanceMinutes(
              fixture,
              tester,
              1,
            );

            expect(
              find.text(
                'Sesi Akan Ditamatkan',
              ),
              findsOneWidget,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
            );

            expect(fixture.logoutCalls, 0);
          } finally {
            await fixture.close(tester);
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'Periodic verification cannot extend inactive session',
        (tester) async {
          final fixture = createFixture();

          try {
            await fixture.open(tester);

            final runtime = fixture.runtime!;

            await advanceMinutes(
              fixture,
              tester,
              30,
            );

            expect(
              fixture.profileFetchCalls,
              greaterThan(1),
            );

            expect(fixture.logoutCalls, 1);

            expect(fixture.endedCalls, 1);

            expect(fixture.exists, isFalse);

            expect(
              runtime.allowsProtectedContent,
              isFalse,
            );

            expect(
              runtime.isPeriodicCheckScheduled,
              isFalse,
            );

            expect(
              runtime.isFreshnessWatchdogScheduled,
              isFalse,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
            );

            final previousCalls =
                fixture.profileFetchCalls;

            await advanceMinutes(
              fixture,
              tester,
              3,
            );

            expect(
              fixture.profileFetchCalls,
              previousCalls,
            );

            expect(fixture.logoutCalls, 1);
          } finally {
            await fixture.close(tester);
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'User continuation renews inactivity deadline',
        (tester) async {
          final fixture = createFixture();

          try {
            await fixture.open(tester);

            await advanceMinutes(
              fixture,
              tester,
              25,
            );

            expect(
              find.text(
                'Sesi Akan Ditamatkan',
              ),
              findsOneWidget,
            );

            final button = find.byKey(
              const Key(
                'session_timeout_continue',
              ),
            );

            await tester.ensureVisible(
              button,
            );

            await tester.tap(button);

            await fixture.flush(tester);

            expect(
              find.text('Log Masuk Berjaya'),
              findsOneWidget,
            );

            await advanceMinutes(
              fixture,
              tester,
              6,
            );

            expect(fixture.logoutCalls, 0);

            expect(fixture.exists, isTrue);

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
            await fixture.close(tester);
          }
        },
        timeout: const Timeout(
          Duration(seconds: 30),
        ),
      );

      testWidgets(
        'Auto logout rejects pending periodic verification',
        (tester) async {
          final fixture = createFixture();

          final pending =
              Completer<AccessProfileResult>();

          try {
            await fixture.open(tester);

            final runtime = fixture.runtime!;

            await advanceMinutes(
              fixture,
              tester,
              29,
            );

            expect(fixture.logoutCalls, 0);

            fixture.customProfileFetch =
                () => pending.future;

            await tester.pump(
              const Duration(seconds: 1),
            );

            await fixture.flush(tester);

            expect(
              runtime.controller
                  .isRevalidating,
              isTrue,
            );

            await advanceMinutes(
              fixture,
              tester,
              1,
            );

            expect(fixture.logoutCalls, 1);

            expect(fixture.endedCalls, 1);

            expect(fixture.exists, isFalse);

            pending.complete(
              fixture.readyProfile(),
            );

            await fixture.flush(tester);

            expect(
              runtime.allowsProtectedContent,
              isFalse,
            );

            expect(
              runtime
                  .isPeriodicCheckScheduled,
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
        'Failed auto logout cannot be reversed by periodic response',
        (tester) async {
          final fixture = createFixture();

          final pending =
              Completer<AccessProfileResult>();

          fixture.failLogout = true;

          try {
            await fixture.open(tester);

            final runtime = fixture.runtime!;

            await advanceMinutes(
              fixture,
              tester,
              29,
            );

            fixture.customProfileFetch =
                () => pending.future;

            await tester.pump(
              const Duration(seconds: 1),
            );

            await fixture.flush(tester);

            expect(
              runtime.controller
                  .isRevalidating,
              isTrue,
            );

            await advanceMinutes(
              fixture,
              tester,
              1,
            );

            expect(fixture.logoutCalls, 1);

            expect(fixture.endedCalls, 0);

            expect(fixture.exists, isTrue);

            pending.complete(
              fixture.readyProfile(),
            );

            await fixture.flush(tester);

            expect(
              runtime.allowsProtectedContent,
              isFalse,
            );

            expect(
              runtime
                  .isPeriodicCheckScheduled,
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

            final record =
                await SessionActivityStorage.read(
              sessionId: base.sessionId,
            );

            expect(
              record?.terminationPending,
              isTrue,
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
        'Expired background session cannot regain access on resume',
        (tester) async {
          final fixture = createFixture();

          try {
            await fixture.open(tester);

            final runtime = fixture.runtime!;

            tester.binding
                .handleAppLifecycleStateChanged(
              AppLifecycleState.paused,
            );

            await fixture.flush(tester);

            expect(
              runtime
                  .allowsProtectedContent,
              isFalse,
            );

            expect(
              runtime
                  .isPeriodicCheckScheduled,
              isFalse,
            );

            expect(
              runtime
                  .isFreshnessWatchdogScheduled,
              isFalse,
            );

            fixture.now = fixture.now.add(
              const Duration(minutes: 31),
            );

            tester.binding
                .handleAppLifecycleStateChanged(
              AppLifecycleState.resumed,
            );

            await fixture.flush(tester);

            expect(fixture.logoutCalls, 1);

            expect(fixture.endedCalls, 1);

            expect(fixture.exists, isFalse);

            expect(
              runtime
                  .allowsProtectedContent,
              isFalse,
            );

            expect(
              find.text('Log Masuk Berjaya'),
              findsNothing,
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
