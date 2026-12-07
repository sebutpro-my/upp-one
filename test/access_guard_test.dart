import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/security/access_policy.dart';
import 'package:upp_one/widgets/access_guard.dart';

const userId = 'access-guard-test-user';

const loadingKey = Key(
  'access_guard_loading',
);

const blockedKey = Key(
  'access_guard_blocked',
);

const protectedKey = Key(
  'access_guard_protected',
);

const dashboardPermission = UserPermission(
  module: AccessModule.dashboard,
  action: AccessAction.view,
);

const accountsPermission = UserPermission(
  module: AccessModule.accounts,
  action: AccessAction.manage,
);

const financePermission = UserPermission(
  module: AccessModule.finance,
  action: AccessAction.update,
);

UserAccessProfile createProfile({
  Set<UserRole> roles = const {
    UserRole.systemAdmin,
    UserRole.technicalOfficer,
  },
}) {
  return UserAccessProfile(
    userId: userId,
    roles: roles,
    status: UserAccessStatus.active,
  );
}

AccessPolicy createPolicy({
  UserAccessProfile? profile,
  String? currentUserId = userId,
  bool isAuthenticated = true,
  bool isProfileVerified = true,
}) {
  return AccessPolicy(
    currentUserId: currentUserId,
    isAuthenticated: isAuthenticated,
    isProfileVerified: isProfileVerified,
    profile: profile,
  );
}

Widget buildGuard({
  required AccessProfileResult result,
  required AccessPolicy policy,
  bool runtimeAllowsAccess = true,
  UserPermission requiredPermission =
      dashboardPermission,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: AccessGuard(
      result: result,
      policy: policy,
      runtimeAllowsAccess:
          runtimeAllowsAccess,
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
    ),
  );
}

void expectLoading() {
  expect(
    find.byKey(loadingKey),
    findsOneWidget,
  );

  expect(
    find.byKey(blockedKey),
    findsNothing,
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
    find.byKey(loadingKey),
    findsNothing,
  );

  expect(
    find.byKey(protectedKey),
    findsNothing,
  );
}

void expectAllowed() {
  expect(
    find.byKey(protectedKey),
    findsOneWidget,
  );

  expect(
    find.byKey(loadingKey),
    findsNothing,
  );

  expect(
    find.byKey(blockedKey),
    findsNothing,
  );
}

void main() {
  group('Access Guard', () {
    testWidgets(
      'Idle profile never builds protected content',
      (tester) async {
        await tester.pumpWidget(
          buildGuard(
            result:
                const AccessProfileResult.idle(),
            policy: createPolicy(),
            runtimeAllowsAccess: false,
          ),
        );

        expectLoading();
      },
    );

    testWidgets(
      'Loading profile hides protected content',
      (tester) async {
        final profile = createProfile();

        await tester.pumpWidget(
          buildGuard(
            result:
                const AccessProfileResult.loading(),
            policy: createPolicy(
              profile: profile,
            ),
          ),
        );

        expectLoading();
      },
    );

    testWidgets(
      'Denied profile blocks protected content',
      (tester) async {
        await tester.pumpWidget(
          buildGuard(
            result:
                const AccessProfileResult.denied(
              error:
                  AccessProfileError.inactiveAccount,
            ),
            policy: createPolicy(),
          ),
        );

        expectBlocked();
      },
    );

    testWidgets(
      'Failed profile blocks protected content',
      (tester) async {
        await tester.pumpWidget(
          buildGuard(
            result:
                const AccessProfileResult.failed(
              error:
                  AccessProfileError.requestFailed,
            ),
            policy: createPolicy(),
          ),
        );

        expectBlocked();
      },
    );

    testWidgets(
      'Verified profile allows dashboard view',
      (tester) async {
        final profile = createProfile();

        await tester.pumpWidget(
          buildGuard(
            result:
                AccessProfileResult.ready(profile),
            policy: createPolicy(
              profile: profile,
            ),
          ),
        );

        expectAllowed();
      },
    );

    testWidgets(
      'Valid profile without permission is blocked',
      (tester) async {
        final profile = createProfile();

        await tester.pumpWidget(
          buildGuard(
            result:
                AccessProfileResult.ready(profile),
            policy: createPolicy(
              profile: profile,
            ),
            requiredPermission:
                const UserPermission(
              module: AccessModule.finance,
              action: AccessAction.approve,
            ),
          ),
        );

        expectBlocked();
      },
    );

    testWidgets(
      'Runtime restriction overrides valid profile',
      (tester) async {
        final profile = createProfile();

        await tester.pumpWidget(
          buildGuard(
            result:
                AccessProfileResult.ready(profile),
            policy: createPolicy(
              profile: profile,
            ),
            runtimeAllowsAccess: false,
          ),
        );

        expectBlocked();
      },
    );

    testWidgets(
      'Unverified policy blocks ready profile',
      (tester) async {
        final profile = createProfile();

        await tester.pumpWidget(
          buildGuard(
            result:
                AccessProfileResult.ready(profile),
            policy: createPolicy(
              profile: profile,
              isProfileVerified: false,
            ),
          ),
        );

        expectBlocked();
      },
    );

    testWidgets(
      'Identity mismatch blocks protected content',
      (tester) async {
        final profile = createProfile();

        await tester.pumpWidget(
          buildGuard(
            result:
                AccessProfileResult.ready(profile),
            policy: createPolicy(
              profile: profile,
              currentUserId: 'another-user',
            ),
          ),
        );

        expectBlocked();
      },
    );

    testWidgets(
      'Role revocation removes protected content',
      (tester) async {
        final originalProfile =
            createProfile();

        await tester.pumpWidget(
          buildGuard(
            result: AccessProfileResult.ready(
              originalProfile,
            ),
            policy: createPolicy(
              profile: originalProfile,
            ),
            requiredPermission:
                accountsPermission,
          ),
        );

        expectAllowed();

        final restrictedProfile =
            createProfile(
          roles: const {
            UserRole.technicalOfficer,
          },
        );

        await tester.pumpWidget(
          buildGuard(
            result: AccessProfileResult.ready(
              restrictedProfile,
            ),
            policy: createPolicy(
              profile: restrictedProfile,
            ),
            requiredPermission:
                accountsPermission,
          ),
        );

        expectBlocked();
      },
    );
  });
}
