import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:upp_one/core/models/auth_result.dart';
import 'package:upp_one/core/services/supabase_auth_service.dart';

const testEmail = 'ujian@example.com';
const testPassword = 'Ujian123!';

class AuthFixture {
  bool ready = true;
  bool authenticationResult = true;

  int calls = 0;
  int readinessChecks = 0;

  String? receivedEmail;
  String? receivedPassword;

  Future<bool> Function()? customAction;

  late final SupabaseAuthRunner runner =
      SupabaseAuthRunner(
    isServiceReady: () {
      readinessChecks++;

      return ready;
    },
    authenticator: ({
      required String email,
      required String password,
    }) async {
      calls++;

      receivedEmail = email;
      receivedPassword = password;

      final action = customAction;

      if (action != null) {
        return await action();
      }

      return authenticationResult;
    },
  );

  Future<AuthResult> signIn({
    String email = testEmail,
    String password = testPassword,
  }) {
    return runner.signIn(
      email: email,
      password: password,
    );
  }
}

void expectFailure(
  AuthResult result,
  AuthError error,
) {
  expect(
    result.status,
    AuthStatus.failed,
  );

  expect(result.error, error);
  expect(result.hasError, isTrue);
  expect(result.isAuthenticated, isFalse);
  expect(result.errorMessage, isNotEmpty);
}

void expectSuccess(
  AuthResult result,
) {
  expect(
    result.status,
    AuthStatus.authenticated,
  );

  expect(
    result.error,
    AuthError.none,
  );

  expect(result.isAuthenticated, isTrue);
  expect(result.hasError, isFalse);
  expect(result.errorMessage, isEmpty);
}

