import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    as supabase;

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/supabase_access_profile_runtime.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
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
  int profileFetchCalls = 0;
Duration? profilePeriodicInterval;

Duration? profileMaxAge;

Stream<supabase.AuthChangeEvent>? profileAuthEvents; 

final recoveryChanges = ChangeNotifier();

SupabaseAccessProfileRuntime? runtime;

Future<AccessProfileResult> Function()?
    customProfileFetch;

AccessProfileResult readyProfile() {
  return AccessProfileResult.ready(
    UserAccessProfile(
      userId: session.userId,
      roles: const {
        UserRole.systemAdmin,
        UserRole.technicalOfficer,
      },
      status: UserAccessStatus.active,
    ),
  );
}

Future<AccessProfileResult> fetchProfile() async {
  profileFetchCalls++;

  final customFetch = customProfileFetch;

  if (customFetch != null) {
    return await customFetch();
  }

  return readyProfile();
}

SupabaseAccessProfileRuntime createRuntime() {
  final created =
      SupabaseAccessProfileRuntime.withDependencies(
    authEvents: profileAuthEvents ??
        events.stream
            .where(
              (event) =>
                  event ==
                  SessionAuthSignal.signedOut,
            )
            .map(
              (_) =>
                  supabase.AuthChangeEvent.signedOut,
            ),
    recoveryChanges: recoveryChanges,
    identityProvider: () {
      if (!exists) {
        return null;
      }

      return AccessSessionIdentity(
        userId: session.userId,
        sessionId: sessionId,
      );
    },
    isRecoveryRestricted: () => false,
    fetchProfile: fetchProfile,
    periodicInterval: profilePeriodicInterval,
    maxProfileAge: profileMaxAge,
    clock: () => now,
  );

  runtime = created;

  return created;
}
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
  bool withRuntime = true,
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
          accessProfileRuntimeFactory:
              withRuntime ? createRuntime : null,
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

    await flush(tester);

    unawaited(events.close());

    await tester.pump();

    recoveryChanges.dispose();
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
          expect(
  fixture.runtime,
  isNotNull,
);

expect(
  fixture.runtime!.allowsProtectedContent,
  isTrue,
);

expect(
  fixture.profileFetchCalls,
  greaterThanOrEqualTo(1),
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
    
testWidgets(
  'Pending access profile hides protected page',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    final pending =
        Completer<AccessProfileResult>();

    fixture.customProfileFetch =
        () => pending.future;

    try {
      await fixture.open(tester);

      expect(
        find.text('Menyemak Akses'),
        findsOneWidget,
      );

      expect(
        find.text('Log Masuk Berjaya'),
        findsNothing,
      );

      expect(
        find.byKey(
          const Key('access_status_logout'),
        ),
        findsOneWidget,
      );

      pending.complete(
        fixture.readyProfile(),
      );

      await fixture.flush(tester);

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

      await fixture.close(tester);
    }
  },
);

testWidgets(
  'Inactive access profile blocks managed session',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    fixture.customProfileFetch = () async {
      return const AccessProfileResult.denied(
        error:
            AccessProfileError.inactiveAccount,
      );
    };

    try {
      await fixture.open(tester);

      expect(
        find.text('Akses Tidak Dibenarkan'),
        findsOneWidget,
      );

      expect(
        find.text('Log Masuk Berjaya'),
        findsNothing,
      );

      expect(
        fixture.runtime!.allowsProtectedContent,
        isFalse,
      );

      expect(
        find.byKey(
          const Key('access_status_retry'),
        ),
        findsOneWidget,
      );

      expect(fixture.logoutCalls, 0);
    } finally {
      await fixture.close(tester);
    }
  },
);

