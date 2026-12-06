import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/access_profile_controller.dart';
import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

const userId = 'revalidation-test-user';

const sessionId = 'revalidation-test-session';

class RevalidationFixture {
  AccessSessionIdentity? identity =
      const AccessSessionIdentity(
    userId: userId,
    sessionId: sessionId,
  );

  bool recoveryRestricted = false;

  int fetchCalls = 0;

  bool disposed = false;

  Future<AccessProfileResult> Function()?
      customFetch;

  late final AccessProfileController controller =
      AccessProfileController(
    identityProvider: () => identity,
    isRecoveryRestricted: () =>
        recoveryRestricted,
    fetchProfile: fetch,
  );

  AccessProfileResult readyProfile({
    Set<UserRole> roles = const {
      UserRole.systemAdmin,
      UserRole.technicalOfficer,
    },
    String profileUserId = userId,
  }) {
    return AccessProfileResult.ready(
      UserAccessProfile(
        userId: profileUserId,
        roles: roles,
        status: UserAccessStatus.active,
      ),
    );
  }

  Future<AccessProfileResult> fetch() async {
    fetchCalls++;

    final action = customFetch;

    if (action != null) {
      return await action();
    }

    return readyProfile();
  }

  void dispose() {
    if (disposed) {
      return;
    }

    disposed = true;

    controller.dispose();
  }
}

