import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/services/recovery_url_cleanup.dart';

const baseUrl =
    'https://sebutpro-my.github.io/upp-one/';

const testToken =
    'test_recovery_token_1234567890';

Uri recoveryUri() {
  return Uri.parse(
    '$baseUrl?recovery=true'
    '&recovery_token=$testToken',
  );
}

void main() {
  test('Normal URL does not require cleanup', () {
    int calls = 0;

    RecoveryUrlCleanup.clean(
      startupUri: Uri.parse(baseUrl),
      restrictionPersisted: false,
      replaceAction: (_) {
        calls++;
      },
    );

    expect(calls, 0);

    expect(
      RecoveryUrlCleanup.requiresCleanup(
        Uri.parse(baseUrl),
      ),
      isFalse,
    );
  });

  test('Recovery URL requires cleanup', () {
    expect(
      RecoveryUrlCleanup.requiresCleanup(
        recoveryUri(),
      ),
      isTrue,
    );
  });

  test('Cleanup requires persisted restriction', () {
    int calls = 0;

    expect(
      () => RecoveryUrlCleanup.clean(
        startupUri: recoveryUri(),
        restrictionPersisted: false,
        replaceAction: (_) {
          calls++;
        },
      ),
      throwsStateError,
    );

    expect(calls, 0);
  });

  test('Cleanup removes recovery parameters', () {
    String? replacedPath;

    int calls = 0;

    RecoveryUrlCleanup.clean(
      startupUri: recoveryUri(),
      restrictionPersisted: true,
      replaceAction: (path) {
        calls++;
        replacedPath = path;
      },
    );

    expect(calls, 1);
    expect(replacedPath, '/upp-one/');

    expect(
      replacedPath,
      isNot(contains(testToken)),
    );
  });

  test('Legacy authentication fragments are removed', () {
    String? replacedPath;

    RecoveryUrlCleanup.clean(
      startupUri: Uri.parse(
        '$baseUrl#access_token=example'
        '&type=recovery',
      ),
      restrictionPersisted: true,
      replaceAction: (path) {
        replacedPath = path;
      },
    );

    expect(
      replacedPath,
      '/upp-one/',
    );
  });

  test('Authentication error parameters are removed', () {
    String? replacedPath;

    RecoveryUrlCleanup.clean(
      startupUri: Uri.parse(
        '$baseUrl?error_code=otp_expired',
      ),
      restrictionPersisted: true,
      replaceAction: (path) {
        replacedPath = path;
      },
    );

    expect(
      replacedPath,
      '/upp-one/',
    );
  });

  test('Unexpected origins cannot replace URL', () {
    int calls = 0;

    for (final url in [
      'https://example.com/upp-one/',
      'http://sebutpro-my.github.io/upp-one/',
      'https://sebutpro-my.github.io:8080/upp-one/',
      'https://sebutpro-my.github.io/other/',
    ]) {
      expect(
        () => RecoveryUrlCleanup.clean(
          startupUri: Uri.parse(
            '$url?recovery=true',
          ),
          restrictionPersisted: true,
          replaceAction: (_) {
            calls++;
          },
        ),
        throwsStateError,
      );
    }

    expect(calls, 0);
  });

  test('Browser cleanup failure is not silently ignored', () {
    expect(
      () => RecoveryUrlCleanup.clean(
        startupUri: recoveryUri(),
        restrictionPersisted: true,
        replaceAction: (_) {
          throw StateError(
            'Browser cleanup failed.',
          );
        },
      ),
      throwsStateError,
    );
  });
}
