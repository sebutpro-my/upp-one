import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/models/sign_out_result.dart';
import 'package:upp_one/core/services/session_activity_storage.dart';
import 'package:upp_one/core/services/supabase_auth_state_service.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/pages/managed_session_page.dart';

const sessionId =
    '11111111-2222-4333-8444-555555555555';

class ManagedSessionFixture {
  DateTime now = DateTime.utc(
    2026, 12, 4, 8,
  );

  bool exists = true;

  bool failLogout = false;

  int logoutCalls = 0;

  int endedCalls = 0;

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

  Future<void> flush(
    WidgetTester tester,
  ) async {
    for (int i = 0; i < 20; i++) {
      await tester.pump();
    }

    await tester.pump(
      const Duration(milliseconds: 300),
    );
  }

  Future<void> open(
    WidgetTester tester, {
    bool isNewSession = true,
  }) async {
    tester.binding
        .handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ManagedSessionPage(
          isNewSession: isNewSession,
          sessionProvider: () =>
              exists ? session : null,
          sessionExists: () => exists,
          currentSessionId: () =>
              exists ? sessionId : null,
          authEvents: () => events.stream,
          clock: () => now,
          onSessionEnded: () {
            endedCalls++;
          },
          signOutAction: () async {
            logoutCalls++;

            if (failLogout) {
              return const SignOutResult.failed(
                error: SignOutError.networkError,
              );
            }

            exists = false;

            events.add(
              SessionAuthSignal.signedOut,
            );

            return const SignOutResult.signedOut();
          },
        ),
      ),
    );

    await flush(tester);
  }

  Future<void> advance(
    WidgetTester tester,
    Duration duration,
  ) async {
    now = now.add(duration);

    await tester.pump(
      const Duration(seconds: 1),
    );

    await flush(tester);
  }

  Future<void> close(
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const SizedBox.shrink(),
    );

    unawaited(events.close());

    await tester.pump();
  }
}

void main() {
  testWidgets(
    'New login opens managed session',
    (tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{},
      );

      final fixture =
          ManagedSessionFixture();

      try {
        await fixture.open(tester);

        expect(
          find.text('Log Masuk Berjaya'),
          findsOneWidget,
        );

        expect(
          find.text('ujian@example.com'),
          findsOneWidget,
        );

        expect(
          fixture.endedCalls,
          0,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Restored session without activity record is blocked',
    (tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{},
      );

      final fixture =
          ManagedSessionFixture();

      try {
        await fixture.open(
          tester,
          isNewSession: false,
        );

        expect(
          find.text('Log Masuk Berjaya'),
          findsNothing,
        );

        expect(
          find.byKey(
            const Key(
              'managed_session_blocked',
            ),
          ),
          findsOneWidget,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Inactivity warning hides protected page',
    (tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{},
      );

      final fixture =
          ManagedSessionFixture();

      try {
        await fixture.open(tester);

        await fixture.advance(
          tester,
          const Duration(minutes: 25),
        );

        expect(
          find.text('Log Masuk Berjaya'),
          findsNothing,
        );

        expect(
          find.text('Sesi Akan Ditamatkan'),
          findsOneWidget,
        );

        expect(
          find.text('05:00'),
          findsOneWidget,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Verified continuation restores protected page',
    (tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{},
      );

      final fixture =
          ManagedSessionFixture();

      try {
        await fixture.open(tester);

        await fixture.advance(
          tester,
          const Duration(minutes: 25),
        );

        final button = find.byKey(
          const Key(
            'session_timeout_continue',
          ),
        );

        await tester.ensureVisible(button);

        await tester.tap(button);

        await fixture.flush(tester);

        expect(
          find.text('Log Masuk Berjaya'),
          findsOneWidget,
        );

        expect(
          fixture.logoutCalls,
          0,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Automatic logout ends inactive session',
    (tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{},
      );

      final fixture =
          ManagedSessionFixture();

      try {
        await fixture.open(tester);

        await fixture.advance(
          tester,
          const Duration(minutes: 30),
        );

        expect(fixture.logoutCalls, 1);
        expect(fixture.endedCalls, 1);
        expect(fixture.exists, isFalse);

        expect(
          find.text('Log Masuk Berjaya'),
          findsNothing,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Failed automatic logout remains blocked',
    (tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{},
      );

      final fixture =
          ManagedSessionFixture();

      fixture.failLogout = true;

      try {
        await fixture.open(tester);

        await fixture.advance(
          tester,
          const Duration(minutes: 30),
        );

        expect(fixture.logoutCalls, 1);
        expect(fixture.endedCalls, 0);

        expect(
          find.text('Log Masuk Berjaya'),
          findsNothing,
        );

        final record =
            await SessionActivityStorage.read(
          sessionId: sessionId,
        );

        expect(
          record?.terminationPending,
          isTrue,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );
}
