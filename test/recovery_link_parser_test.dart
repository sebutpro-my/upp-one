import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/services/recovery_link_parser.dart';
import 'package:upp_one/core/services/recovery_session_guard.dart';

const baseUrl =
    'https://sebutpro-my.github.io/upp-one/';

const testToken =
    'test_recovery_token_1234567890';

RecoveryLinkResult parse(String url) {
  return RecoveryLinkParser.parse(
    Uri.parse(url),
  );
}

void main() {
  test('Normal URL has no recovery parameters', () {
    final result = parse(baseUrl);

    expect(
      result.status,
      RecoveryLinkStatus.absent,
    );

    expect(
      result.requiresRestriction,
      isFalse,
    );

    expect(result.canVerify, isFalse);
    expect(result.tokenHash, isNull);
  });

  test('Official recovery link has valid format', () {
    final result = parse(
      '$baseUrl?recovery=true'
      '&recovery_token=$testToken',
    );

    expect(
      result.status,
      RecoveryLinkStatus.validFormat,
    );

    expect(
      result.requiresRestriction,
      isTrue,
    );

    expect(result.canVerify, isTrue);
    expect(result.tokenHash, testToken);
  });

  test('Recovery flag without token is invalid', () {
    final result = parse(
      '$baseUrl?recovery=true',
    );

    expect(
      result.status,
      RecoveryLinkStatus.invalid,
    );

    expect(
      result.requiresRestriction,
      isTrue,
    );

    expect(result.canVerify, isFalse);
  });

  test('Token without recovery flag is invalid', () {
    final result = parse(
      '$baseUrl?recovery_token=$testToken',
    );

    expect(
      result.status,
      RecoveryLinkStatus.invalid,
    );

    expect(result.canVerify, isFalse);
  });

  test('Incorrect recovery flag is rejected', () {
    final result = parse(
      '$baseUrl?recovery=false'
      '&recovery_token=$testToken',
    );

    expect(
      result.status,
      RecoveryLinkStatus.invalid,
    );
  });

  test('Invalid token format is rejected', () {
    for (final token in [
      '',
      'short',
      'invalid token with spaces',
      'invalid.token.characters',
      List.filled(513, 'a').join(),
    ]) {
      final result = parse(
        '$baseUrl?recovery=true'
        '&recovery_token='
        '${Uri.encodeQueryComponent(token)}',
      );

      expect(
        result.status,
        RecoveryLinkStatus.invalid,
      );

      expect(result.canVerify, isFalse);
      expect(result.tokenHash, isNull);
    }
  });

  test('Duplicate recovery flag is rejected', () {
    final result = parse(
      '$baseUrl?recovery=true'
      '&recovery=false'
      '&recovery_token=$testToken',
    );

    expect(
      result.status,
      RecoveryLinkStatus.invalid,
    );
  });

  test('Duplicate recovery token is rejected', () {
    final result = parse(
      '$baseUrl?recovery=true'
      '&recovery_token=$testToken'
      '&recovery_token=$testToken',
    );

    expect(
      result.status,
      RecoveryLinkStatus.invalid,
    );
  });

  test('Unexpected host is rejected', () {
    final result = parse(
      'https://example.com/upp-one/'
      '?recovery=true'
      '&recovery_token=$testToken',
    );

    expect(
      result.status,
      RecoveryLinkStatus.invalid,
    );
  });

  test('Incorrect scheme path or port is rejected', () {
    for (final url in [
      'http://sebutpro-my.github.io/upp-one/',
      'https://sebutpro-my.github.io/other/',
      'https://sebutpro-my.github.io:8080/upp-one/',
      'https://example@sebutpro-my.github.io/upp-one/',
    ]) {
      final result = parse(
        '$url?recovery=true'
        '&recovery_token=$testToken',
      );

      expect(
        result.status,
        RecoveryLinkStatus.invalid,
      );
    }
  });

  test('Unexpected parameters and fragments are rejected', () {
    for (final suffix in [
      '&code=example',
      '&access_token=example',
      '&redirect=https://example.com',
      '#unexpected',
    ]) {
      final result = parse(
        '$baseUrl?recovery=true'
        '&recovery_token=$testToken'
        '$suffix',
      );

      expect(
        result.status,
        RecoveryLinkStatus.invalid,
      );
    }
  });

  test('Recovery token alone triggers guard restriction', () {
    final guard = RecoverySessionGuard();

    guard.inspectStartupUri(
      Uri.parse(
        '$baseUrl?recovery_token=$testToken',
      ),
    );

    expect(
      guard.blocksNormalAccess,
      isTrue,
    );

    expect(
      guard.allowsPasswordUpdate(
        currentSessionId: 'test-session',
        sessionIsValid: true,
      ),
      isFalse,
    );
  });
}
