import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/core/services/supabase_access_profile_runtime.dart';

const userId = 'runtime-test-user';

const sessionId = 'runtime-test-session';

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

Future<void> settleEvents() async {
  await Future<void>.delayed(
    Duration.zero,
  );
}

class RecoveryFixture extends ChangeNotifier {
  bool restricted = false;

  void setRestricted(bool value) {
    restricted = value;

    notifyListeners();
  }
}

class RuntimeFixture {
  final authEvents =
      StreamController<AuthChangeEvent>
          .broadcast(sync: true);

  final recovery = RecoveryFixture();

  AccessSessionIdentity? identity =
      const AccessSessionIdentity(
    userId: userId,
    sessionId: sessionId,
  );

  int fetchCalls = 0;

  Future<AccessProfileResult> Function()?
      customFetch;

  late final SupabaseAccessProfileRuntime runtime;

  RuntimeFixture({
    bool initiallyForeground = true,
  }) {
    runtime =
        SupabaseAccessProfileRuntime
            .withDependencies(
      authEvents: authEvents.stream,
      recoveryChanges: recovery,
      identityProvider: () => identity,
      isRecoveryRestricted: () =>
          recovery.restricted,
      initiallyForeground:
          initiallyForeground,
      fetchProfile: () async {
        fetchCalls++;

        final action = customFetch;

        if (action != null) {
          return action();
        }

        return readyProfile();
      },
    );
  }

  void emit(AuthChangeEvent event) {
    authEvents.add(event);
  }

  Future<void> dispose() async {
    await runtime.dispose();

    if (!authEvents.isClosed) {
      await authEvents.close();
    }

    recovery.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Supabase Access Profile Runtime', () {
    late RuntimeFixture fixture;

    setUp(() {
      fixture = RuntimeFixture();

      addTearDown(fixture.dispose);
    });

    test('Startup loads current profile',
        () async {
      await fixture.runtime.start();

      expect(
        fixture.runtime.isStarted,
        isTrue,
      );

      expect(
        fixture.runtime.isHealthy,
        isTrue,
      );

      expect(fixture.fetchCalls, 1);

      expect(
        fixture.runtime.allowsProtectedContent,
        isTrue,
      );
    });

    test('Repeated startup does not duplicate fetch',
        () async {
      await fixture.runtime.start();

      await fixture.runtime.start();

      expect(fixture.fetchCalls, 1);
    });

    test('Signed in event loads profile',
        () async {
      fixture.identity = null;

      await fixture.runtime.start();

      expect(fixture.fetchCalls, 0);

      fixture.identity =
          const AccessSessionIdentity(
        userId: userId,
        sessionId: sessionId,
      );

      fixture.emit(
        AuthChangeEvent.signedIn,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 1);

      expect(
        fixture.runtime.allowsProtectedContent,
        isTrue,
      );
    });

    test('Signed out clears previous access',
        () async {
      await fixture.runtime.start();

      fixture.identity = null;

      fixture.emit(
        AuthChangeEvent.signedOut,
      );

      expect(
        fixture.runtime.controller.profile,
        isNull,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });

    test('Token refreshed reloads profile',
        () async {
      await fixture.runtime.start();

      fixture.emit(
        AuthChangeEvent.tokenRefreshed,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 2);

      expect(
        fixture.runtime.allowsProtectedContent,
        isTrue,
      );
    });

    test('Password recovery blocks normal access',
        () async {
      await fixture.runtime.start();

      fixture.emit(
        AuthChangeEvent.passwordRecovery,
      );

      expect(
        fixture.runtime.controller.result.error,
        AccessProfileError.recoveryRestricted,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );

      fixture.emit(
        AuthChangeEvent.tokenRefreshed,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 1);

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });

    test('Recovery notifier revokes active profile',
        () async {
      await fixture.runtime.start();

      fixture.recovery.setRestricted(true);

      expect(
        fixture.runtime.controller.profile,
        isNull,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });

    test('Recovery closure requires profile reload',
        () async {
      await fixture.runtime.start();

      fixture.recovery.setRestricted(true);

      fixture.recovery.setRestricted(false);

      await settleEvents();

      expect(fixture.fetchCalls, 2);

      expect(
        fixture.runtime.allowsProtectedContent,
        isTrue,
      );
    });

    test('Background blocks access and token fetch',
        () async {
      await fixture.runtime.start();

      fixture.runtime.didChangeAppLifecycleState(
        AppLifecycleState.paused,
      );

      expect(
        fixture.runtime.isForeground,
        isFalse,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );

      fixture.emit(
        AuthChangeEvent.tokenRefreshed,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 1);
    });

    test('Resume reloads profile and checks status',
        () async {
      await fixture.runtime.start();

      fixture.runtime.didChangeAppLifecycleState(
        AppLifecycleState.paused,
      );

      fixture.customFetch = () async {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.inactiveAccount,
        );
      };

      fixture.runtime.didChangeAppLifecycleState(
        AppLifecycleState.resumed,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 2);

      expect(
        fixture.runtime.controller.result.error,
        AccessProfileError.inactiveAccount,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });

    test('Auth stream error blocks access',
        () async {
      await fixture.runtime.start();

      fixture.authEvents.addError(
        StateError('Authentication stream failed.'),
        StackTrace.current,
      );

      expect(
        fixture.runtime.isHealthy,
        isFalse,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );

      await fixture.runtime.refresh();

      expect(fixture.fetchCalls, 1);
    });

    test('Background discards pending response',
        () async {
      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      final starting =
          fixture.runtime.start();

      expect(
        fixture.runtime.controller.isLoading,
        isTrue,
      );

      fixture.runtime.didChangeAppLifecycleState(
        AppLifecycleState.paused,
      );

      pending.complete(readyProfile());

      await starting;

      expect(
        fixture.runtime.controller.profile,
        isNull,
      );

      expect(
        fixture.runtime.allowsProtectedContent,
        isFalse,
      );
    });
  });
}
