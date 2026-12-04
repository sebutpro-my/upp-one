import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/services/supabase_session_identity_service.dart';

const userId = 'test-user-id';

const sessionA =
    '11111111-2222-4333-8444-555555555555';

const sessionB =
    'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee';

String encodePart(Object value) {
  return base64Url
      .encode(
        utf8.encode(
          jsonEncode(value),
        ),
      )
      .replaceAll('=', '');
}

String createToken(Object payload) {
  final header = encodePart({
    'alg': 'HS256',
    'typ': 'JWT',
  });

  final body = encodePart(payload);

  return '$header.$body.test-signature';
}

String? extract(
  String token, {
  String expectedUser = userId,
}) {
  return SupabaseSessionIdentityService
      .extractSessionId(
    accessToken: token,
    expectedUserId: expectedUser,
  );
}

void main() {
  test(
    'Valid session identifier is extracted',
    () {
      final token = createToken({
        'sub': userId,
        'session_id': sessionA,
        'exp': 1800000000,
      });

      expect(
        extract(token),
        sessionA,
      );
    },
  );

  test(
    'Refreshed token preserves session identity',
    () {
      final firstToken = createToken({
        'sub': userId,
        'session_id': sessionA,
        'exp': 1800000000,
        'iat': 1799996400,
      });

      final refreshedToken = createToken({
        'sub': userId,
        'session_id': sessionA,
        'exp': 1800003600,
        'iat': 1800000000,
      });

      expect(
        firstToken,
        isNot(refreshedToken),
      );

      expect(
        extract(firstToken),
        sessionA,
      );

      expect(
        extract(refreshedToken),
        sessionA,
      );
    },
  );

  test(
    'Different login sessions have different identifiers',
    () {
      final firstToken = createToken({
        'sub': userId,
        'session_id': sessionA,
      });

      final secondToken = createToken({
        'sub': userId,
        'session_id': sessionB,
      });

      expect(
        extract(firstToken),
        sessionA,
      );

      expect(
        extract(secondToken),
        sessionB,
      );

      expect(
        extract(firstToken),
        isNot(extract(secondToken)),
      );
    },
  );

  test(
    'Uppercase UUID is normalized consistently',
    () {
      final token = createToken({
        'sub': userId,
        'session_id': sessionB.toUpperCase(),
      });

      expect(
        extract(token),
        sessionB,
      );
    },
  );

  test(
    'Empty token or expected user is rejected',
    () {
      expect(extract(''), isNull);

      expect(extract('   '), isNull);

      final token = createToken({
        'sub': userId,
        'session_id': sessionA,
      });

      expect(
        extract(
          token,
          expectedUser: '',
        ),
        isNull,
      );
    },
  );

  test(
    'Malformed token structure is rejected',
    () {
      for (final token in [
        'invalid-token',
        'header.payload',
        'header.payload.signature.extra',
        'header..signature',
        '.payload.signature',
        'header.payload.',
      ]) {
        expect(
          extract(token),
          isNull,
        );
      }
    },
  );

  test(
    'Invalid encoded payload is rejected',
    () {
      expect(
        extract('header.%%%.signature'),
        isNull,
      );

      final invalidJson = base64Url
          .encode(
            utf8.encode('not valid json'),
          )
          .replaceAll('=', '');

      expect(
        extract(
          'header.$invalidJson.signature',
        ),
        isNull,
      );

      expect(
        extract(
          createToken(['invalid payload']),
        ),
        isNull,
      );
    },
  );

  test(
    'Missing session identifier is rejected',
    () {
      final token = createToken({
        'sub': userId,
      });

      expect(
        extract(token),
        isNull,
      );
    },
  );

  test(
    'Invalid session identifier is rejected',
    () {
      for (final invalidId in [
        null,
        '',
        123,
        'invalid-session',
        'session/invalid',
        '   $sessionA',
        '$sessionA-extra',
      ]) {
        final token = createToken({
          'sub': userId,
          'session_id': invalidId,
        });

        expect(
          extract(token),
          isNull,
        );
      }
    },
  );

  test(
    'Missing or mismatched user identity is rejected',
    () {
      final missingSubject = createToken({
        'session_id': sessionA,
      });

      final wrongSubject = createToken({
        'sub': 'different-user',
        'session_id': sessionA,
      });

      final invalidSubject = createToken({
        'sub': 123,
        'session_id': sessionA,
      });

      expect(
        extract(missingSubject),
        isNull,
      );

      expect(
        extract(wrongSubject),
        isNull,
      );

      expect(
        extract(invalidSubject),
        isNull,
      );
    },
  );
}
