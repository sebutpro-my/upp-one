import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/sign_out_result.dart';
import 'package:upp_one/core/services/supabase_sign_out_service.dart';
import 'package:upp_one/core/controllers/sign_out_controller.dart';

SupabaseSignOutRunner createRunner({
  bool isReady = true,
  required bool Function() hasSession,
  required Future<void> Function() action,
}) {
  return SupabaseSignOutRunner(
    isServiceReady: () => isReady,
    hasSession: hasSession,
    signOutAction: action,
  );
}

void main() {
  group('SignOutResult', () {
    test('Idle result has correct state', () {
      const result = SignOutResult.idle();

      expect(result.isIdle, isTrue);
      expect(result.isSigningOut, isFalse);
      expect(result.isSignedOut, isFalse);
      expect(result.hasError, isFalse);
      expect(result.error, SignOutError.none);
      expect(result.errorMessage, isEmpty);
    });

    test('Signing out result has correct state', () {
      const result = SignOutResult.signingOut();

      expect(result.isIdle, isFalse);
      expect(result.isSigningOut, isTrue);
      expect(result.isSignedOut, isFalse);
      expect(result.hasError, isFalse);
      expect(result.error, SignOutError.none);
    });

    test('Signed out result has correct state', () {
      const result = SignOutResult.signedOut();

      expect(result.isSignedOut, isTrue);
      expect(result.isSigningOut, isFalse);
      expect(result.hasError, isFalse);
      expect(result.errorMessage, isEmpty);
    });

    test('Failed result has correct state', () {
      const result = SignOutResult.failed(
        error: SignOutError.networkError,
      );

      expect(result.hasError, isTrue);
      expect(result.isIdle, isFalse);
      expect(result.isSigningOut, isFalse);
      expect(result.isSignedOut, isFalse);
    });

    test('All failure types have safe messages', () {
      for (final error in SignOutError.values) {
        if (error == SignOutError.none) {
          continue;
        }

        final result = SignOutResult.failed(
          error: error,
        );

        expect(result.hasError, isTrue);
        expect(result.errorMessage, isNotEmpty);
      }
    });

    test('Network error has correct message', () {
      const result = SignOutResult.failed(
        error: SignOutError.networkError,
      );

      expect(
        result.errorMessage,
        'Sambungan ke pelayan gagal. '
        'Sila semak sambungan internet anda.',
      );
    });

    test('Active session error has correct message', () {
      const result = SignOutResult.failed(
        error: SignOutError.sessionStillActive,
      );

      expect(
        result.errorMessage,
        'Sesi pengguna masih aktif. '
        'Sila cuba tamatkan sesi semula.',
      );
    });

    test('Failed result rejects none error', () {
      expect(
        () => SignOutResult.failed(
          error: SignOutError.none,
        ),
        throwsAssertionError,
      );
    });
  });

  group('SupabaseSignOutRunner', () {
    test('Unavailable service does not start action', () async {
      int calls = 0;

      final runner = createRunner(
        isReady: false,
        hasSession: () => true,
        action: () async {
          calls++;
        },
      );

      final result = await runner.signOut();

      expect(result.hasError, isTrue);
      expect(
        result.error,
        SignOutError.serviceUnavailable,
      );
      expect(calls, 0);
      expect(runner.isSigningOut, isFalse);
    });

    test('Missing session is already signed out', () async {
      int calls = 0;

      final runner = createRunner(
        hasSession: () => false,
        action: () async {
          calls++;
        },
      );

      final result = await runner.signOut();

      expect(result.isSignedOut, isTrue);
      expect(calls, 0);
    });

    test('Successful action removes session', () async {
      bool sessionExists = true;
      int calls = 0;

      final runner = createRunner(
        hasSession: () => sessionExists,
        action: () async {
          calls++;
          sessionExists = false;
        },
      );

      final result = await runner.signOut();

      expect(result.isSignedOut, isTrue);
      expect(sessionExists, isFalse);
      expect(calls, 1);
      expect(runner.isSigningOut, isFalse);
    });

    test('Remaining session produces failure', () async {
      final runner = createRunner(
        hasSession: () => true,
        action: () async {},
      );

      final result = await runner.signOut();

      expect(result.hasError, isTrue);
      expect(
        result.error,
        SignOutError.sessionStillActive,
      );
    });

    test('Concurrent requests are blocked', () async {
      final pending = Completer<void>();

      bool sessionExists = true;
      int calls = 0;

      final runner = createRunner(
        hasSession: () => sessionExists,
        action: () {
          calls++;
          return pending.future;
        },
      );

      final first = runner.signOut();

      expect(runner.isSigningOut, isTrue);

      final second = await runner.signOut();

      expect(second.isSigningOut, isTrue);
      expect(calls, 1);

      sessionExists = false;
      pending.complete();

      final result = await first;

      expect(result.isSignedOut, isTrue);
      expect(runner.isSigningOut, isFalse);
      expect(calls, 1);
    });

    test('Network exception is handled safely', () async {
      final runner = createRunner(
        hasSession: () => true,
        action: () async {
          throw http.ClientException(
            'Simulated network failure',
          );
        },
      );

      final result = await runner.signOut();

      expect(result.hasError, isTrue);
      expect(result.error, SignOutError.networkError);
      expect(runner.isSigningOut, isFalse);
    });

    test('Timeout exception is handled safely', () async {
      final runner = createRunner(
        hasSession: () => true,
        action: () async {
          throw TimeoutException(
            'Simulated timeout',
          );
        },
      );

      final result = await runner.signOut();

      expect(result.hasError, isTrue);
      expect(result.error, SignOutError.timeout);
      expect(runner.isSigningOut, isFalse);
    });

    test('Auth exception is mapped correctly', () async {
      final runner = createRunner(
        hasSession: () => true,
        action: () async {
          throw const AuthException(
            'Simulated rate limit',
            statusCode: '429',
          );
        },
      );

      final result = await runner.signOut();

      expect(result.hasError, isTrue);
      expect(result.error, SignOutError.rateLimited);
    });

    test('Unknown exception is handled safely', () async {
      final runner = createRunner(
        hasSession: () => true,
        action: () async {
          throw StateError(
            'Simulated internal failure',
          );
        },
      );

      final result = await runner.signOut();

      expect(result.hasError, isTrue);
      expect(result.error, SignOutError.unknown);

      expect(
        result.errorMessage,
        isNot(contains('Simulated internal')),
      );
    });

    test('Retry succeeds after initial failure', () async {
      bool sessionExists = true;
      int calls = 0;

      final runner = createRunner(
        hasSession: () => sessionExists,
        action: () async {
          calls++;

          if (calls == 1) {
            throw http.ClientException(
              'Simulated network failure',
            );
          }

          sessionExists = false;
        },
      );

      final first = await runner.signOut();

      expect(first.hasError, isTrue);
      expect(runner.isSigningOut, isFalse);

      final second = await runner.signOut();

      expect(second.isSignedOut, isTrue);
      expect(sessionExists, isFalse);
      expect(calls, 2);
    });

    test('Session read exception is handled safely', () async {
      int calls = 0;

      final runner = createRunner(
        hasSession: () {
          throw StateError(
            'Simulated session read failure',
          );
        },
        action: () async {
          calls++;
        },
      );

      final result = await runner.signOut();

      expect(result.hasError, isTrue);
      expect(result.error, SignOutError.unknown);
      expect(calls, 0);
      expect(runner.isSigningOut, isFalse);
    });

    test('Removed session with network error remains failure', () async {
      bool sessionExists = true;

      final runner = createRunner(
        hasSession: () => sessionExists,
        action: () async {
          sessionExists = false;

          throw http.ClientException(
            'Simulated network failure',
          );
        },
      );

      final result = await runner.signOut();

      expect(sessionExists, isFalse);
      expect(result.hasError, isTrue);
      expect(result.error, SignOutError.networkError);

      final next = await runner.signOut();

      expect(next.isSignedOut, isTrue);
    });
  });

  group('Sign out exception mapping', () {
    test('HTTP 429 maps to rate limited', () {
      final error =
          SupabaseSignOutRunner.mapAuthException(
        const AuthException(
          'Rate limit',
          statusCode: '429',
        ),
      );

      expect(error, SignOutError.rateLimited);
    });

    test('HTTP 408 maps to timeout', () {
      final error =
          SupabaseSignOutRunner.mapAuthException(
        const AuthException(
          'Request timeout',
          statusCode: '408',
        ),
      );

      expect(error, SignOutError.timeout);
    });

    test('HTTP 504 maps to timeout', () {
      final error =
          SupabaseSignOutRunner.mapAuthException(
        const AuthException(
          'Gateway timeout',
          statusCode: '504',
        ),
      );

      expect(error, SignOutError.timeout);
    });

    test('Other HTTP 5xx map to service unavailable', () {
      for (final code in ['500', '502', '503', '599']) {
        final error =
            SupabaseSignOutRunner.mapAuthException(
          AuthException(
            'Server failure',
            statusCode: code,
          ),
        );

        expect(
          error,
          SignOutError.serviceUnavailable,
        );
      }
    });

    test('Unknown status maps to unknown error', () {
      final error =
          SupabaseSignOutRunner.mapAuthException(
        const AuthException(
          'Unexpected failure',
          statusCode: '400',
        ),
      );

      expect(error, SignOutError.unknown);
    });

    test('Missing or non-numeric status is handled safely', () {
      for (final code in [null, 'invalid']) {
        final error =
            SupabaseSignOutRunner.mapAuthException(
          AuthException(
            'Unexpected failure',
            statusCode: code,
          ),
        );

        expect(error, SignOutError.unknown);
      }
    });
  });

  group('SignOutController', () {
    test('Initial state is idle', () {
      final controller = SignOutController(
        signOutAction: () async {
          return const SignOutResult.signedOut();
        },
      );

      addTearDown(controller.dispose);

      expect(controller.isIdle, isTrue);
      expect(controller.canSignOut, isTrue);
      expect(controller.attemptCount, 0);
      expect(controller.hasError, isFalse);
    });

    test('Successful action updates status', () async {
      final controller = SignOutController(
        signOutAction: () async {
          return const SignOutResult.signedOut();
        },
      );

      addTearDown(controller.dispose);

      await controller.signOut();

      expect(controller.isSignedOut, isTrue);
      expect(controller.isSigningOut, isFalse);
      expect(controller.canSignOut, isFalse);
      expect(controller.attemptCount, 1);
    });

    test('Loading state blocks concurrent requests', () async {
      final pending = Completer<SignOutResult>();

      int calls = 0;

      final controller = SignOutController(
        signOutAction: () {
          calls++;
          return pending.future;
        },
      );

      addTearDown(controller.dispose);

      final first = controller.signOut();

      expect(controller.isSigningOut, isTrue);
      expect(controller.canSignOut, isFalse);

      await controller.signOut();

      expect(calls, 1);
      expect(controller.attemptCount, 1);

      pending.complete(
        const SignOutResult.signedOut(),
      );

      await first;

      expect(controller.isSignedOut, isTrue);
    });

    test('Failure permits another attempt', () async {
      int calls = 0;

      final controller = SignOutController(
        signOutAction: () async {
          calls++;

          if (calls == 1) {
            return const SignOutResult.failed(
              error: SignOutError.networkError,
            );
          }

          return const SignOutResult.signedOut();
        },
      );

      addTearDown(controller.dispose);

      await controller.signOut();

      expect(controller.hasError, isTrue);
      expect(controller.canSignOut, isTrue);

      await controller.signOut();

      expect(controller.isSignedOut, isTrue);
      expect(controller.attemptCount, 2);
      expect(calls, 2);
    });

    test('Clear error resets controller to idle', () async {
      final controller = SignOutController(
        signOutAction: () async {
          return const SignOutResult.failed(
            error: SignOutError.networkError,
          );
        },
      );

      addTearDown(controller.dispose);

      await controller.signOut();

      expect(controller.hasError, isTrue);

      controller.clearError();

      expect(controller.isIdle, isTrue);
      expect(controller.hasError, isFalse);
      expect(controller.errorMessage, isEmpty);
      expect(controller.canSignOut, isTrue);
      expect(controller.attemptCount, 1);
    });

    test('Unexpected exception becomes safe failure', () async {
      final controller = SignOutController(
        signOutAction: () async {
          throw StateError(
            'Simulated internal failure',
          );
        },
      );

      addTearDown(controller.dispose);

      await controller.signOut();

      expect(controller.hasError, isTrue);
      expect(
        controller.result.error,
        SignOutError.unknown,
      );
      expect(controller.canSignOut, isTrue);
    });

    test('Non-final service results become failure', () async {
      for (final result in [
        const SignOutResult.idle(),
        const SignOutResult.signingOut(),
      ]) {
        final controller = SignOutController(
          signOutAction: () async => result,
        );

        addTearDown(controller.dispose);

        await controller.signOut();

        expect(controller.hasError, isTrue);
        expect(
          controller.result.error,
          SignOutError.serviceUnavailable,
        );
      }
    });

    test('Listeners receive loading and final states', () async {
      final pending = Completer<SignOutResult>();

      final controller = SignOutController(
        signOutAction: () => pending.future,
      );

      addTearDown(controller.dispose);

      final states = <SignOutStatus>[];

      controller.addListener(() {
        states.add(controller.result.status);
      });

      final operation = controller.signOut();

      expect(
        states,
        [SignOutStatus.signingOut],
      );

      pending.complete(
        const SignOutResult.signedOut(),
      );

      await operation;

      expect(
        states,
        [
          SignOutStatus.signingOut,
          SignOutStatus.signedOut,
        ],
      );
    });

    test('Disposal prevents late notifications', () async {
      final pending = Completer<SignOutResult>();

      final controller = SignOutController(
        signOutAction: () => pending.future,
      );

      int notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      final operation = controller.signOut();

      expect(notifications, 1);

      controller.dispose();

      pending.complete(
        const SignOutResult.signedOut(),
      );

      await operation;

      expect(notifications, 1);
      expect(controller.canSignOut, isFalse);
    });

    test('Actions are ignored after success or disposal', () async {
      int calls = 0;

      final controller = SignOutController(
        signOutAction: () async {
          calls++;
          return const SignOutResult.signedOut();
        },
      );

      await controller.signOut();
      await controller.signOut();

      controller.clearError();

      expect(controller.isSignedOut, isTrue);
      expect(calls, 1);

      controller.dispose();

      await controller.signOut();
      controller.clearError();

      expect(calls, 1);
      expect(controller.canSignOut, isFalse);
    });
  });
}
