import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upp_one/core/services/recovery_session_guard.dart';
import 'package:upp_one/core/services/recovery_restriction_storage.dart';

const baseUrl =
    'https://sebutpro-my.github.io/upp-one/';

const recoveryId = 'recovery-session-a';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(
      <String, Object>{},
    );
  });

  group('Recovery Session Guard', () {
    test('Normal startup does not restrict access',
        () {
      final guard = RecoverySessionGuard();

      guard.inspectStartupUri(
        Uri.parse(baseUrl),
      );

      expect(
        guard.state,
        RecoveryAccessState.normal,
      );

      expect(
        guard.blocksNormalAccess,
        isFalse,
      );

      expect(
        guard.allowsPasswordUpdate(
          currentSessionId: recoveryId,
          sessionIsValid: true,
        ),
        isFalse,
      );
    });

    test('Recovery query parameters restrict access',
        () {
      final guard = RecoverySessionGuard();

      guard.inspectStartupUri(
        Uri.parse(
          '${baseUrl}?type=recovery',
        ),
      );

      expect(
        guard.state,
        RecoveryAccessState.awaitingVerification,
      );

      expect(
        guard.blocksNormalAccess,
        isTrue,
      );
    });

    test('Recovery fragment restricts access',
        () {
      final guard = RecoverySessionGuard();

      guard.inspectStartupUri(
        Uri.parse(
          '$baseUrl#access_token=example'
          '&type=recovery',
        ),
      );

      expect(
        guard.blocksNormalAccess,
        isTrue,
      );
    });

    test('PKCE code requires authentication verification',
        () {
      final guard = RecoverySessionGuard();

      guard.inspectStartupUri(
        Uri.parse(
          '${baseUrl}?code=example-code',
        ),
      );

      expect(
        guard.blocksNormalAccess,
        isTrue,
      );

      expect(
        guard.allowsPasswordUpdate(
          currentSessionId: recoveryId,
          sessionIsValid: true,
        ),
        isFalse,
      );
    });

    test('Authentication error links remain restricted',
        () {
      for (final suffix in [
        '?error_code=otp_expired',
        '#error=access_denied',
        '?token_hash=example',
        '?recovery=true',
        '#/reset?type=recovery',
      ]) {
        expect(
          RecoverySessionGuard.hasRecoveryLink(
            Uri.parse('$baseUrl$suffix'),
          ),
          isTrue,
        );
      }
    });

    test('Unverified recovery cannot update password',
        () {
      final guard = RecoverySessionGuard();

      guard.requireRecoveryVerification();

      final accepted =
          guard.acceptVerifiedRecovery(
        sessionId: recoveryId,
        verifiedByAuthProvider: false,
        sessionIsValid: true,
      );

      expect(accepted, isFalse);

      expect(
        guard.state,
        RecoveryAccessState.blocked,
      );

      expect(
        guard.blocksNormalAccess,
        isTrue,
      );
    });

    test('Verified recovery permits matching session only',
        () {
      final guard = RecoverySessionGuard();

      guard.requireRecoveryVerification();

      expect(
        guard.acceptVerifiedRecovery(
          sessionId: recoveryId,
          verifiedByAuthProvider: true,
          sessionIsValid: true,
        ),
        isTrue,
      );

      expect(
        guard.blocksNormalAccess,
        isTrue,
      );

      expect(
        guard.allowsPasswordUpdate(
          currentSessionId: recoveryId,
          sessionIsValid: true,
        ),
        isTrue,
      );

      expect(
        guard.allowsPasswordUpdate(
          currentSessionId: 'different-session',
          sessionIsValid: true,
        ),
        isFalse,
      );
    });

    test('Missing or invalid recovery session is blocked',
        () {
      for (final sessionId in <String?>[
        null,
        '',
        '   ',
      ]) {
        final guard = RecoverySessionGuard();

        expect(
          guard.acceptVerifiedRecovery(
            sessionId: sessionId,
            verifiedByAuthProvider: true,
            sessionIsValid: true,
          ),
          isFalse,
        );

        expect(
          guard.blocksNormalAccess,
          isTrue,
        );
      }

      final guard = RecoverySessionGuard();

      expect(
        guard.acceptVerifiedRecovery(
          sessionId: recoveryId,
          verifiedByAuthProvider: true,
          sessionIsValid: false,
        ),
        isFalse,
      );
    });

    test('Identity change invalidates verified recovery',
        () {
      final guard = RecoverySessionGuard();

      guard.acceptVerifiedRecovery(
        sessionId: recoveryId,
        verifiedByAuthProvider: true,
        sessionIsValid: true,
      );

      guard.recheck(
        currentSessionId: 'different-session',
        sessionIsValid: true,
      );

      expect(
        guard.state,
        RecoveryAccessState.blocked,
      );

      expect(
        guard.verifiedSessionId,
        isNull,
      );
    });

    test('Expired recovery becomes blocked',
        () {
      final guard = RecoverySessionGuard();

      guard.acceptVerifiedRecovery(
        sessionId: recoveryId,
        verifiedByAuthProvider: true,
        sessionIsValid: true,
      );

      guard.recheck(
        currentSessionId: recoveryId,
        sessionIsValid: false,
      );

      expect(
        guard.state,
        RecoveryAccessState.blocked,
      );
    });

    test('Restored restriction does not restore verification',
        () {
      final guard = RecoverySessionGuard();

      guard.restoreRestriction();

      expect(
        guard.blocksNormalAccess,
        isTrue,
      );

      expect(
        guard.allowsPasswordUpdate(
          currentSessionId: recoveryId,
          sessionIsValid: true,
        ),
        isFalse,
      );
    });

    test('Only confirmed absence clears restriction',
        () {
      final guard = RecoverySessionGuard();

      guard.restoreRestriction();

      expect(
        guard.clearAfterTermination(
          sessionExists: true,
        ),
        isFalse,
      );

      expect(
        guard.clearAfterTermination(
          sessionExists: null,
        ),
        isFalse,
      );

      expect(
        guard.blocksNormalAccess,
        isTrue,
      );

      expect(
        guard.clearAfterTermination(
          sessionExists: false,
        ),
        isTrue,
      );

      expect(
        guard.blocksNormalAccess,
        isFalse,
      );
    });
  });

  group('Recovery Restriction Storage', () {
    test('Missing restriction is false',
        () async {
      expect(
        await RecoveryRestrictionStorage
            .isRestricted(),
        isFalse,
      );
    });

    test('Restriction persists in storage',
        () async {
      await RecoveryRestrictionStorage
          .restrict();

      expect(
        await RecoveryRestrictionStorage
            .isRestricted(),
        isTrue,
      );

      final preferences =
          await SharedPreferences.getInstance();

      await preferences.reload();

      expect(
        preferences.getBool(
          RecoveryRestrictionStorage
              .storageKey,
        ),
        isTrue,
      );
    });

    test('Corrupted restriction remains blocked',
        () async {
      final preferences =
          await SharedPreferences.getInstance();

      await preferences.setString(
        RecoveryRestrictionStorage.storageKey,
        'invalid-value',
      );

      expect(
        await RecoveryRestrictionStorage
            .isRestricted(),
        isTrue,
      );
    });

    test('Restriction clears only after termination',
        () async {
      await RecoveryRestrictionStorage
          .restrict();

      for (final exists in <bool?>[
        true,
        null,
      ]) {
        await expectLater(
          RecoveryRestrictionStorage.clear(
            sessionExists: exists,
          ),
          throwsStateError,
        );
      }

      expect(
        await RecoveryRestrictionStorage
            .isRestricted(),
        isTrue,
      );

      await RecoveryRestrictionStorage.clear(
        sessionExists: false,
      );

      expect(
        await RecoveryRestrictionStorage
            .isRestricted(),
        isFalse,
      );
    });
  });
}
