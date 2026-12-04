import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/password_recovery_result.dart';
import 'package:upp_one/core/services/supabase_password_recovery_service.dart';
import 'package:upp_one/core/controllers/password_recovery_controller.dart';

const testEmail = 'ujian@example.com';

void main() {
  group('Password Recovery Result', () {
    test('Initial result is idle', () {
      const result =
          PasswordRecoveryResult.idle();

      expect(result.isIdle, isTrue);
      expect(result.isSubmitting, isFalse);
      expect(result.isSubmitted, isFalse);
      expect(result.hasError, isFalse);
      expect(result.errorMessage, isEmpty);
    });

    test('Submitting result has correct state', () {
      const result =
          PasswordRecoveryResult.submitting();

      expect(result.isSubmitting, isTrue);
      expect(result.isIdle, isFalse);
      expect(result.hasError, isFalse);
    });

    test('Submitted message does not confirm account existence',
        () {
      const result =
          PasswordRecoveryResult.submitted();

      expect(result.isSubmitted, isTrue);
      expect(result.hasError, isFalse);

      expect(
        result.successMessage,
        contains('Jika alamat e-mel'),
      );

      expect(
        result.successMessage,
        contains('folder spam'),
      );
    });

    test('Failure messages are available', () {
      for (final error
          in PasswordRecoveryError.values) {
        if (error ==
            PasswordRecoveryError.none) {
          continue;
        }

        final result =
            PasswordRecoveryResult.failed(
          error: error,
        );

        expect(result.hasError, isTrue);
        expect(result.isSubmitted, isFalse);
        expect(result.errorMessage, isNotEmpty);
      }
    });
  });

  group('Password Recovery Runner', () {
    test('Invalid email does not send request',
        () async {
      int calls = 0;

      final runner = PasswordRecoveryRunner(
        isServiceReady: () => true,
        requestAction: ({
          required String email,
        }) async {
          calls++;
        },
      );

      for (final email in [
        '',
        '   ',
        'invalid-email',
        'test@',
        '@example.com',
        'a b@example.com',
      ]) {
        final result =
            await runner.requestRecovery(
          email: email,
        );

        expect(
          result.error,
          PasswordRecoveryError.invalidInput,
        );
      }

      expect(calls, 0);
      expect(runner.isSubmitting, isFalse);
    });

    test('Unavailable service does not send request',
        () async {
      int calls = 0;

      final runner = PasswordRecoveryRunner(
        isServiceReady: () => false,
        requestAction: ({
          required String email,
        }) async {
          calls++;
        },
      );

      final result =
          await runner.requestRecovery(
        email: testEmail,
      );

      expect(
        result.error,
        PasswordRecoveryError.serviceUnavailable,
      );

      expect(calls, 0);
      expect(runner.isSubmitting, isFalse);
    });

    test('Successful request trims email',
        () async {
      String? receivedEmail;

      final runner = PasswordRecoveryRunner(
        isServiceReady: () => true,
        requestAction: ({
          required String email,
        }) async {
          receivedEmail = email;
        },
      );

      final result =
          await runner.requestRecovery(
        email: '  $testEmail  ',
      );

      expect(result.isSubmitted, isTrue);
      expect(receivedEmail, testEmail);
      expect(runner.isSubmitting, isFalse);
    });

    test('Account specific errors remain generic',
        () async {
      for (final code in [
        'user_not_found',
        'email_not_confirmed',
        'user_banned',
      ]) {
        final runner = PasswordRecoveryRunner(
          isServiceReady: () => true,
          requestAction: ({
            required String email,
          }) async {
            throw AuthException(
              'Account specific information',
              code: code,
            );
          },
        );

        final result =
            await runner.requestRecovery(
          email: testEmail,
        );

        expect(result.isSubmitted, isTrue);
        expect(result.hasError, isFalse);

        expect(
          result.successMessage,
          isNot(
            contains(
              'Account specific information',
            ),
          ),
        );
      }
    });

    test('Rate limit errors are mapped safely',
        () async {
      for (final exception in [
        const AuthException(
          'Rate limit',
          code: 'over_email_send_rate_limit',
        ),
        const AuthException(
          'Rate limit',
          statusCode: '429',
        ),
      ]) {
        final runner = PasswordRecoveryRunner(
          isServiceReady: () => true,
          requestAction: ({
            required String email,
          }) async {
            throw exception;
          },
        );

        final result =
            await runner.requestRecovery(
          email: testEmail,
        );

        expect(
          result.error,
          PasswordRecoveryError.rateLimited,
        );
      }
    });

    test('Timeout and network errors are mapped',
        () async {
      final errors = <Object>[
        TimeoutException('Timeout'),
        http.ClientException('Network error'),
        const AuthException(
          'Gateway timeout',
          statusCode: '504',
        ),
      ];

      final expected = [
        PasswordRecoveryError.timeout,
        PasswordRecoveryError.networkError,
        PasswordRecoveryError.timeout,
      ];

      for (int i = 0; i < errors.length; i++) {
        final runner = PasswordRecoveryRunner(
          isServiceReady: () => true,
          requestAction: ({
            required String email,
          }) async {
            throw errors[i];
          },
        );

        final result =
            await runner.requestRecovery(
          email: testEmail,
        );

        expect(result.error, expected[i]);
        expect(runner.isSubmitting, isFalse);
      }
    });

    test('Server and unexpected errors are safe',
        () async {
      final errors = <Object>[
        const AuthException(
          'Internal server information',
          statusCode: '503',
        ),
        StateError('Internal exception'),
      ];

      final expected = [
        PasswordRecoveryError.serviceUnavailable,
        PasswordRecoveryError.unknown,
      ];

      for (int i = 0; i < errors.length; i++) {
        final runner = PasswordRecoveryRunner(
          isServiceReady: () => true,
          requestAction: ({
            required String email,
          }) async {
            throw errors[i];
          },
        );

        final result =
            await runner.requestRecovery(
          email: testEmail,
        );

        expect(result.error, expected[i]);

        expect(
          result.errorMessage,
          isNot(contains('Internal')),
        );
      }
    });

    test('Concurrent requests are prevented',
        () async {
      int calls = 0;

      final pending = Completer<void>();

      final runner = PasswordRecoveryRunner(
        isServiceReady: () => true,
        requestAction: ({
          required String email,
        }) async {
          calls++;
          await pending.future;
        },
      );

      final first = runner.requestRecovery(
        email: testEmail,
      );

      expect(runner.isSubmitting, isTrue);

      final second =
          await runner.requestRecovery(
        email: testEmail,
      );

      expect(second.isSubmitting, isTrue);
      expect(calls, 1);

      pending.complete();

      expect(
        (await first).isSubmitted,
        isTrue,
      );

      expect(runner.isSubmitting, isFalse);
    });

    test('Failed request can be retried',
        () async {
      int calls = 0;

      final runner = PasswordRecoveryRunner(
        isServiceReady: () => true,
        requestAction: ({
          required String email,
        }) async {
          calls++;

          if (calls == 1) {
            throw TimeoutException('Timeout');
          }
        },
      );

      final first =
          await runner.requestRecovery(
        email: testEmail,
      );

      expect(first.hasError, isTrue);

      final second =
          await runner.requestRecovery(
        email: testEmail,
      );

      expect(second.isSubmitted, isTrue);
      expect(calls, 2);
    });
  });

  group('Password Recovery Controller', () {
    test('Controller starts in idle state', () {
      final controller =
          PasswordRecoveryController();

      try {
        expect(controller.isIdle, isTrue);
        expect(controller.canSubmit, isTrue);
        expect(controller.attemptCount, 0);
      } finally {
        controller.dispose();
      }
    });

    test('Successful submission blocks duplicates',
        () async {
      int calls = 0;

      final controller =
          PasswordRecoveryController(
        requestAction: ({
          required String email,
        }) async {
          calls++;

          return const PasswordRecoveryResult
              .submitted();
        },
      );

      try {
        await controller.requestRecovery(
          email: testEmail,
        );

        expect(controller.isSubmitted, isTrue);
        expect(controller.canSubmit, isFalse);

        await controller.requestRecovery(
          email: testEmail,
        );

        expect(calls, 1);
        expect(controller.attemptCount, 1);
      } finally {
        controller.dispose();
      }
    });

    test('Pending submission blocks additional calls',
        () async {
      final pending =
          Completer<PasswordRecoveryResult>();

      int calls = 0;

      final controller =
          PasswordRecoveryController(
        requestAction: ({
          required String email,
        }) {
          calls++;

          return pending.future;
        },
      );

      try {
        final first =
            controller.requestRecovery(
          email: testEmail,
        );

        expect(controller.isSubmitting, isTrue);
        expect(controller.canSubmit, isFalse);

        await controller.requestRecovery(
          email: testEmail,
        );

        expect(calls, 1);

        pending.complete(
          const PasswordRecoveryResult.submitted(),
        );

        await first;

        expect(controller.isSubmitted, isTrue);
      } finally {
        controller.dispose();
      }
    });

    test('Failure can be cleared and retried',
        () async {
      int calls = 0;

      final controller =
          PasswordRecoveryController(
        requestAction: ({
          required String email,
        }) async {
          calls++;

          if (calls == 1) {
            return const PasswordRecoveryResult
                .failed(
              error:
                  PasswordRecoveryError.networkError,
            );
          }

          return const PasswordRecoveryResult
              .submitted();
        },
      );

      try {
        await controller.requestRecovery(
          email: testEmail,
        );

        expect(controller.hasError, isTrue);
        expect(controller.canSubmit, isTrue);

        controller.clearError();

        expect(controller.isIdle, isTrue);

        await controller.requestRecovery(
          email: testEmail,
        );

        expect(controller.isSubmitted, isTrue);
        expect(controller.attemptCount, 2);
      } finally {
        controller.dispose();
      }
    });

    test('Late result after disposal is ignored',
        () async {
      final pending =
          Completer<PasswordRecoveryResult>();

      final controller =
          PasswordRecoveryController(
        requestAction: ({
          required String email,
        }) => pending.future,
      );

      int notifications = 0;

      controller.addListener(() {
        notifications++;
      });

      final operation =
          controller.requestRecovery(
        email: testEmail,
      );

      expect(notifications, 1);

      controller.dispose();

      pending.complete(
        const PasswordRecoveryResult.submitted(),
      );

      await operation;

      expect(notifications, 1);
      expect(controller.canSubmit, isFalse);

      expect(
        controller.isSubmitted,
        isFalse,
      );
    });
  });
}
