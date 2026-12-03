import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/controllers/auth_controller.dart';
import 'package:upp_one/core/models/auth_result.dart';

const testEmail = 'ujian@example.com';
const testPassword = 'Ujian123!';

class AuthControllerFixture {
  int calls = 0;

  String? receivedEmail;
  String? receivedPassword;

  AuthResult response =
      const AuthResult.authenticated();

  Future<AuthResult> Function()?
      customAction;

  late final AuthController controller =
      AuthController(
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

      return response;
    },
  );

  Future<void> signIn({
    String email = testEmail,
    String password = testPassword,
  }) {
    return controller.signIn(
      email: email,
      password: password,
    );
  }
}

void expectIdle(
  AuthController controller,
) {
  expect(
    controller.result.status,
    AuthStatus.idle,
  );

  expect(controller.isIdle, isTrue);

  expect(
    controller.isAuthenticating,
    isFalse,
  );

  expect(
    controller.isAuthenticated,
    isFalse,
  );

  expect(controller.hasError, isFalse);
  expect(controller.errorMessage, isEmpty);
  expect(controller.canSubmit, isTrue);
}

void expectAuthenticated(
  AuthController controller,
) {
  expect(
    controller.result.status,
    AuthStatus.authenticated,
  );

  expect(
    controller.result.error,
    AuthError.none,
  );

  expect(controller.isIdle, isFalse);

  expect(
    controller.isAuthenticating,
    isFalse,
  );

  expect(
    controller.isAuthenticated,
    isTrue,
  );

  expect(controller.hasError, isFalse);
  expect(controller.errorMessage, isEmpty);
  expect(controller.canSubmit, isFalse);
}

void expectFailed(
  AuthController controller,
  AuthError error,
) {
  expect(
    controller.result.status,
    AuthStatus.failed,
  );

  expect(
    controller.result.error,
    error,
  );

  expect(controller.isIdle, isFalse);

  expect(
    controller.isAuthenticating,
    isFalse,
  );

  expect(
    controller.isAuthenticated,
    isFalse,
  );

  expect(controller.hasError, isTrue);
  expect(controller.errorMessage, isNotEmpty);
  expect(controller.canSubmit, isTrue);
}