void main() {
  group('Silent Profile Revalidation', () {
    late RevalidationFixture fixture;

    setUp(() {
      fixture = RevalidationFixture();

      addTearDown(fixture.dispose);
    });

    test(
      'Unchanged profile remains ready during revalidation',
      () async {
        await fixture.controller.load();

        final originalProfile =
            fixture.controller.profile;

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        expect(
          fixture.controller.isRevalidating,
          isTrue,
        );

        expect(
          fixture.controller.isRequestInProgress,
          isTrue,
        );

        expect(
          fixture.controller.isLoading,
          isFalse,
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isTrue,
        );

        expect(
          identical(
            fixture.controller.profile,
            originalProfile,
          ),
          isTrue,
        );

        pending.complete(
          fixture.readyProfile(),
        );

        await checking;

        expect(
          fixture.controller.isRevalidating,
          isFalse,
        );

        expect(
          fixture.controller.isRequestInProgress,
          isFalse,
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isTrue,
        );
      },
    );

    test(
      'Role changes replace previous permissions',
      () async {
        await fixture.controller.load();

        expect(
          fixture.controller.policy.allows(
            module: AccessModule.accounts,
            action: AccessAction.manage,
          ),
          isTrue,
        );

        fixture.customFetch = () async {
          return fixture.readyProfile(
            roles: const {
              UserRole.technicalOfficer,
            },
          );
        };

        await fixture.controller.revalidate();

        expect(
          fixture.controller.isReady,
          isTrue,
        );

        expect(
          fixture.controller.profile!.roles.length,
          1,
        );

        expect(
          fixture.controller.policy.allows(
            module: AccessModule.accounts,
            action: AccessAction.manage,
          ),
          isFalse,
        );

        expect(
          fixture.controller.policy.allows(
            module: AccessModule.projects,
            action: AccessAction.update,
          ),
          isTrue,
        );
      },
    );

    test(
      'Inactive profile revokes eligibility',
      () async {
        await fixture.controller.load();

        fixture.customFetch = () async {
          return const AccessProfileResult.denied(
            error:
                AccessProfileError.inactiveAccount,
          );
        };

        await fixture.controller.revalidate();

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
      },
    );

    test(
      'Failed request revokes verified profile',
      () async {
        await fixture.controller.load();

        fixture.customFetch = () async {
          throw StateError(
            'Simulated network failure',
          );
        };

        await fixture.controller.revalidate();

        expect(
          fixture.controller.result.error,
          AccessProfileError.requestFailed,
        );

        expect(
          fixture.controller.profile,
          isNull,
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Repeated revalidation does not overlap',
      () async {
        await fixture.controller.load();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        await fixture.controller.revalidate();

        await fixture.controller.revalidate();

        expect(
          fixture.fetchCalls,
          2,
        );

        pending.complete(
          fixture.readyProfile(),
        );

        await checking;

        expect(
          fixture.controller.isRevalidating,
          isFalse,
        );
      },
    );

    test(
      'Revalidation does not overlap initial load',
      () async {
        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final loading =
            fixture.controller.load();

        await fixture.controller.revalidate();

        expect(fixture.fetchCalls, 1);

        expect(
          fixture.controller.isLoading,
          isTrue,
        );

        pending.complete(
          fixture.readyProfile(),
        );

        await loading;

        expect(
          fixture.controller.isReady,
          isTrue,
        );
      },
    );

    test(
      'Session change rejects pending response',
      () async {
        await fixture.controller.load();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        fixture.identity =
            const AccessSessionIdentity(
          userId: userId,
          sessionId: 'different-session',
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );

        pending.complete(
          fixture.readyProfile(),
        );

        await checking;

        expect(
          fixture.controller.result.error,
          AccessProfileError.sessionChanged,
        );

        expect(
          fixture.controller.profile,
          isNull,
        );
      },
    );

    test(
      'Recovery restriction rejects pending response',
      () async {
        await fixture.controller.load();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        fixture.recoveryRestricted = true;

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );

        pending.complete(
          fixture.readyProfile(),
        );

        await checking;

        expect(
          fixture.controller.result.error,
          AccessProfileError.recoveryRestricted,
        );

        expect(
          fixture.controller.profile,
          isNull,
        );
      },
    );

    test(
      'Clear rejects late revalidation response',
      () async {
        await fixture.controller.load();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        fixture.controller.clear();

        expect(
          fixture.controller.isRevalidating,
          isFalse,
        );

        pending.complete(
          fixture.readyProfile(),
        );

        await checking;

        expect(
          fixture.controller.result.isIdle,
          isTrue,
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Full refresh supersedes silent revalidation',
      () async {
        await fixture.controller.load();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        fixture.customFetch = () async {
          return const AccessProfileResult.denied(
            error:
                AccessProfileError.inactiveAccount,
          );
        };

        await fixture.controller.refresh();

        pending.complete(
          fixture.readyProfile(),
        );

        await checking;

        expect(
          fixture.controller.result.error,
          AccessProfileError.inactiveAccount,
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Disposed controller rejects late response',
      () async {
        await fixture.controller.load();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        fixture.dispose();

        pending.complete(
          fixture.readyProfile(),
        );

        await checking;

        expect(
          fixture.controller.isRevalidating,
          isFalse,
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );
      },
    );

    testWidgets(
      'Revalidation timeout revokes access',
      (tester) async {
        await fixture.controller.load();

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        try {
          await tester.pump(
            const Duration(seconds: 14),
          );

          expect(
            fixture.controller
                .allowsProtectedContent,
            isTrue,
          );

          await tester.pump(
            const Duration(seconds: 2),
          );

          await checking;

          expect(
            fixture.controller.result.error,
            AccessProfileError.timeout,
          );

          expect(
            fixture.controller
                .allowsProtectedContent,
            isFalse,
          );

          expect(
            fixture.controller.isRevalidating,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await tester.pump();

          expect(
            fixture.controller
                .allowsProtectedContent,
            isFalse,
          );
        } finally {
          if (!pending.isCompleted) {
            pending.complete(
              fixture.readyProfile(),
            );
          }

          await tester.pump();
        }
      },
    );

    test(
      'Profile identity mismatch revokes access',
      () async {
        await fixture.controller.load();

        fixture.customFetch = () async {
          return fixture.readyProfile(
            profileUserId: 'different-user',
          );
        };

        await fixture.controller.revalidate();

        expect(
          fixture.controller.result.error,
          AccessProfileError.identityMismatch,
        );

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Unverified profile cannot use silent revalidation',
      () async {
        await fixture.controller.revalidate();

        expect(fixture.fetchCalls, 0);

        expect(
          fixture.controller.allowsProtectedContent,
          isFalse,
        );

        fixture.customFetch = () async {
          return const AccessProfileResult.denied(
            error:
                AccessProfileError.inactiveAccount,
          );
        };

        await fixture.controller.load();

        await fixture.controller.revalidate();

        expect(fixture.fetchCalls, 1);

        expect(
          fixture.controller.isDenied,
          isTrue,
        );
      },
    );
  });
}
