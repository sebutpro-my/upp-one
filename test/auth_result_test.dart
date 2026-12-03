import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/auth_result.dart';

const expectedErrorMessages = <AuthError, String>{
  AuthError.none: '',

  AuthError.invalidInput:
      'Sila semak alamat e-mel '
      'dan kata laluan anda.',

  AuthError.invalidCredentials:
      'Alamat e-mel atau kata laluan '
      'tidak tepat. Sila cuba semula.',

  AuthError.emailNotConfirmed:
      'Akaun anda belum dapat '
      'disahkan. Sila hubungi '
      'pentadbir sistem.',

  AuthError.accountUnavailable:
      'Akaun tidak dapat digunakan. '
      'Sila hubungi pentadbir sistem.',

  AuthError.serviceUnavailable:
      'Perkhidmatan Log Masuk '
      'belum bersedia. '
      'Sila cuba semula kemudian.',

  AuthError.rateLimited:
      'Terlalu banyak percubaan '
      'Log Masuk. Sila tunggu '
      'sebelum mencuba semula.',

  AuthError.timeout:
      'Proses Log Masuk mengambil '
      'masa terlalu lama. '
      'Sila cuba semula.',

  AuthError.networkError:
      'Sambungan ke pelayan gagal. '
      'Sila semak sambungan internet anda.',

  AuthError.unknown:
      'Ralat Log Masuk tidak dijangka '
      'berlaku. Sila cuba semula.',
};

void main() {
  group('AuthResult constructors', () {
    test(
      'Idle constructor has correct status and error',
      () {
        const result = AuthResult.idle();

        expect(
          result.status,
          AuthStatus.idle,
        );

        expect(
          result.error,
          AuthError.none,
        );

        expect(
          result.errorMessage,
          isEmpty,
        );
      },
    );

    test(
      'Authenticating constructor has correct status and error',
      () {
        const result =
            AuthResult.authenticating();

        expect(
          result.status,
          AuthStatus.authenticating,
        );

        expect(
          result.error,
          AuthError.none,
        );

        expect(
          result.errorMessage,
          isEmpty,
        );
      },
    );

    test(
      'Authenticated constructor has correct status and error',
      () {
        const result =
            AuthResult.authenticated();

        expect(
          result.status,
          AuthStatus.authenticated,
        );

        expect(
          result.error,
          AuthError.none,
        );

        expect(
          result.errorMessage,
          isEmpty,
        );
      },
    );

    test(
      'Failed constructor preserves supplied error',
      () {
        for (final error in AuthError.values) {
          if (error == AuthError.none) {
            continue;
          }

          final result = AuthResult.failed(
            error: error,
          );

          expect(
            result.status,
            AuthStatus.failed,
          );

          expect(
            result.error,
            error,
          );
        }
      },
    );
  });

  group('AuthResult state getters', () {
    test(
      'Idle state activates only isIdle',
      () {
        const result = AuthResult.idle();

        expect(result.isIdle, isTrue);
        expect(
          result.isAuthenticating,
          isFalse,
        );
        expect(
          result.isAuthenticated,
          isFalse,
        );
        expect(result.hasError, isFalse);
      },
    );

    test(
      'Authenticating state activates only isAuthenticating',
      () {
        const result =
            AuthResult.authenticating();

        expect(result.isIdle, isFalse);
        expect(
          result.isAuthenticating,
          isTrue,
        );
        expect(
          result.isAuthenticated,
          isFalse,
        );
        expect(result.hasError, isFalse);
      },
    );

    test(
      'Authenticated state activates only isAuthenticated',
      () {
        const result =
            AuthResult.authenticated();

        expect(result.isIdle, isFalse);
        expect(
          result.isAuthenticating,
          isFalse,
        );
        expect(
          result.isAuthenticated,
          isTrue,
        );
        expect(result.hasError, isFalse);
      },
    );

    test(
      'Failed state activates only hasError',
      () {
        for (final error in AuthError.values) {
          if (error == AuthError.none) {
            continue;
          }

          final result = AuthResult.failed(
            error: error,
          );

          expect(result.isIdle, isFalse);

          expect(
            result.isAuthenticating,
            isFalse,
          );

          expect(
            result.isAuthenticated,
            isFalse,
          );

          expect(result.hasError, isTrue);
        }
      },
    );
  });

  group('AuthResult error messages', () {
    for (final entry
        in expectedErrorMessages.entries) {
      test(
        'Returns correct message for ${entry.key.name}',
        () {
          final AuthResult result;

          if (entry.key == AuthError.none) {
            result = const AuthResult.idle();
          } else {
            result = AuthResult.failed(
              error: entry.key,
            );
          }

          expect(
            result.errorMessage,
            entry.value,
          );

          if (entry.key == AuthError.none) {
            expect(
              result.errorMessage,
              isEmpty,
            );

            expect(
              result.hasError,
              isFalse,
            );
          } else {
            expect(
              result.errorMessage,
              isNotEmpty,
            );

            expect(
              result.hasError,
              isTrue,
            );
          }
        },
      );
    }
  });

  group('AuthResult consistency protection', () {
    test(
      'Failed constructor rejects AuthError.none in debug mode',
      () {
        AuthResult createFailedResult(
          AuthError error,
        ) {
          return AuthResult.failed(
            error: error,
          );
        }

        expect(
          () => createFailedResult(
            AuthError.none,
          ),
          throwsAssertionError,
        );
      },
    );

    test(
      'All status and error enum values are covered',
      () {
        expect(
          AuthStatus.values,
          unorderedEquals([
            AuthStatus.idle,
            AuthStatus.authenticating,
            AuthStatus.authenticated,
            AuthStatus.failed,
          ]),
        );

        expect(
          expectedErrorMessages.keys,
          unorderedEquals(
            AuthError.values,
          ),
        );

        expect(
          AuthStatus.values.length,
          4,
        );

        expect(
          AuthError.values.length,
          10,
        );
      },
    );
  });
}
