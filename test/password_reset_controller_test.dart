import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/password_reset_controller.dart';
import 'package:upp_one/core/models/password_reset_result.dart';

const recoveryId = 'recovery-session-a';

const validPassword = 'UjianUPP123!';

class RecoveryFixture {
  bool verified = true;

  bool expired = false;

  bool? exists = true;

  String? currentId = recoveryId;

  bool failUpdate = false;

  bool failLogout = false;

  int updateCalls = 0;

  int logoutCalls = 0;

  Completer<bool>? pendingUpdate;

  late final PasswordResetController controller =
      PasswordResetController(
    recoverySessionId: recoveryId,
    isRecoveryVerified: () => verified,
    currentSessionId: () => currentId,
    sessionExists: () => exists,
    isSessionExpired: () => expired,
    updateAction: ({
      required String password,
    }) async {
      updateCalls++;

      final pending = pendingUpdate;

      if (pending != null) {
        return pending.future;
      }

      return !failUpdate;
    },
    signOutAction: () async {
      logoutCalls++;

      if (!failLogout) {
        exists = false;
        currentId = null;
      }
    },
  );

  Future<bool> update({
    String password = validPassword,
  }) {
    return controller.updatePassword(
      password: password,
    );
  }

  void dispose() {
    controller.dispose();
  }
}

void main() {
  late RecoveryFixture fixture;

  setUp(() {
    fixture = RecoveryFixture();
  });

  tearDown(() {
    fixture.dispose();
  });

  test('Initial verified recovery can update',
      () {
    expect(
      fixture.controller.result.status,
      PasswordResetStatus.idle,
    );

    expect(
      fixture.controller.canUpdatePassword,
      isTrue,
    );

    expect(
      fixture.controller.canReturnToLogin,
      isFalse,
    );
  });

  test('Ordinary unverified session is rejected',
      () async {
    fixture.verified = false;

    expect(await fixture.update(), isFalse);

    expect(fixture.updateCalls, 0);
    expect(fixture.logoutCalls, 0);

    expect(
      fixture.controller.result.error,
      PasswordResetError.invalidRecoverySession,
    );

    expect(
      fixture.controller.result.isBlocked,
      isTrue,
    );
  });

  test('Changed session identity is rejected',
      () async {
    fixture.currentId = 'different-session';

    expect(await fixture.update(), isFalse);

    expect(fixture.updateCalls, 0);
    expect(fixture.logoutCalls, 0);

    expect(
      fixture.controller.canUpdatePassword,
      isFalse,
    );
  });

  test('Expired recovery session is rejected',
      () async {
    fixture.expired = true;

    expect(await fixture.update(), isFalse);
    expect(fixture.updateCalls, 0);

    expect(
      fixture.controller.result.error,
      PasswordResetError.invalidRecoverySession,
    );
  });

  test('Unknown session status fails closed',
      () async {
    fixture.exists = null;

    expect(await fixture.update(), isFalse);
    expect(fixture.updateCalls, 0);
    expect(fixture.logoutCalls, 0);

    expect(
      fixture.controller.result.isBlocked,
      isTrue,
    );
  });

  test('Invalid password prevents update',
      () async {
    expect(
      await fixture.update(
        password: 'weak',
      ),
      isFalse,
    );

    expect(fixture.updateCalls, 0);

    expect(
      fixture.controller.result.error,
      PasswordResetError.invalidPassword,
    );

    expect(
      fixture.controller.canUpdatePassword,
      isTrue,
    );
  });

  test('Successful update terminates recovery',
      () async {
    expect(await fixture.update(), isTrue);

    expect(fixture.updateCalls, 1);
    expect(fixture.logoutCalls, 1);
    expect(fixture.exists, isFalse);

    expect(
      fixture.controller.passwordUpdated,
      isTrue,
    );

    expect(
      fixture.controller.isCompleted,
      isTrue,
    );

    expect(
      fixture.controller.canReturnToLogin,
      isTrue,
    );

    expect(
      fixture.controller.canUpdatePassword,
      isFalse,
    );

    expect(await fixture.update(), isFalse);

    expect(fixture.updateCalls, 1);
  });

  test('Failed update can be retried',
      () async {
    fixture.failUpdate = true;

    expect(await fixture.update(), isFalse);

    expect(fixture.updateCalls, 1);
    expect(fixture.logoutCalls, 0);

    expect(
      fixture.controller.result.error,
      PasswordResetError.updateFailed,
    );

    fixture.failUpdate = false;

    expect(await fixture.update(), isTrue);

    expect(fixture.updateCalls, 2);
    expect(fixture.logoutCalls, 1);
  });

  test('Failed termination blocks another update',
      () async {
    fixture.failLogout = true;

    expect(await fixture.update(), isFalse);

    expect(
      fixture.controller.passwordUpdated,
      isTrue,
    );

    expect(
      fixture.controller.result.error,
      PasswordResetError.terminationFailed,
    );

    expect(
      fixture.controller.canReturnToLogin,
      isFalse,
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

    expect(
      fixture.controller.isCompleted,
      isTrue,
    );
  });

  test('Concurrent updates are prevented',
      () async {
    final pending = Completer<bool>();

    fixture.pendingUpdate = pending;

    final first = fixture.update();

    expect(
      fixture.controller.isProcessing,
      isTrue,
    );

    expect(await fixture.update(), isFalse);

    expect(
      await fixture.controller.closeRecovery(),
      isFalse,
    );

    expect(fixture.updateCalls, 1);

    pending.complete(true);

    expect(await first, isTrue);

    expect(fixture.logoutCalls, 1);
  });

  test('Identity change during update blocks logout',
      () async {
    final pending = Completer<bool>();

    fixture.pendingUpdate = pending;

    final operation = fixture.update();

    fixture.currentId = 'different-session';

    pending.complete(true);

    expect(await operation, isFalse);

    expect(fixture.updateCalls, 1);
    expect(fixture.logoutCalls, 0);

    expect(
      fixture.controller.result.isBlocked,
      isTrue,
    );

    expect(
      fixture.controller.canReturnToLogin,
      isFalse,
    );
  });

  test('Expired recovery can be safely closed',
      () async {
    fixture.expired = true;

    fixture.controller.recheck();

    expect(
      fixture.controller.result.isBlocked,
      isTrue,
    );

    expect(await fixture.update(), isFalse);

    expect(
      await fixture.controller.closeRecovery(),
      isTrue,
    );

    expect(fixture.updateCalls, 0);
    expect(fixture.logoutCalls, 1);

    expect(
      fixture.controller.canReturnToLogin,
      isTrue,
    );

    expect(
      fixture.controller.isCompleted,
      isFalse,
    );
  });
}
