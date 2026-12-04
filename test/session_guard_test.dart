import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/session_controller.dart';
import 'package:upp_one/core/controllers/inactivity_controller.dart';
import 'package:upp_one/core/models/auth_session_info.dart';
import 'package:upp_one/core/services/supabase_auth_state_service.dart';
import 'package:upp_one/core/theme/app_theme.dart';
import 'package:upp_one/widgets/session_guard.dart';

const protectedKey = Key(
  'test_protected_content',
);

const blockedKey = Key(
  'test_blocked_content',
);

class GuardFixture {
  DateTime now = DateTime.utc(
    2026, 12, 4, 8,
  );

  bool? exists = true;

  AuthSessionInfo? session;

  int activityCalls = 0;

  int continueCalls = 0;

  int logoutCalls = 0;

  final events =
      StreamController<SessionAuthSignal>
          .broadcast(sync: true);

  late final SessionController sessionController =
      SessionController(
    sessionProvider: () => session,
    sessionExists: () => exists,
    authEvents: () => events.stream,
    clock: () => now,
  );

  late final InactivityController
      inactivityController =
          InactivityController(
    clock: () => now,
  );

  GuardFixture() {
    session = AuthSessionInfo(
      userId: 'test-user-id',
      email: 'ujian@example.com',
      expiresAt: now.add(
        const Duration(hours: 1),
      ),
    );
  }

  void start({
    bool startInactivity = true,
  }) {
    sessionController.start();

    if (startInactivity) {
      inactivityController.start();
    }
  }

  void advance(Duration duration) {
    now = now.add(duration);

    sessionController.recheck();

    inactivityController.recheck();
  }

  Future<void> open(
    WidgetTester tester, {
    bool storageReady = true,
    bool terminationPending = false,
    bool isProcessing = false,
    bool isDark = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: isDark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: SessionGuard(
          sessionController:
              sessionController,
          inactivityController:
              inactivityController,
          isStorageReady: storageReady,
          isTerminationPending:
              terminationPending,
          isProcessing: isProcessing,
          onActivity: () {
            activityCalls++;
            inactivityController
                .recordActivity();
          },
          onContinue: () {
            continueCalls++;

            inactivityController
                .continueSession(
              sessionVerified:
                  sessionController
                      .allowsProtectedContent,
            );
          },
          onLogout: () {
            logoutCalls++;
          },
          blockedContent: const Scaffold(
            body: Center(
              child: Text(
                'Access blocked',
                key: blockedKey,
              ),
            ),
          ),
          child: const Scaffold(
            body: Center(
              child: Text(
                'Protected page',
                key: protectedKey,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
  }

  Future<void> close(
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const SizedBox.shrink(),
    );

    inactivityController.dispose();

    sessionController.dispose();

    unawaited(events.close());
  }
}

void expectBlocked() {
  expect(
    find.byKey(protectedKey),
    findsNothing,
  );

  expect(
    find.byKey(blockedKey),
    findsOneWidget,
  );
}

void main() {
  testWidgets(
    'Valid session and inactivity state allow content',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(tester);

        expect(
          find.byKey(protectedKey),
          findsOneWidget,
        );

        expect(
          find.byKey(blockedKey),
          findsNothing,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Checking session blocks protected content',
    (tester) async {
      final fixture = GuardFixture();

      try {
        await fixture.open(tester);

        expectBlocked();
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Unavailable session blocks content',
    (tester) async {
      final fixture = GuardFixture();

      fixture.exists = null;
      fixture.start();

      try {
        await fixture.open(tester);

        expectBlocked();
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Missing session blocks protected content',
    (tester) async {
      final fixture = GuardFixture();

      fixture.exists = false;
      fixture.session = null;
      fixture.start();

      try {
        await fixture.open(tester);

        expectBlocked();
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Storage not ready blocks content',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(
          tester,
          storageReady: false,
        );

        expectBlocked();
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Stopped inactivity monitor blocks content',
    (tester) async {
      final fixture = GuardFixture();

      fixture.start(
        startInactivity: false,
      );

      try {
        await fixture.open(tester);

        expectBlocked();
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Pending termination blocks valid session',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(
          tester,
          terminationPending: true,
        );

        expectBlocked();
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Processing state blocks interaction',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(
          tester,
          isProcessing: true,
        );

        expectBlocked();

        expect(
          fixture.activityCalls,
          0,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Pointer activity is forwarded while active',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(tester);

        await tester.tap(
          find.byKey(protectedKey),
        );

        await tester.pump();

        expect(
          fixture.activityCalls,
          greaterThan(0),
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Warning hides content and allows explicit continuation',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(tester);

        fixture.advance(
          const Duration(minutes: 25),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(protectedKey),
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

        final button = find.byKey(
          const Key(
            'session_timeout_continue',
          ),
        );

        await tester.ensureVisible(button);

        await tester.tap(button);

        await tester.pumpAndSettle();

        expect(
          fixture.continueCalls,
          1,
        );

        expect(
          fixture.inactivityController
              .isActive,
          isTrue,
        );

        expect(
          find.byKey(protectedKey),
          findsOneWidget,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Expiry removes protected content',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(tester);

        fixture.advance(
          const Duration(minutes: 30),
        );

        await tester.pumpAndSettle();

        expectBlocked();

        expect(
          fixture.inactivityController
              .isExpired,
          isTrue,
        );
      } finally {
        await fixture.close(tester);
      }
    },
  );

  testWidgets(
    'Sign out signal removes protected content',
    (tester) async {
      final fixture = GuardFixture();
      fixture.start();

      try {
        await fixture.open(tester);

        fixture.exists = false;
        fixture.session = null;

        fixture.events.add(
          SessionAuthSignal.signedOut,
        );

        await tester.pumpAndSettle();

        expectBlocked();
      } finally {
        await fixture.close(tester);
      }
    },
  );
}
