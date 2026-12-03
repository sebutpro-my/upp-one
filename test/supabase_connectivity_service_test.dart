import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:upp_one/core/services/supabase_connectivity_service.dart';

const testProjectUrl =
    'https://example.supabase.co';

const testPublishableKey =
    'sb_publishable_test_key';

Future<SupabaseConnectivityResult> checkResponse(
  int statusCode,
) async {
  final client = MockClient(
    (request) async {
      return http.Response(
        '{"message":"Simulated response"}',
        statusCode,
      );
    },
  );

  try {
    return await SupabaseConnectivityService.check(
      client: client,
      projectUrl: testProjectUrl,
      publishableKey: testPublishableKey,
    );
  } finally {
    client.close();
  }
}

void main() {
  group('Connectivity service configuration', () {
    test('default timeout is ten seconds', () {
      expect(
        SupabaseConnectivityService.defaultTimeout,
        const Duration(seconds: 10),
      );
    });

    test('health endpoint path is correct', () {
      expect(
        SupabaseConnectivityService.healthPath,
        '/auth/v1/health',
      );
    });

    test('missing project URL blocks request', () async {
      int calls = 0;

      final client = MockClient(
        (request) async {
          calls++;
          return http.Response('{}', 200);
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: '',
        publishableKey: testPublishableKey,
      );

      expect(
        result.status,
        SupabaseConnectivityStatus
            .invalidConfiguration,
      );

      expect(result.isConnected, isFalse);
      expect(result.statusCode, isNull);
      expect(calls, 0);
    });

    test('missing publishable key blocks request', () async {
      int calls = 0;

      final client = MockClient(
        (request) async {
          calls++;
          return http.Response('{}', 200);
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: '',
      );

      expect(
        result.status,
        SupabaseConnectivityStatus
            .invalidConfiguration,
      );

      expect(calls, 0);
    });

    test('non HTTPS project URL is rejected', () async {
      int calls = 0;

      final client = MockClient(
        (request) async {
          calls++;
          return http.Response('{}', 200);
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl:
            'http://example.supabase.co',
        publishableKey: testPublishableKey,
      );

      expect(
        result.status,
        SupabaseConnectivityStatus
            .invalidConfiguration,
      );

      expect(calls, 0);
    });

    test('secret key is rejected', () async {
      int calls = 0;

      final client = MockClient(
        (request) async {
          calls++;
          return http.Response('{}', 200);
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: 'sb_secret_test_key',
      );

      expect(
        result.status,
        SupabaseConnectivityStatus
            .invalidConfiguration,
      );

      expect(calls, 0);
    });
  });

  group('Connectivity service HTTP request', () {
    test('sends GET to correct health endpoint', () async {
      final client = MockClient(
        (request) async {
          expect(request.method, 'GET');

          expect(
            request.url.toString(),
            '$testProjectUrl/auth/v1/health',
          );

          return http.Response('{}', 200);
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
      );

      expect(result.isConnected, isTrue);
    });

    test('sends required HTTP headers', () async {
      final client = MockClient(
        (request) async {
          expect(
            request.headers['apikey'],
            testPublishableKey,
          );

          expect(
            request.headers['accept'],
            'application/json',
          );

          expect(
            request.headers['cache-control'],
            'no-cache',
          );

          return http.Response('{}', 200);
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
      );

      expect(result.isConnected, isTrue);
    });

    test('publishable key is not included in URL', () async {
      final client = MockClient(
        (request) async {
          expect(
            request.url.toString(),
            isNot(contains(testPublishableKey)),
          );

          expect(request.url.hasQuery, isFalse);

          return http.Response('{}', 200);
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
      );

      expect(result.isConnected, isTrue);
    });
  });

  group('Connectivity service HTTP responses', () {
    test('HTTP 200 returns connected', () async {
      final result = await checkResponse(200);

      expect(
        result.status,
        SupabaseConnectivityStatus.connected,
      );

      expect(result.statusCode, 200);
      expect(result.isConnected, isTrue);
      expect(result.hasError, isFalse);
    });

    test('HTTP 401 returns unauthorized', () async {
      final result = await checkResponse(401);

      expect(
        result.status,
        SupabaseConnectivityStatus.unauthorized,
      );

      expect(result.statusCode, 401);
      expect(result.hasError, isTrue);
    });

    test('HTTP 403 returns unauthorized', () async {
      final result = await checkResponse(403);

      expect(
        result.status,
        SupabaseConnectivityStatus.unauthorized,
      );

      expect(result.statusCode, 403);
    });

    test('HTTP 500 returns server error', () async {
      final result = await checkResponse(500);

      expect(
        result.status,
        SupabaseConnectivityStatus.serverError,
      );

      expect(result.statusCode, 500);
    });

    test('HTTP 503 returns server error', () async {
      final result = await checkResponse(503);

      expect(
        result.status,
        SupabaseConnectivityStatus.serverError,
      );

      expect(result.statusCode, 503);
    });

    test('HTTP 599 returns server error', () async {
      final result = await checkResponse(599);

      expect(
        result.status,
        SupabaseConnectivityStatus.serverError,
      );

      expect(result.statusCode, 599);
    });

    test('HTTP 404 returns unexpected response', () async {
      final result = await checkResponse(404);

      expect(
        result.status,
        SupabaseConnectivityStatus
            .unexpectedResponse,
      );

      expect(result.statusCode, 404);
    });

    test('HTTP 429 returns unexpected response', () async {
      final result = await checkResponse(429);

      expect(
        result.status,
        SupabaseConnectivityStatus
            .unexpectedResponse,
      );

      expect(result.statusCode, 429);
    });

    test('HTTP 204 is not treated as connected', () async {
      final result = await checkResponse(204);

      expect(
        result.status,
        SupabaseConnectivityStatus
            .unexpectedResponse,
      );

      expect(result.isConnected, isFalse);
      expect(result.statusCode, 204);
    });
  });

  group('Connectivity service error handling', () {
    test('pending request returns timeout', () async {
      final pending = Completer<http.Response>();

      final client = MockClient(
        (request) => pending.future,
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
        timeout:
            const Duration(milliseconds: 20),
      );

      pending.complete(
        http.Response('{}', 200),
      );

      await Future<void>.delayed(Duration.zero);

      expect(
        result.status,
        SupabaseConnectivityStatus.timeout,
      );

      expect(result.hasError, isTrue);
      expect(result.statusCode, isNull);
    });

    test('client exception returns network error', () async {
      final client = MockClient(
        (request) async {
          throw http.ClientException(
            'Simulated network failure',
          );
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
      );

      expect(
        result.status,
        SupabaseConnectivityStatus.networkError,
      );

      expect(result.statusCode, isNull);
    });

    test('unexpected exception returns unknown error', () async {
      final client = MockClient(
        (request) async {
          throw StateError(
            'Simulated unexpected error',
          );
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
      );

      expect(
        result.status,
        SupabaseConnectivityStatus.unknown,
      );

      expect(result.hasError, isTrue);
      expect(result.statusCode, isNull);
    });
  });

  group('Connectivity result safety', () {
    test('all statuses have correct result flags', () {
      for (final status
          in SupabaseConnectivityStatus.values) {
        final result =
            SupabaseConnectivityResult(
          status: status,
        );

        final connected =
            status ==
                SupabaseConnectivityStatus
                    .connected;

        expect(result.isConnected, connected);
        expect(result.hasError, !connected);
        expect(result.message, isNotEmpty);
      }
    });

    test('raw HTTP response is not exposed', () async {
      final client = MockClient(
        (request) async {
          return http.Response(
            'Sensitive simulated server details',
            500,
          );
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
      );

      expect(
        result.message,
        isNot(contains('Sensitive simulated')),
      );

      expect(
        result.message,
        'Pelayan sedang mengalami gangguan. '
        'Sila cuba semula kemudian.',
      );
    });

    test('raw exception details are not exposed', () async {
      final client = MockClient(
        (request) async {
          throw http.ClientException(
            'Sensitive simulated exception details',
          );
        },
      );

      addTearDown(client.close);

      final result =
          await SupabaseConnectivityService.check(
        client: client,
        projectUrl: testProjectUrl,
        publishableKey: testPublishableKey,
      );

      expect(
        result.message,
        isNot(contains('Sensitive simulated')),
      );

      expect(
        result.message,
        isNot(contains(testPublishableKey)),
      );

      expect(
        result.message,
        isNot(contains(testProjectUrl)),
      );

      expect(
        result.status,
        SupabaseConnectivityStatus.networkError,
      );
    });
  });
}
