import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/access_profile_controller.dart';
import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/access_profile_session_binding.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

const userId = 'test-user-a';

const sessionId = 'test-session-a';

AccessProfileResult readyProfile({
  String id = userId,
}) {
  return AccessProfileResult.ready(
    UserAccessProfile(
      userId: id,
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

class BindingFixture {
  final signals =
      StreamController<AccessSessionSignal>
          .broadcast(sync: true);

  AccessSessionIdentity? identity =
      const AccessSessionIdentity(
    userId: userId,
    sessionId: sessionId,
  );

  bool recoveryRestricted = false;

  int fetchCalls = 0;

  Future<AccessProfileResult> Function()?
      customFetch;

  late final AccessProfileController controller;

  late final AccessProfileSessionBinding binding;

  BindingFixture() {
    controller = AccessProfileController(
      identityProvider: () => identity,
      isRecoveryRestricted: () =>
          recoveryRestricted,
      fetchProfile: () async {
        fetchCalls++;

        final action = customFetch;

        if (action != null) {
          return action();
        }

        return readyProfile(
          id: identity?.userId ?? userId,
        );
      },
    );

    binding = AccessProfileSessionBinding(
      controller: controller,
      signals: signals.stream,
    );
  }

  void emit(AccessSessionSignal signal) {
    signals.add(signal);
  }

  Future<void> dispose() async {
    await binding.dispose();

    if (!signals.isClosed) {
      await signals.close();
    }

    controller.dispose();
  }
}

void main() {
  group('Access Profile Session Binding', () {
    late BindingFixture fixture;

    setUp(() {
      fixture = BindingFixture();

      addTearDown(fixture.dispose);
    });

    test('Start loads current session profile',
        () async {
      await fixture.binding.start();

      expect(
        fixture.binding.isStarted,
        isTrue,
      );

      expect(
        fixture.binding.isHealthy,
        isTrue,
      );

      expect(fixture.fetchCalls, 1);

      expect(
        fixture.controller.allowsProtectedContent,
        isTrue,
      );
    });

    test('Repeated start does not duplicate loading',
        () async {
      await fixture.binding.start();

      await fixture.binding.start();

      expect(fixture.fetchCalls, 1);
    });

    test('Signed in event loads new profile',
        () async {
      fixture.identity = null;

      await fixture.binding.start();

      expect(fixture.fetchCalls, 0);

      fixture.identity =
          const AccessSessionIdentity(
        userId: userId,
        sessionId: sessionId,
      );

      fixture.emit(
        AccessSessionSignal.signedIn,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 1);

      expect(
        fixture.controller.isReady,
        isTrue,
      );
    });

    test('Signed out clears current access',
        () async {
      await fixture.binding.start();

      fixture.identity = null;

      fixture.emit(
        AccessSessionSignal.signedOut,
      );

      expect(
        fixture.controller.result.isIdle,
        isTrue,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Token refresh reloads profile',
        () async {
      await fixture.binding.start();

      fixture.emit(
        AccessSessionSignal.tokenRefreshed,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 2);

      expect(
        fixture.controller.isReady,
        isTrue,
      );
    });

    test('Identity change loads matching new profile',
        () async {
      await fixture.binding.start();

      fixture.identity =
          const AccessSessionIdentity(
        userId: 'test-user-b',
        sessionId: 'test-session-b',
      );

      fixture.emit(
        AccessSessionSignal.identityChanged,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 2);

      expect(
        fixture.controller.profile?.userId,
        'test-user-b',
      );
    });

    test('Recovery changes block and revalidate access',
        () async {
      await fixture.binding.start();

      fixture.recoveryRestricted = true;

      fixture.emit(
        AccessSessionSignal.recoveryChanged,
      );

      await settleEvents();

      expect(
        fixture.controller.result.error,
        AccessProfileError.recoveryRestricted,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );

      expect(fixture.fetchCalls, 1);

      fixture.recoveryRestricted = false;

      fixture.emit(
        AccessSessionSignal.recoveryChanged,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 2);

      expect(
        fixture.controller.isReady,
        isTrue,
      );
    });

    test('App resume rechecks profile from service',
        () async {
      await fixture.binding.start();

      fixture.customFetch = () async {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.inactiveAccount,
        );
      };

      await fixture.binding.onAppResumed();

      expect(fixture.fetchCalls, 2);

      expect(
        fixture.controller.result.error,
        AccessProfileError.inactiveAccount,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Stream error invalidates profile',
        () async {
      await fixture.binding.start();

      fixture.signals.addError(
        StateError('Session stream failed.'),
        StackTrace.current,
      );

      await settleEvents();

      expect(
        fixture.binding.isHealthy,
        isFalse,
      );

      expect(
        fixture.controller.result.error,
        AccessProfileError.serviceUnavailable,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );

      await fixture.binding.refresh();

      expect(fixture.fetchCalls, 1);
    });

    test('Closed stream invalidates profile',
        () async {
      await fixture.binding.start();

      await fixture.signals.close();

      expect(
        fixture.binding.isHealthy,
        isFalse,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Stop clears profile and ignores events',
        () async {
      await fixture.binding.start();

      await fixture.binding.stop();

      expect(
        fixture.binding.isStarted,
        isFalse,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );

      fixture.emit(
        AccessSessionSignal.signedIn,
      );

      await settleEvents();

      expect(fixture.fetchCalls, 1);
    });

    test('Disposed binding cannot restart',
        () async {
      await fixture.binding.start();

      await fixture.binding.dispose();

      await fixture.binding.start();

      await fixture.binding.refresh();

      fixture.emit(
        AccessSessionSignal.tokenRefreshed,
      );

      await settleEvents();

      expect(
        fixture.binding.isStarted,
        isFalse,
      );

      expect(
        fixture.binding.isHealthy,
        isFalse,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );

      expect(fixture.fetchCalls, 1);
    });

    test('Logout discards pending profile response',
        () async {
      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      final starting =
          fixture.binding.start();

      expect(
        fixture.controller.isLoading,
        isTrue,
      );

      fixture.identity = null;

      fixture.emit(
        AccessSessionSignal.signedOut,
      );

      pending.complete(readyProfile());

      await starting;

      expect(
        fixture.controller.result.isIdle,
        isTrue,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Stream failure discards pending response',
        () async {
      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      final starting =
          fixture.binding.start();

      fixture.signals.addError(
        StateError('Session stream failed.'),
        StackTrace.current,
      );

      pending.complete(readyProfile());

      await starting;

      expect(
        fixture.binding.isHealthy,
        isFalse,
      );

      expect(
        fixture.controller.result.error,
        AccessProfileError.serviceUnavailable,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });
  });
}