testWidgets(
  'Retry restores verified managed session',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    fixture.customProfileFetch = () async {
      return const AccessProfileResult.failed(
        error:
            AccessProfileError.requestFailed,
      );
    };

    try {
      await fixture.open(tester);

      expect(
        find.text(
          'Akses Tidak Dapat Disahkan',
        ),
        findsOneWidget,
      );

      expect(
        find.text('Log Masuk Berjaya'),
        findsNothing,
      );

      final previousCalls =
          fixture.profileFetchCalls;

      fixture.customProfileFetch = null;

      final retry = find.byKey(
        const Key('access_status_retry'),
      );

      await tester.ensureVisible(retry);

      await tester.tap(retry);

      await fixture.flush(tester);

      expect(
        fixture.profileFetchCalls,
        greaterThan(previousCalls),
      );

      expect(
        fixture.runtime!.allowsProtectedContent,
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
);

testWidgets(
  'Failed retry keeps protected page blocked',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    fixture.customProfileFetch = () async {
      return const AccessProfileResult.failed(
        error:
            AccessProfileError.requestFailed,
      );
    };

    try {
      await fixture.open(tester);

      final previousCalls =
          fixture.profileFetchCalls;

      final retry = find.byKey(
        const Key('access_status_retry'),
      );

      await tester.ensureVisible(retry);

      await tester.tap(retry);

      await fixture.flush(tester);

      expect(
        fixture.profileFetchCalls,
        greaterThan(previousCalls),
      );

      expect(
        fixture.runtime!.allowsProtectedContent,
        isFalse,
      );

      expect(
        find.text(
          'Akses Tidak Dapat Disahkan',
        ),
        findsOneWidget,
      );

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
  'Automatic logout rejects pending access profile',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    final pending =
        Completer<AccessProfileResult>();

    fixture.customProfileFetch =
        () => pending.future;

    try {
      await fixture.open(tester);

      expect(
        find.text('Menyemak Akses'),
        findsOneWidget,
      );

      await fixture.advance(
        tester,
        const Duration(minutes: 30),
      );

      expect(fixture.logoutCalls, 1);
      expect(fixture.endedCalls, 1);
      expect(fixture.exists, isFalse);

      pending.complete(
        fixture.readyProfile(),
      );

      await fixture.flush(tester);

      expect(
        fixture.runtime!.allowsProtectedContent,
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

      await fixture.close(tester);
    }
  },
);
testWidgets(
  'Custom session without runtime cannot bypass access guard',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    try {
      await fixture.open(
        tester,
        withRuntime: false,
      );

      expect(fixture.runtime, isNull);

      expect(
        fixture.profileFetchCalls,
        0,
      );

      expect(
        find.text(
          'Akses Tidak Dapat Disahkan',
        ),
        findsOneWidget,
      );

      expect(
        find.text('Log Masuk Berjaya'),
        findsNothing,
      );

      expect(
        find.byKey(
          const Key('access_status_logout'),
        ),
        findsOneWidget,
      );
    } finally {
      await fixture.close(tester);
    }
  },
);

testWidgets(
  'Retry without runtime remains fail closed',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    try {
      await fixture.open(
        tester,
        withRuntime: false,
      );

      final retry = find.byKey(
        const Key('access_status_retry'),
      );

      await tester.ensureVisible(retry);

      await tester.tap(retry);

      await fixture.flush(tester);

      expect(fixture.runtime, isNull);

      expect(
        fixture.profileFetchCalls,
        0,
      );

      expect(
        find.text('Log Masuk Berjaya'),
        findsNothing,
      );

      expect(
        find.text(
          'Akses Tidak Dapat Disahkan',
        ),
        findsOneWidget,
      );
    } finally {
      await fixture.close(tester);
    }
  },
);

testWidgets(
  'Denied session can cancel logout safely',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    fixture.customProfileFetch = () async {
      return const AccessProfileResult.denied(
        error:
            AccessProfileError.inactiveAccount,
      );
    };

    try {
      await fixture.open(tester);

      final logout = find.byKey(
        const Key('access_status_logout'),
      );

      await tester.ensureVisible(logout);

      await tester.tap(logout);

      await fixture.flush(tester);

      final navigator = Navigator.of(
        tester.element(
          find.byType(ManagedSessionPage),
        ),
        rootNavigator: true,
      );

      expect(navigator.canPop(), isTrue);

      navigator.pop(false);

      await fixture.flush(tester);

      expect(fixture.logoutCalls, 0);
      expect(fixture.endedCalls, 0);
      expect(fixture.exists, isTrue);

      expect(
        find.text('Akses Tidak Dibenarkan'),
        findsOneWidget,
      );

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
  'Manual logout overrides pending profile retry',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    final pending =
        Completer<AccessProfileResult>();

    fixture.customProfileFetch = () async {
      return const AccessProfileResult.denied(
        error:
            AccessProfileError.inactiveAccount,
      );
    };

    try {
      await fixture.open(tester);

      fixture.customProfileFetch =
          () => pending.future;

      final retry = find.byKey(
        const Key('access_status_retry'),
      );

      await tester.ensureVisible(retry);

      await tester.tap(retry);

      await fixture.flush(tester);

      expect(
        find.text('Menyemak Akses'),
        findsOneWidget,
      );

      final logout = find.byKey(
        const Key('access_status_logout'),
      );

      await tester.ensureVisible(logout);

      await tester.tap(logout);

      await fixture.flush(tester);

      final navigator = Navigator.of(
        tester.element(
          find.byType(ManagedSessionPage),
        ),
        rootNavigator: true,
      );

      expect(navigator.canPop(), isTrue);

      navigator.pop(true);

      await fixture.flush(tester);

      expect(fixture.logoutCalls, 1);
      expect(fixture.endedCalls, 1);
      expect(fixture.exists, isFalse);

      pending.complete(
        fixture.readyProfile(),
      );

      await fixture.flush(tester);

      expect(
        fixture.runtime!.allowsProtectedContent,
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

      await fixture.close(tester);
    }
  },
);

testWidgets(
  'Failed manual logout cannot restore access',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    fixture.failLogout = true;

    fixture.customProfileFetch = () async {
      return const AccessProfileResult.denied(
        error:
            AccessProfileError.inactiveAccount,
      );
    };

    try {
      await fixture.open(tester);

      final logout = find.byKey(
        const Key('access_status_logout'),
      );

      await tester.ensureVisible(logout);

      await tester.tap(logout);

      await fixture.flush(tester);

      final navigator = Navigator.of(
        tester.element(
          find.byType(ManagedSessionPage),
        ),
        rootNavigator: true,
      );

      expect(navigator.canPop(), isTrue);

      navigator.pop(true);

      await fixture.flush(tester);

      expect(fixture.logoutCalls, 1);
      expect(fixture.endedCalls, 0);
      expect(fixture.exists, isTrue);

      expect(
        fixture.runtime!.allowsProtectedContent,
        isFalse,
      );

      fixture.customProfileFetch = null;

      await fixture.flush(tester);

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

testWidgets(
  'Disposing managed page revokes runtime access',
  (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    final fixture = ManagedSessionFixture();

    try {
      await fixture.open(tester);

      final runtime = fixture.runtime!;

      expect(
        runtime.allowsProtectedContent,
        isTrue,
      );

      await tester.pumpWidget(
        const SizedBox.shrink(),
      );

      await fixture.flush(tester);

      expect(runtime.isStarted, isFalse);

      expect(
        runtime.allowsProtectedContent,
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
);
}