void main() {
  group('SupabaseAuthRunner input validation', () {
    const invalidInputs = [
      (
        name: 'Empty email',
        email: '',
        password: testPassword,
      ),
      (
        name: 'Invalid email format',
        email: 'invalid-email',
        password: testPassword,
      ),
      (
        name: 'Email without domain extension',
        email: 'user@example',
        password: testPassword,
      ),
      (
        name: 'Email containing internal whitespace',
        email: 'user name@example.com',
        password: testPassword,
      ),
      (
        name: 'Empty password',
        email: testEmail,
        password: '',
      ),
      (
        name: 'Whitespace only password',
        email: testEmail,
        password: '   ',
      ),
    ];

    for (final input in invalidInputs) {
      test(
        '${input.name} is rejected',
        () async {
          final fixture = AuthFixture();

          final result =
              await fixture.signIn(
            email: input.email,
            password: input.password,
          );

          expectFailure(
            result,
            AuthError.invalidInput,
          );

          expect(fixture.calls, 0);

          expect(
            fixture.readinessChecks,
            0,
          );

          expect(
            fixture.runner.isSigningIn,
            isFalse,
          );
        },
      );
    }

    test(
      'Email is trimmed before authentication',
      () async {
        final fixture = AuthFixture();

        final result =
            await fixture.signIn(
          email: '  Ujian@Example.com  ',
        );

        expectSuccess(result);

        expect(
          fixture.receivedEmail,
          'Ujian@Example.com',
        );

        expect(fixture.calls, 1);
      },
    );

    test(
      'Password is passed without modification',
      () async {
        final fixture = AuthFixture();

        const password = '  Ujian123!  ';

        final result =
            await fixture.signIn(
          password: password,
        );

        expectSuccess(result);

        expect(
          fixture.receivedPassword,
          password,
        );

        expect(fixture.calls, 1);
      },
    );
  });

  group('SupabaseAuthRunner readiness and results', () {
    test(
      'Runner initially has no pending request',
      () {
        final fixture = AuthFixture();

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );

        expect(fixture.calls, 0);

        expect(
          fixture.readinessChecks,
          0,
        );
      },
    );

    test(
      'Unavailable service blocks authentication',
      () async {
        final fixture = AuthFixture()
          ..ready = false;

        final result =
            await fixture.signIn();

        expectFailure(
          result,
          AuthError.serviceUnavailable,
        );

        expect(fixture.calls, 0);

        expect(
          fixture.readinessChecks,
          1,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'Successful authentication returns authenticated',
      () async {
        final fixture = AuthFixture();

        final result =
            await fixture.signIn();

        expectSuccess(result);

        expect(fixture.calls, 1);

        expect(
          fixture.receivedEmail,
          testEmail,
        );

        expect(
          fixture.receivedPassword,
          testPassword,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'Incomplete authentication returns service unavailable',
      () async {
        final fixture = AuthFixture()
          ..authenticationResult = false;

        final result =
            await fixture.signIn();

        expectFailure(
          result,
          AuthError.serviceUnavailable,
        );

        expect(fixture.calls, 1);

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );
  });

  group('SupabaseAuthRunner exception code mapping', () {
    const expectedCodes =
        <String, AuthError>{
      'invalid_credentials':
          AuthError.invalidCredentials,

      'user_not_found':
          AuthError.invalidCredentials,

      'email_not_confirmed':
          AuthError.emailNotConfirmed,

      'user_banned':
          AuthError.accountUnavailable,

      'validation_failed':
          AuthError.invalidInput,

      'bad_json':
          AuthError.invalidInput,

      'over_request_rate_limit':
          AuthError.rateLimited,

      'over_email_send_rate_limit':
          AuthError.rateLimited,

      'request_timeout':
          AuthError.timeout,

      'unexpected_failure':
          AuthError.serviceUnavailable,
    };

    for (final entry
        in expectedCodes.entries) {
      test(
        'Maps ${entry.key} to ${entry.value.name}',
        () {
          final exception = AuthException(
            'Simulated server error',
            code: entry.key,
          );

          final result =
              SupabaseAuthRunner
                  .mapAuthException(
            exception,
          );

          expect(
            result,
            entry.value,
          );
        },
      );
    }
  });

  group('SupabaseAuthRunner HTTP status mapping', () {
    const expectedStatuses =
        <String, AuthError>{
      '429': AuthError.rateLimited,
      '408': AuthError.timeout,
      '504': AuthError.timeout,
      '401': AuthError.invalidCredentials,
      '500': AuthError.serviceUnavailable,
      '503': AuthError.serviceUnavailable,
      '599': AuthError.serviceUnavailable,
    };

    for (final entry
        in expectedStatuses.entries) {
      test(
        'Maps HTTP ${entry.key} to ${entry.value.name}',
        () {
          final exception = AuthException(
            'Simulated HTTP error',
            statusCode: entry.key,
          );

          final result =
              SupabaseAuthRunner
                  .mapAuthException(
            exception,
          );

          expect(
            result,
            entry.value,
          );
        },
      );
    }

    test(
      'Unknown and malformed status codes map safely',
      () {
        const statuses = <String?>[
          null,
          '',
          'invalid',
          '400',
          '403',
          '404',
          '499',
          '600',
        ];

        for (final status in statuses) {
          final exception = AuthException(
            'Simulated unknown error',
            statusCode: status,
            code: 'unknown_error',
          );

          expect(
            SupabaseAuthRunner
                .mapAuthException(
              exception,
            ),
            AuthError.unknown,
          );
        }
      },
    );
  });

  group('SupabaseAuthRunner exception handling', () {
    test(
      'Known auth error takes priority over HTTP status',
      () async {
        final fixture = AuthFixture();

        fixture.customAction = () async {
          throw const AuthException(
            'Internal server details',
            code: 'invalid_credentials',
            statusCode: '500',
          );
        };

        final result =
            await fixture.signIn();

        expectFailure(
          result,
          AuthError.invalidCredentials,
        );

        expect(
          result.errorMessage,
          isNot(
            contains(
              'Internal server details',
            ),
          ),
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'Unknown auth exception returns safe error',
      () async {
        final fixture = AuthFixture();

        fixture.customAction = () async {
          throw const AuthException(
            'Sensitive internal details',
            code: 'unrecognized_error',
          );
        };

        final result =
            await fixture.signIn();

        expectFailure(
          result,
          AuthError.unknown,
        );

        expect(
          result.errorMessage,
          isNot(
            contains(
              'Sensitive internal details',
            ),
          ),
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'Timeout exception maps to timeout error',
      () async {
        final fixture = AuthFixture();

        fixture.customAction = () async {
          throw TimeoutException(
            'Simulated timeout',
          );
        };

        final result =
            await fixture.signIn();

        expectFailure(
          result,
          AuthError.timeout,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'HTTP client exception maps to network error',
      () async {
        final fixture = AuthFixture();

        fixture.customAction = () async {
          throw http.ClientException(
            'Simulated network failure',
          );
        };

        final result =
            await fixture.signIn();

        expectFailure(
          result,
          AuthError.networkError,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'Unexpected exception returns safe unknown error',
      () async {
        final fixture = AuthFixture();

        fixture.customAction = () async {
          throw StateError(
            'Private internal information',
          );
        };

        final result =
            await fixture.signIn();

        expectFailure(
          result,
          AuthError.unknown,
        );

        expect(
          result.errorMessage,
          isNot(
            contains(
              'Private internal information',
            ),
          ),
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );
  });

  group('SupabaseAuthRunner concurrency and retry', () {
    test(
      'Concurrent valid requests invoke authenticator once',
      () async {
        final fixture = AuthFixture();

        final pending = Completer<bool>();

        fixture.customAction =
            () => pending.future;

        final firstRequest =
            fixture.signIn();

        expect(
          fixture.runner.isSigningIn,
          isTrue,
        );

        final secondResult =
            await fixture.signIn();

        final thirdResult =
            await fixture.signIn();

        expect(
          secondResult.isAuthenticating,
          isTrue,
        );

        expect(
          thirdResult.isAuthenticating,
          isTrue,
        );

        expect(fixture.calls, 1);

        expect(
          fixture.readinessChecks,
          1,
        );

        expect(
          fixture.runner.isSigningIn,
          isTrue,
        );

        pending.complete(true);

        final firstResult =
            await firstRequest;

        expectSuccess(firstResult);

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );

        expect(fixture.calls, 1);
      },
    );

    test(
      'Invalid concurrent input does not interrupt active request',
      () async {
        final fixture = AuthFixture();

        final pending = Completer<bool>();

        fixture.customAction =
            () => pending.future;

        final firstRequest =
            fixture.signIn();

        final invalidResult =
            await fixture.signIn(
          email: '',
        );

        expectFailure(
          invalidResult,
          AuthError.invalidInput,
        );

        expect(
          fixture.runner.isSigningIn,
          isTrue,
        );

        expect(fixture.calls, 1);

        pending.complete(true);

        expectSuccess(
          await firstRequest,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'Retry succeeds after incomplete authentication',
      () async {
        final fixture = AuthFixture()
          ..authenticationResult = false;

        final firstResult =
            await fixture.signIn();

        expectFailure(
          firstResult,
          AuthError.serviceUnavailable,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );

        fixture.authenticationResult =
            true;

        final secondResult =
            await fixture.signIn();

        expectSuccess(secondResult);

        expect(fixture.calls, 2);
      },
    );

    test(
      'Retry succeeds after network exception',
      () async {
        final fixture = AuthFixture();

        fixture.customAction = () async {
          throw http.ClientException(
            'Simulated network failure',
          );
        };

        final firstResult =
            await fixture.signIn();

        expectFailure(
          firstResult,
          AuthError.networkError,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );

        fixture.customAction = null;

        final secondResult =
            await fixture.signIn();

        expectSuccess(secondResult);

        expect(fixture.calls, 2);

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );

    test(
      'Authentication can retry when service becomes ready',
      () async {
        final fixture = AuthFixture()
          ..ready = false;

        final firstResult =
            await fixture.signIn();

        expectFailure(
          firstResult,
          AuthError.serviceUnavailable,
        );

        expect(fixture.calls, 0);

        fixture.ready = true;

        final secondResult =
            await fixture.signIn();

        expectSuccess(secondResult);

        expect(fixture.calls, 1);

        expect(
          fixture.readinessChecks,
          2,
        );

        expect(
          fixture.runner.isSigningIn,
          isFalse,
        );
      },
    );
  });
}
