import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/controllers/password_reset_controller.dart';
import 'package:upp_one/core/services/recovery_link_parser.dart';
import 'package:upp_one/core/services/recovery_session_guard.dart';
import 'package:upp_one/core/services/recovery_restriction_storage.dart';
import 'package:upp_one/core/services/recovery_url_cleanup.dart';

const baseUrl =
    'https://sebutpro-my.github.io/upp-one/';

const recoveryId = 'recovery-session-a';

const validPassword = 'UjianUPP123!';

const testToken =
    'test_recovery_token_1234567890';

class SecurityFixture {
  final guard = RecoverySessionGuard();

  String? currentId = recoveryId;

  bool? exists = true;

  bool expired = false;

  bool failLogout = false;

  int updateCalls = 0;

  int logoutCalls = 0;

  late final PasswordResetController controller =
      PasswordResetController(
    recoverySessionId: recoveryId,
    isRecoveryVerified: () =>
        guard.allowsPasswordUpdate(
      currentSessionId: currentId,
      sessionIsValid:
          exists == true && !expired,
    ),
    currentSessionId: () => currentId,
    sessionExists: () => exists,
    isSessionExpired: () => expired,
    updateAction: ({
      required String password,
    }) async {
      updateCalls++;

      return true;
    },
    signOutAction: () async {
      logoutCalls++;

      if (!failLogout) {
        exists = false;

        currentId = null;
      }
    },
  );

  void verify() {
    guard.acceptVerifiedRecovery(
      sessionId: recoveryId,
      verifiedByAuthProvider: true,
      sessionIsValid: true,
    );
  }

  Future<bool> update() {
    return controller.updatePassword(
      password: validPassword,
    );
  }

  void dispose() {
    controller.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecurityFixture fixture;

  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );

    fixture = SecurityFixture();
  });

  tearDown(() {
    fixture.dispose();
  });

  test(
    'Valid link format alone cannot authorize password update',
    () async {
      final uri = Uri.parse(
        '$baseUrl?recovery=true'
        '&recovery_token=$testToken',
      );

      final parsed =
          RecoveryLinkParser.parse(uri);

      expect(parsed.canVerify, isTrue);

      fixture.guard.inspectStartupUri(uri);

      expect(
        fixture.guard.blocksNormalAccess,
        isTrue,
      );

      expect(await fixture.update(), isFalse);

      expect(fixture.updateCalls, 0);
      expect(fixture.logoutCalls, 0);
    },
  );

  test(
    'Restored restriction cannot authorize password update',
    () async {
      await RecoveryRestrictionStorage
          .restrict();

      if (await RecoveryRestrictionStorage
          .isRestricted()) {
        fixture.guard.restoreRestriction();
      }

      expect(
        fixture.guard.blocksNormalAccess,
        isTrue,
      );

      expect(
        fixture.controller.canUpdatePassword,
        isFalse,
      );

      expect(await fixture.update(), isFalse);

      expect(fixture.updateCalls, 0);
    },
  );

  test(
    'Verified recovery remains isolated from normal access',
    () async {
      fixture.verify();

      await RecoveryRestrictionStorage
          .restrict();

      expect(
        fixture.controller.canUpdatePassword,
        isTrue,
      );

      expect(
        fixture.guard.blocksNormalAccess,
        isTrue,
      );

      expect(
        await RecoveryRestrictionStorage
            .isRestricted(),
        isTrue,
      );

      expect(await fixture.update(), isTrue);

      expect(fixture.updateCalls, 1);
      expect(fixture.logoutCalls, 1);

      expect(fixture.exists, isFalse);

      expect(
        fixture.guard.blocksNormalAccess,
        isTrue,
      );

      await RecoveryRestrictionStorage.clear(
        sessionExists: fixture.exists,
      );

      expect(
        fixture.guard.clearAfterTermination(
          sessionExists: fixture.exists,
        ),
        isTrue,
      );

      expect(
        fixture.guard.blocksNormalAccess,
        isFalse,
      );
    },
  );

  test(
    'Failed logout preserves recovery restriction',
    () async {
      fixture.verify();

      fixture.failLogout = true;

      await RecoveryRestrictionStorage
          .restrict();

      expect(await fixture.update(), isFalse);

      expect(
        fixture.controller.passwordUpdated,
        isTrue,
      );

      expect(
        fixture.controller.canReturnToLogin,
        isFalse,
      );

      expect(
        fixture.guard.blocksNormalAccess,
        isTrue,
      );

      await expectLater(
        RecoveryRestrictionStorage.clear(
          sessionExists: fixture.exists,
        ),
        throwsStateError,
      );

      expect(
        await RecoveryRestrictionStorage
            .isRestricted(),
        isTrue,
      );

      expect(await fixture.update(), isFalse);
      expect(fixture.updateCalls, 1);

      fixture.failLogout = false;

      expect(
        await fixture.controller.closeRecovery(),
        isTrue,
      );

      expect(fixture.updateCalls, 1);
      expect(fixture.logoutCalls, 2);
    },
  );

  test(
    'Changed recovery identity cannot update or clear restriction',
    () async {
      fixture.verify();

      await RecoveryRestrictionStorage
          .restrict();

      fixture.currentId =
          'different-session';

      fixture.guard.recheck(
        currentSessionId:
            fixture.currentId,
        sessionIsValid: true,
      );

      expect(await fixture.update(), isFalse);

      expect(fixture.updateCalls, 0);
      expect(fixture.logoutCalls, 0);

      expect(
        fixture.guard.blocksNormalAccess,
        isTrue,
      );

      await expectLater(
        RecoveryRestrictionStorage.clear(
          sessionExists: fixture.exists,
        ),
        throwsStateError,
      );
    },
  );

  test(
    'Expired verified recovery cannot update password',
    () async {
      fixture.verify();

      fixture.expired = true;

      fixture.guard.recheck(
        currentSessionId:
            fixture.currentId,
        sessionIsValid: false,
      );

      expect(
        fixture.controller.canUpdatePassword,
        isFalse,
      );

      expect(await fixture.update(), isFalse);
      expect(fixture.updateCalls, 0);

      expect(
        fixture.guard.blocksNormalAccess,
        isTrue,
      );
    },
  );

  test(
    'Rejected recovery parameter is still cleaned',
    () {
      final uri = Uri.parse(
        '$baseUrl?recovery=false',
      );

      final parsed =
          RecoveryLinkParser.parse(uri);

      expect(parsed.canVerify, isFalse);
      expect(parsed.requiresRestriction, isTrue);

      expect(
        RecoveryUrlCleanup.requiresCleanup(uri),
        isTrue,
      );

      String? replacement;

      RecoveryUrlCleanup.clean(
        startupUri: uri,
        restrictionPersisted: true,
        replaceAction: (path) {
          replacement = path;
        },
      );

      expect(replacement, '/upp-one/');
    },
  );

  test(
    'Cleaned URL after refresh does not restore recovery authorization',
    () async {
      fixture.verify();

      await RecoveryRestrictionStorage
          .restrict();

      final restoredGuard =
          RecoverySessionGuard();

      restoredGuard.inspectStartupUri(
        Uri.parse(baseUrl),
      );

      if (await RecoveryRestrictionStorage
          .isRestricted()) {
        restoredGuard.restoreRestriction();
      }

      expect(
        restoredGuard.blocksNormalAccess,
        isTrue,
      );

      expect(
        restoredGuard.allowsPasswordUpdate(
          currentSessionId: recoveryId,
          sessionIsValid: true,
        ),
        isFalse,
      );
    },
  );
}
