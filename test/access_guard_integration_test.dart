import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/security/access_policy.dart';
import 'package:upp_one/widgets/access_guard.dart';

import 'supabase_access_profile_runtime_test.dart'
    as base;

const loadingKey = Key(
  'integration_access_loading',
);

const blockedKey = Key(
  'integration_access_blocked',
);

const protectedKey = Key(
  'integration_access_protected',
);

const dashboardPermission = UserPermission(
  module: AccessModule.dashboard,
  action: AccessAction.view,
);

const accountsPermission = UserPermission(
  module: AccessModule.accounts,
  action: AccessAction.manage,
);

AccessProfileResult adminProfile() {
  return AccessProfileResult.ready(
    UserAccessProfile(
      userId: base.userId,
      roles: const {
        UserRole.systemAdmin,
        UserRole.technicalOfficer,
      },
      status: UserAccessStatus.active,
    ),
  );
}

Widget buildIntegration(
  base.RuntimeFixture fixture, {
  UserPermission requiredPermission =
      dashboardPermission,
}) {
  final runtime = fixture.runtime;

  final controller = runtime.controller;

  return Directionality(
    textDirection: TextDirection.ltr,
    child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return AccessGuard(
          result: controller.result,
          policy: controller.policy,
          runtimeAllowsAccess:
              runtime.allowsProtectedContent,
          requiredPermission:
              requiredPermission,
          loadingContent: const SizedBox(
            key: loadingKey,
          ),
          blockedContent: const SizedBox(
            key: blockedKey,
          ),
          child: const SizedBox(
            key: protectedKey,
          ),
        );
      },
    ),
  );
}

void expectLoading() {
  expect(
    find.byKey(loadingKey),
    findsOneWidget,
  );

  expect(
    find.byKey(protectedKey),
    findsNothing,
  );
}

void expectBlocked() {
  expect(
    find.byKey(blockedKey),
    findsOneWidget,
  );

  expect(
    find.byKey(protectedKey),
    findsNothing,
  );

  expect(
    find.byKey(loadingKey),
    findsNothing,
  );
}

void expectAllowed() {
  expect(
    find.byKey(protectedKey),
    findsOneWidget,
  );

  expect(
    find.byKey(blockedKey),
    findsNothing,
  );

  expect(
    find.byKey(loadingKey),
    findsNothing,
  );
}

void main() {
  group('Access Guard Integration', () {
    late base.RuntimeFixture fixture;

    setUp(() {
      fixture = base.RuntimeFixture();

      addTearDown(fixture.dispose);
    });

    testWidgets(
      'Pending verification hides protected content',
      (tester) async {
        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch = () =>
            pending.future;

        final starting =
            fixture.runtime.start();

        await tester.pumpWidget(
          buildIntegration(fixture),
        );

        expectLoading();

        pending.complete(
          base.readyProfile(),
        );

        await starting;

        await tester.pump();

        expectAllowed();
      },
    );

    testWidgets(
      'Verified runtime enables protected content',
      (tester) async {
        await fixture.runtime.start();

        await tester.pumpWidget(
          buildIntegration(fixture),
        );

        expectAllowed();

        expect(
          fixture.runtime
              .allowsProtectedContent,
          isTrue,
        );
      },
    );

    testWidgets(
      'Inactive refresh removes protected content',
      (tester) async {
        await fixture.runtime.start();

        await tester.pumpWidget(
          buildIntegration(fixture),
        );

        expectAllowed();

        fixture.customFetch = () async {
          return const AccessProfileResult.denied(
            error:
                AccessProfileError.inactiveAccount,
          );
        };

        await fixture.runtime.refresh();

        await tester.pump();

        expectBlocked();
      },
    );

    testWidgets(
      'Role revocation removes account permission',
      (tester) async {
        fixture.customFetch = () async {
          return adminProfile();
        };

        await fixture.runtime.start();

        await tester.pumpWidget(
          buildIntegration(
            fixture,
            requiredPermission:
                accountsPermission,
          ),
        );

        expectAllowed();

        fixture.customFetch = () async {
          return base.readyProfile();
        };

        await fixture.runtime.refresh();

        await tester.pump();

        expect(
          fixture.runtime.controller.isReady,
          isTrue,
        );

        expectBlocked();
      },
    );

    testWidgets(
      'Logout rejects pending refresh result',
      (tester) async {
        await fixture.runtime.start();

        await tester.pumpWidget(
          buildIntegration(fixture),
        );

        expectAllowed();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch = () =>
            pending.future;

        final refreshing =
            fixture.runtime.refresh();

        await tester.pump();

        expectLoading();

        fixture.identity = null;

        fixture.emit(
          AuthChangeEvent.signedOut,
        );

        pending.complete(
          base.readyProfile(),
        );

        await refreshing;

        await tester.pump();

        expect(
          find.byKey(protectedKey),
          findsNothing,
        );

        expect(
          fixture.runtime.controller.profile,
          isNull,
        );

        expect(
          fixture.runtime
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    testWidgets(
      'Recovery event removes protected content',
      (tester) async {
        await fixture.runtime.start();

        await tester.pumpWidget(
          buildIntegration(fixture),
        );

        expectAllowed();

        fixture.emit(
          AuthChangeEvent.passwordRecovery,
        );

        await tester.pump();

        expectBlocked();
      },
    );

    testWidgets(
      'Auth stream failure blocks content',
      (tester) async {
        await fixture.runtime.start();

        await tester.pumpWidget(
          buildIntegration(fixture),
        );

        expectAllowed();

        fixture.authEvents.addError(
          StateError(
            'Authentication stream failed.',
          ),
          StackTrace.current,
        );

        await tester.pump();

        expectBlocked();

        expect(
          fixture.runtime.isHealthy,
          isFalse,
        );
      },
    );

    testWidgets(
      'Guard rejects inconsistent profile and policy',
      (tester) async {
        final currentProfile =
            base.readyProfile().profile!;

        final previousProfile =
            adminProfile().profile!;

        final previousPolicy = AccessPolicy(
          currentUserId: base.userId,
          isAuthenticated: true,
          isProfileVerified: true,
          profile: previousProfile,
        );

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: AccessGuard(
              result: AccessProfileResult.ready(
                currentProfile,
              ),
              policy: previousPolicy,
              runtimeAllowsAccess: true,
              requiredPermission:
                  accountsPermission,
              loadingContent: const SizedBox(
                key: loadingKey,
              ),
              blockedContent: const SizedBox(
                key: blockedKey,
              ),
              child: const SizedBox(
                key: protectedKey,
              ),
            ),
          ),
        );

        expectBlocked();
      },
    );
  });
}
