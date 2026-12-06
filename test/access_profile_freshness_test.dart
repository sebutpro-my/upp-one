import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/access_profile_controller.dart';
import 'package:upp_one/core/models/access_profile_result.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';

const userId = 'freshness-test-user';

const sessionId = 'freshness-test-session';

class FreshnessFixture {
  DateTime now = DateTime.utc(
    2026, 12, 6, 8,
  );

  bool recoveryRestricted = false;

  bool disposed = false;

  AccessSessionIdentity? identity =
      const AccessSessionIdentity(
    userId: userId,
    sessionId: sessionId,
  );

  Future<AccessProfileResult> Function()?
      customFetch;

  late final AccessProfileController controller =
      AccessProfileController(
    identityProvider: () => identity,
    isRecoveryRestricted: () =>
        recoveryRestricted,
    fetchProfile: fetch,
    maxProfileAge:
        AccessProfileController
            .defaultMaxProfileAge,
    clock: () => now,
  );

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

  Future<AccessProfileResult> fetch() async {
    final action = customFetch;

    if (action != null) {
      return await action();
    }

    return readyProfile();
  }

  void advance(Duration duration) {
    now = now.add(duration);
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
  group('Access Profile Freshness', () {
    late FreshnessFixture fixture;

    setUp(() {
      fixture = FreshnessFixture();

      addTearDown(fixture.dispose);
    });

    test(
      'Verified profile records verification time',
      () async {
        await fixture.controller.load();

        expect(
          fixture.controller.lastVerifiedAt,
          fixture.now,
        );

        expect(
          fixture.controller.isProfileFresh,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isTrue,
        );
      },
    );

    test(
      'Profile remains fresh before maximum age',
      () async {
        await fixture.controller.load();

        fixture.advance(
          const Duration(seconds: 89),
        );

        expect(
          fixture.controller.isProfileFresh,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isTrue,
        );
      },
    );

    test(
      'Profile expires at exactly 90 seconds',
      () async {
        await fixture.controller.load();

        fixture.advance(
          const Duration(seconds: 90),
        );

        expect(
          fixture.controller.isProfileFresh,
          isFalse,
        );

        expect(
          fixture.controller.result.error,
          AccessProfileError.timeout,
        );

        expect(
          fixture.controller.profile,
          isNull,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Successful revalidation renews freshness',
      () async {
        await fixture.controller.load();

        fixture.advance(
          const Duration(seconds: 60),
        );

        await fixture.controller.revalidate();

        expect(
          fixture.controller.lastVerifiedAt,
          fixture.now,
        );

        fixture.advance(
          const Duration(seconds: 40),
        );

        expect(
          fixture.controller.isProfileFresh,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isTrue,
        );
      },
    );

    test(
      'Failed revalidation clears verification time',
      () async {
        await fixture.controller.load();

        fixture.customFetch = () async {
          return const AccessProfileResult
              .failed(
            error: AccessProfileError
                .requestFailed,
          );
        };

        await fixture.controller.revalidate();

        expect(
          fixture.controller.lastVerifiedAt,
          isNull,
        );

        expect(
          fixture.controller.isProfileFresh,
          isFalse,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Expired profile can recover by full refresh',
      () async {
        await fixture.controller.load();

        fixture.advance(
          const Duration(seconds: 91),
        );

        fixture.controller
            .enforceProfileFreshness();

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );

        await fixture.controller.refresh();

        expect(
          fixture.controller.isProfileFresh,
          isTrue,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isTrue,
        );

        expect(
          fixture.controller.lastVerifiedAt,
          fixture.now,
        );
      },
    );

    test(
      'Clock rollback invalidates profile freshness',
      () async {
        await fixture.controller.load();

        fixture.now = fixture.now.subtract(
          const Duration(minutes: 1),
        );

        expect(
          fixture.controller.isProfileFresh,
          isFalse,
        );

        fixture.controller
            .enforceProfileFreshness();

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );

        expect(
          fixture.controller.lastVerifiedAt,
          isNull,
        );
      },
    );

    test(
      'Expiry enforcement notifies listeners',
      () async {
        await fixture.controller.load();

        int notifications = 0;

        fixture.controller.addListener(() {
          notifications++;
        });

        fixture.advance(
          const Duration(seconds: 90),
        );

        fixture.controller
            .enforceProfileFreshness();

        expect(notifications, 1);

        expect(
          fixture.controller.lastVerifiedAt,
          isNull,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );

    test(
      'Expiry enforcement rejects pending response',
      () async {
        await fixture.controller.load();

        fixture.advance(
          const Duration(seconds: 85),
        );

        final pending =
            Completer<AccessProfileResult>();

        fixture.customFetch =
            () => pending.future;

        final checking =
            fixture.controller.revalidate();

        try {
          expect(
            fixture.controller.isRevalidating,
            isTrue,
          );

          fixture.advance(
            const Duration(seconds: 5),
          );

          fixture.controller
              .enforceProfileFreshness();

          expect(
            fixture.controller
                .allowsProtectedContent,
            isFalse,
          );

          pending.complete(
            fixture.readyProfile(),
          );

          await checking;

          expect(
            fixture.controller.result.error,
            AccessProfileError.timeout,
          );

          expect(
            fixture.controller.lastVerifiedAt,
            isNull,
          );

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

          await checking;
        }
      },
    );

    test(
      'Clear and disposal remove freshness state',
      () async {
        await fixture.controller.load();

        fixture.controller.clear();

        expect(
          fixture.controller.lastVerifiedAt,
          isNull,
        );

        expect(
          fixture.controller.isProfileFresh,
          isFalse,
        );

        await fixture.controller.load();

        expect(
          fixture.controller.isProfileFresh,
          isTrue,
        );

        fixture.dispose();

        expect(
          fixture.controller.lastVerifiedAt,
          isNull,
        );

        expect(
          fixture.controller.isProfileFresh,
          isFalse,
        );

        expect(
          fixture.controller
              .allowsProtectedContent,
          isFalse,
        );
      },
    );
  });
}
