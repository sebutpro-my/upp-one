import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/access_profile_controller.dart';
import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

const userId = 'test-user-a';

const sessionId = 'test-session-a';

AccessProfileResult readyProfile({
  String id = userId,
  Set<UserRole> roles = const {
    UserRole.systemAdmin,
    UserRole.technicalOfficer,
  },
}) {
  return AccessProfileResult.ready(
    UserAccessProfile(
      userId: id,
      roles: roles,
      status: UserAccessStatus.active,
    ),
  );
}

class ControllerFixture {
  AccessSessionIdentity? identity =
      const AccessSessionIdentity(
    userId: userId,
    sessionId: sessionId,
  );

  bool recoveryRestricted = false;

  int fetchCalls = 0;

  AccessProfileResult response =
      readyProfile();

  Future<AccessProfileResult> Function()?
      customFetch;

  late final AccessProfileController controller;

  ControllerFixture() {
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

        return response;
      },
    );
  }

  void dispose() {
    controller.dispose();
  }
}

void main() {
  group('Access Profile Controller', () {
    late ControllerFixture fixture;

    setUp(() {
      fixture = ControllerFixture();
    });

    test('Initial state provides no access', () {
      addTearDown(fixture.dispose);

      final controller = fixture.controller;

      expect(controller.result.isIdle, isTrue);
      expect(controller.profile, isNull);
      expect(
        controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Loading blocks protected content',
        () async {
      addTearDown(fixture.dispose);

      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      final loading =
          fixture.controller.load();

      expect(
        fixture.controller.isLoading,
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

      pending.complete(readyProfile());

      await loading;

      expect(
        fixture.controller.isReady,
        isTrue,
      );
    });

    test('Valid profile enables policy',
        () async {
      addTearDown(fixture.dispose);

      await fixture.controller.load();

      expect(
        fixture.controller.isReady,
        isTrue,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isTrue,
      );

      expect(
        fixture.controller.policy.allows(
          module: AccessModule.accounts,
          action: AccessAction.manage,
        ),
        isTrue,
      );

      expect(
        fixture.controller.policy.allows(
          module: AccessModule.finance,
          action: AccessAction.update,
        ),
        isTrue,
      );

      expect(
        fixture.controller.policy.allows(
          module: AccessModule.finance,
          action: AccessAction.approve,
        ),
        isFalse,
      );
    });

    test('Missing session prevents profile fetch',
        () async {
      addTearDown(fixture.dispose);

      fixture.identity = null;

      await fixture.controller.load();

      expect(fixture.fetchCalls, 0);

      expect(
        fixture.controller.result.error,
        AccessProfileError.unauthenticated,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Recovery restriction prevents fetch',
        () async {
      addTearDown(fixture.dispose);

      fixture.recoveryRestricted = true;

      await fixture.controller.load();

      expect(fixture.fetchCalls, 0);

      expect(
        fixture.controller.result.error,
        AccessProfileError.recoveryRestricted,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Denied profile provides no access',
        () async {
      addTearDown(fixture.dispose);

      fixture.response =
          const AccessProfileResult.denied(
        error:
            AccessProfileError.inactiveAccount,
      );

      await fixture.controller.load();

      expect(
        fixture.controller.isDenied,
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

    test('Fetch exception fails safely',
        () async {
      addTearDown(fixture.dispose);

      fixture.customFetch = () async {
        throw StateError('Request failed.');
      };

      await fixture.controller.load();

      expect(
        fixture.controller.result.error,
        AccessProfileError.requestFailed,
      );

      expect(
        fixture.controller.hasError,
        isTrue,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Refresh removes previous access on failure',
        () async {
      addTearDown(fixture.dispose);

      await fixture.controller.load();

      expect(
        fixture.controller.allowsProtectedContent,
        isTrue,
      );

      fixture.response =
          const AccessProfileResult.failed(
        error:
            AccessProfileError.requestFailed,
      );

      await fixture.controller.refresh();

      expect(
        fixture.controller.profile,
        isNull,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Changed session invalidates ready profile',
        () async {
      addTearDown(fixture.dispose);

      await fixture.controller.load();

      fixture.identity =
          const AccessSessionIdentity(
        userId: userId,
        sessionId: 'new-session',
      );

      expect(
        fixture.controller.isReady,
        isFalse,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );

      fixture.controller.recheckIdentity();

      expect(
        fixture.controller.result.error,
        AccessProfileError.sessionChanged,
      );
    });

    test('Changed user rejects pending response',
        () async {
      addTearDown(fixture.dispose);

      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      final loading =
          fixture.controller.load();

      fixture.identity =
          const AccessSessionIdentity(
        userId: 'other-user',
        sessionId: 'other-session',
      );

      pending.complete(readyProfile());

      await loading;

      expect(
        fixture.controller.result.error,
        AccessProfileError.sessionChanged,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Logout clear discards pending result',
        () async {
      addTearDown(fixture.dispose);

      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      final loading =
          fixture.controller.load();

      fixture.identity = null;

      fixture.controller.clear();

      pending.complete(readyProfile());

      await loading;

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

    test('New request supersedes older request',
        () async {
      addTearDown(fixture.dispose);

      final first =
          Completer<AccessProfileResult>();

      final second =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          first.future;

      final firstLoad =
          fixture.controller.load();

      fixture.customFetch = () =>
          second.future;

      final secondLoad =
          fixture.controller.refresh();

      second.complete(
        readyProfile(
          roles: {UserRole.viewer},
        ),
      );

      await secondLoad;

      first.complete(readyProfile());

      await firstLoad;

      expect(
        fixture.controller.profile!.roles,
        {UserRole.viewer},
      );

      expect(
        fixture.controller.policy.allows(
          module: AccessModule.accounts,
          action: AccessAction.manage,
        ),
        isFalse,
      );
    });

    test('Recovery starting invalidates access',
        () async {
      addTearDown(fixture.dispose);

      await fixture.controller.load();

      fixture.recoveryRestricted = true;

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );

      fixture.controller.recheckIdentity();

      fixture.recoveryRestricted = false;

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );
    });

    test('Mismatched profile identity is denied',
        () async {
      addTearDown(fixture.dispose);

      fixture.response = readyProfile(
        id: 'other-user',
      );

      await fixture.controller.load();

      expect(
        fixture.controller.result.error,
        AccessProfileError.identityMismatch,
      );

      expect(
        fixture.controller.profile,
        isNull,
      );
    });

    test('Invalid intermediate response is rejected',
        () async {
      addTearDown(fixture.dispose);

      fixture.response =
          const AccessProfileResult.loading();

      await fixture.controller.load();

      expect(
        fixture.controller.result.error,
        AccessProfileError.invalidData,
      );

      expect(
        fixture.controller.allowsProtectedContent,
        isFalse,
      );
    });

    test('Disposed controller ignores pending response',
        () async {
      final pending =
          Completer<AccessProfileResult>();

      fixture.customFetch = () =>
          pending.future;

      int notifications = 0;

      fixture.controller.addListener(() {
        notifications++;
      });

      final loading =
          fixture.controller.load();

      expect(notifications, 1);

      fixture.dispose();

      pending.complete(readyProfile());

      await loading;

      expect(notifications, 1);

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