void main() {
  group('AuthController initial state', () {
    test(
      'Controller starts in idle state',
      () {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        expectIdle(
          fixture.controller,
        );
      },
    );

    test(
      'Initial attempt count is zero',
      () {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        expect(
          fixture.controller.attemptCount,
          0,
        );

        expect(fixture.calls, 0);
      },
    );

    test(
      'Default constructor supports idle state',
      () {
        final controller =
            AuthController();

        addTearDown(
          controller.dispose,
        );

        expectIdle(controller);

        expect(
          controller.attemptCount,
          0,
        );
      },
    );

    test(
      'Initial result contains no error',
      () {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        expect(
          fixture.controller.result.error,
          AuthError.none,
        );

        expect(
          fixture.controller.errorMessage,
          isEmpty,
        );

        expect(fixture.calls, 0);
      },
    );
  });

  group('AuthController successful authentication', () {
    test(
      'Successful sign in changes state to authenticated',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        await fixture.signIn();

        expectAuthenticated(
          fixture.controller,
        );

        expect(fixture.calls, 1);

        expect(
          fixture.controller.attemptCount,
          1,
        );
      },
    );

    test(
      'Pending request changes state to authenticating',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        final pending =
            Completer<AuthResult>();

        fixture.customAction =
            () => pending.future;

        final request = fixture.signIn();

        expect(
          fixture.controller.isAuthenticating,
          isTrue,
        );

        expect(
          fixture.controller.canSubmit,
          isFalse,
        );

        expect(
          fixture.controller.isAuthenticated,
          isFalse,
        );

        expect(
          fixture.controller.attemptCount,
          1,
        );

        pending.complete(
          const AuthResult.authenticated(),
        );

        await request;

        expectAuthenticated(
          fixture.controller,
        );
      },
    );

    test(
      'Controller forwards email and password unchanged',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        const email =
            '  Ujian@Example.com  ';

        const password =
            '  Ujian123!  ';

        await fixture.signIn(
          email: email,
          password: password,
        );

        expect(
          fixture.receivedEmail,
          email,
        );

        expect(
          fixture.receivedPassword,
          password,
        );

        expectAuthenticated(
          fixture.controller,
        );
      },
    );

    test(
      'Authenticated state blocks further sign in',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        await fixture.signIn();

        await fixture.signIn(
          email: 'kedua@example.com',
        );

        expect(fixture.calls, 1);

        expect(
          fixture.controller.attemptCount,
          1,
        );

        expectAuthenticated(
          fixture.controller,
        );
      },
    );

    test(
      'Successful response is preserved as controller result',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        const response =
            AuthResult.authenticated();

        fixture.response = response;

        await fixture.signIn();

        expect(
          fixture.controller.result,
          same(response),
        );

        expectAuthenticated(
          fixture.controller,
        );
      },
    );
  });

  group('AuthController failures and exceptions', () {
    test(
      'Failed authentication preserves invalid credentials error',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.failed(
          error: AuthError.invalidCredentials,
        );

        await fixture.signIn();

        expectFailed(
          fixture.controller,
          AuthError.invalidCredentials,
        );

        expect(
          fixture.controller.errorMessage,
          'Alamat e-mel atau kata laluan '
          'tidak tepat. Sila cuba semula.',
        );
      },
    );

    test(
      'All failed authentication responses are preserved',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        final errors = AuthError.values
            .where(
              (error) =>
                  error != AuthError.none,
            )
            .toList();

        for (final error in errors) {
          final response =
              AuthResult.failed(
            error: error,
          );

          fixture.response = response;

          await fixture.signIn();

          expectFailed(
            fixture.controller,
            error,
          );

          expect(
            fixture.controller.result,
            same(response),
          );
        }

        expect(
          fixture.calls,
          errors.length,
        );

        expect(
          fixture.controller.attemptCount,
          errors.length,
        );
      },
    );

    test(
      'Unexpected idle response becomes service unavailable',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.idle();

        await fixture.signIn();

        expectFailed(
          fixture.controller,
          AuthError.serviceUnavailable,
        );
      },
    );

    test(
      'Unexpected authenticating response becomes service unavailable',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.authenticating();

        await fixture.signIn();

        expectFailed(
          fixture.controller,
          AuthError.serviceUnavailable,
        );
      },
    );

    test(
      'Authenticator exception becomes unknown error',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.customAction = () async {
          throw StateError(
            'Sensitive internal details',
          );
        };

        await fixture.signIn();

        expectFailed(
          fixture.controller,
          AuthError.unknown,
        );

        expect(
          fixture.controller.errorMessage,
          isNot(
            contains(
              'Sensitive internal details',
            ),
          ),
        );
      },
    );

    test(
      'Synchronous authenticator exception is handled safely',
      () async {
        final controller =
            AuthController(
          authenticator: ({
            required String email,
            required String password,
          }) {
            throw StateError(
              'Simulated synchronous failure',
            );
          },
        );

        addTearDown(
          controller.dispose,
        );

        await controller.signIn(
          email: testEmail,
          password: testPassword,
        );

        expectFailed(
          controller,
          AuthError.unknown,
        );

        expect(
          controller.attemptCount,
          1,
        );
      },
    );
  });

  group('AuthController concurrency and retry', () {
    test(
      'Concurrent requests invoke authenticator only once',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        final pending =
            Completer<AuthResult>();

        fixture.customAction =
            () => pending.future;

        final request =
            fixture.signIn();

        await fixture.signIn();
        await fixture.signIn();

        expect(fixture.calls, 1);

        expect(
          fixture.controller.attemptCount,
          1,
        );

        expect(
          fixture.controller.isAuthenticating,
          isTrue,
        );

        pending.complete(
          const AuthResult.authenticated(),
        );

        await request;

        expectAuthenticated(
          fixture.controller,
        );
      },
    );

    test(
      'Failed authentication allows retry',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.failed(
          error: AuthError.networkError,
        );

        await fixture.signIn();

        expectFailed(
          fixture.controller,
          AuthError.networkError,
        );

        fixture.response =
            const AuthResult.authenticated();

        await fixture.signIn();

        expectAuthenticated(
          fixture.controller,
        );

        expect(fixture.calls, 2);

        expect(
          fixture.controller.attemptCount,
          2,
        );
      },
    );

    test(
      'Exception does not prevent a later retry',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.customAction = () async {
          throw StateError(
            'Simulated failure',
          );
        };

        await fixture.signIn();

        expectFailed(
          fixture.controller,
          AuthError.unknown,
        );

        fixture.customAction = null;

        await fixture.signIn();

        expectAuthenticated(
          fixture.controller,
        );

        expect(fixture.calls, 2);
      },
    );

    test(
      'Repeated failures preserve correct attempt count',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.failed(
          error: AuthError.invalidCredentials,
        );

        for (int i = 1; i <= 3; i++) {
          await fixture.signIn();

          expect(
            fixture.controller.attemptCount,
            i,
          );

          expectFailed(
            fixture.controller,
            AuthError.invalidCredentials,
          );
        }

        expect(fixture.calls, 3);
      },
    );

    test(
      'Retry uses the latest submitted credentials',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.failed(
          error: AuthError.invalidCredentials,
        );

        await fixture.signIn();

        fixture.response =
            const AuthResult.authenticated();

        await fixture.signIn(
          email: 'kedua@example.com',
          password: 'Ujian456!',
        );

        expect(
          fixture.receivedEmail,
          'kedua@example.com',
        );

        expect(
          fixture.receivedPassword,
          'Ujian456!',
        );

        expect(fixture.calls, 2);

        expectAuthenticated(
          fixture.controller,
        );
      },
    );
  });

  group('AuthController clear error', () {
    test(
      'Clear error returns failed state to idle',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.failed(
          error: AuthError.invalidCredentials,
        );

        await fixture.signIn();

        fixture.controller.clearError();

        expectIdle(
          fixture.controller,
        );

        expect(
          fixture.controller.attemptCount,
          1,
        );
      },
    );

    test(
      'Clear error does nothing in idle state',
      () {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        int notifications = 0;

        fixture.controller.addListener(() {
          notifications++;
        });

        fixture.controller.clearError();

        expectIdle(
          fixture.controller,
        );

        expect(notifications, 0);
      },
    );

    test(
      'Clear error does not reset authenticated state',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        await fixture.signIn();

        int notifications = 0;

        fixture.controller.addListener(() {
          notifications++;
        });

        fixture.controller.clearError();

        expectAuthenticated(
          fixture.controller,
        );

        expect(notifications, 0);
      },
    );

    test(
      'Clear error cannot interrupt active request',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        final pending =
            Completer<AuthResult>();

        fixture.customAction =
            () => pending.future;

        final request =
            fixture.signIn();

        fixture.controller.clearError();

        expect(
          fixture.controller.isAuthenticating,
          isTrue,
        );

        expect(
          fixture.controller.canSubmit,
          isFalse,
        );

        pending.complete(
          const AuthResult.failed(
            error: AuthError.timeout,
          ),
        );

        await request;

        expectFailed(
          fixture.controller,
          AuthError.timeout,
        );
      },
    );

    test(
      'Clear error notifies listeners exactly once',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        fixture.response =
            const AuthResult.failed(
          error: AuthError.networkError,
        );

        await fixture.signIn();

        int notifications = 0;

        fixture.controller.addListener(() {
          notifications++;
        });

        fixture.controller.clearError();
        fixture.controller.clearError();

        expectIdle(
          fixture.controller,
        );

        expect(notifications, 1);
      },
    );
  });

  group('AuthController notifications and lifecycle', () {
    test(
      'Successful request notifies authenticating then authenticated',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        final states = <AuthStatus>[];

        final submitStates = <bool>[];

        fixture.controller.addListener(() {
          states.add(
            fixture.controller.result.status,
          );

          submitStates.add(
            fixture.controller.canSubmit,
          );
        });

        await fixture.signIn();

        expect(
          states,
          [
            AuthStatus.authenticating,
            AuthStatus.authenticated,
          ],
        );

        expect(
          submitStates,
          [false, false],
        );
      },
    );

    test(
      'Failed request notifies authenticating then failed',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        final states = <AuthStatus>[];

        final submitStates = <bool>[];

        fixture.controller.addListener(() {
          states.add(
            fixture.controller.result.status,
          );

          submitStates.add(
            fixture.controller.canSubmit,
          );
        });

        fixture.response =
            const AuthResult.failed(
          error: AuthError.networkError,
        );

        await fixture.signIn();

        expect(
          states,
          [
            AuthStatus.authenticating,
            AuthStatus.failed,
          ],
        );

        expect(
          submitStates,
          [false, true],
        );
      },
    );

    test(
      'Removed listener receives no notifications',
      () async {
        final fixture =
            AuthControllerFixture();

        addTearDown(
          fixture.controller.dispose,
        );

        int notifications = 0;

        void listener() {
          notifications++;
        }

        fixture.controller.addListener(
          listener,
        );

        fixture.controller.removeListener(
          listener,
        );

        await fixture.signIn();

        expect(notifications, 0);

        expectAuthenticated(
          fixture.controller,
        );
      },
    );

    test(
      'Disposed controller blocks new requests and clear error',
      () async {
        final fixture =
            AuthControllerFixture();

        fixture.response =
            const AuthResult.failed(
          error: AuthError.networkError,
        );

        await fixture.signIn();

        int notifications = 0;

        fixture.controller.addListener(() {
          notifications++;
        });

        fixture.controller.dispose();

        await fixture.signIn();

        fixture.controller.clearError();

        expect(
          fixture.controller.canSubmit,
          isFalse,
        );

        expect(
          fixture.controller.hasError,
          isTrue,
        );

        expect(fixture.calls, 1);

        expect(
          fixture.controller.attemptCount,
          1,
        );

        expect(notifications, 0);
      },
    );

    test(
      'Disposal during request prevents late state notification',
      () async {
        final fixture =
            AuthControllerFixture();

        final pending =
            Completer<AuthResult>();

        fixture.customAction =
            () => pending.future;

        final states = <AuthStatus>[];

        fixture.controller.addListener(() {
          states.add(
            fixture.controller.result.status,
          );
        });

        final request =
            fixture.signIn();

        expect(
          states,
          [AuthStatus.authenticating],
        );

        fixture.controller.dispose();

        pending.complete(
          const AuthResult.authenticated(),
        );

        await request;

        expect(
          states,
          [AuthStatus.authenticating],
        );

        expect(
          fixture.controller.isAuthenticated,
          isFalse,
        );

        expect(
          fixture.controller.canSubmit,
          isFalse,
        );

        await fixture.signIn();

        expect(fixture.calls, 1);

        expect(
          fixture.controller.attemptCount,
          1,
        );
      },
    );
  });
}
