
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/app_build_identity.dart';
import 'package:upp_one/core/services/app_version_comparison_service.dart';
import 'package:upp_one/core/services/remote_version_http_transport.dart';
import 'package:upp_one/core/services/remote_version_metadata_service.dart';

void main() {
  const sha =
      '0123456789abcdef0123456789abcdef01234567';

  const timestamp = '2026-12-14T12:10:05Z';
  const buildId = '$sha-123456789-1';

  const localIdentity = AppBuildIdentity(
    commitSha: sha,
    buildTimestamp: timestamp,
    buildId: buildId,
  );

  Map<String, dynamic> metadata({
    String time = timestamp,
    String id = buildId,
  }) {
    return {
      'schema_version': 1,
      'app_name': 'UPP ONE',
      'version': '1.0.0',
      'build_number': '1',
      'commit_sha': sha,
      'build_timestamp': time,
      'build_id': id,
    };
  }

  Future<RemoteVersionResult> fetchMetadata(
    Map<String, dynamic> data,
  ) {
    return RemoteVersionMetadataService(
      fetcher: (_) async => RemoteVersionResponse(
        statusCode: 200,
        body: jsonEncode(data),
      ),
    ).fetchLatest();
  }

  group('Remote Metadata', () {
    test('01 - accepts valid deployment metadata', () async {
      final result = await fetchMetadata(metadata());

      expect(result.isSuccess, isTrue);
      expect(result.metadata?.identity.buildId, buildId);
    });

    test('02 - rejects invalid schema and identity', () async {
      final invalidCases = [
        metadata()..['schema_version'] = 2,
        metadata()..['app_name'] = 'OTHER APP',
        metadata()..['build_id'] = 'invalid',
        metadata()..remove('commit_sha'),
      ];

      for (final data in invalidCases) {
        final result = await fetchMetadata(data);

        expect(
          result.status,
          RemoteVersionStatus.invalidMetadata,
        );
      }
    });

    test('03 - rejects malformed or oversized JSON', () async {
      final bodies = [
        'invalid json',
        '[]',
        List.filled(17000, 'x').join(),
      ];

      for (final body in bodies) {
        final result = await RemoteVersionMetadataService(
          fetcher: (_) async => RemoteVersionResponse(
            statusCode: 200,
            body: body,
          ),
        ).fetchLatest();

        expect(
          result.status,
          RemoteVersionStatus.invalidMetadata,
        );
      }
    });

    test('04 - handles unsuccessful HTTP response', () async {
      final result = await RemoteVersionMetadataService(
        fetcher: (_) async => const RemoteVersionResponse(
          statusCode: 503,
          body: '',
        ),
      ).fetchLatest();

      expect(result.status, RemoteVersionStatus.httpError);
      expect(result.httpStatusCode, 503);
    });

    test('05 - handles network failure', () async {
      final result = await RemoteVersionMetadataService(
        fetcher: (_) async {
          throw Exception('Network unavailable');
        },
      ).fetchLatest();

      expect(
        result.status,
        RemoteVersionStatus.networkError,
      );
    });

    test('06 - handles request timeout', () async {
      final pending = Completer<RemoteVersionResponse>();

      final result = await RemoteVersionMetadataService(
        fetcher: (_) => pending.future,
        timeout: const Duration(milliseconds: 10),
      ).fetchLatest();

      expect(result.status, RemoteVersionStatus.timeout);
    });
  });

  group('HTTP Endpoint Protection', () {
    const transport = RemoteVersionHttpTransport();

    test('07 - permits official metadata endpoint', () {
      final uri = Uri.parse(
        RemoteVersionMetadataService.deploymentUrl,
      );

      expect(transport.isAllowedUri(uri), isTrue);
    });

    test('08 - rejects unauthorized endpoints', () async {
      final invalidUris = [
        'http://sebutpro-my.github.io/upp-one/deployment.json',
        'https://example.com/upp-one/deployment.json',
        'https://sebutpro-my.github.io/other/deployment.json',
        'https://sebutpro-my.github.io:8080/upp-one/deployment.json',
      ];

      for (final value in invalidUris) {
        final uri = Uri.parse(value);

        expect(transport.isAllowedUri(uri), isFalse);

        await expectLater(
          transport.fetch(uri),
          throwsFormatException,
        );
      }
    });
  });

  group('Version Comparison', () {
    const service = AppVersionComparisonService();

    test('09 - identical deployment is up to date', () async {
      final remote = await fetchMetadata(metadata());

      final result = service.compare(
        localIdentity: localIdentity,
        remoteResult: remote,
      );

      expect(result.status, AppVersionStatus.upToDate);
      expect(result.isUpdateAvailable, isFalse);
    });

    test('10 - newer deployment is detected', () async {
      final remote = await fetchMetadata(
        metadata(
          time: '2026-12-15T12:10:05Z',
          id: '$sha-123456790-1',
        ),
      );

      final result = service.compare(
        localIdentity: localIdentity,
        remoteResult: remote,
      );

      expect(result.status, AppVersionStatus.updateAvailable);
      expect(result.isUpdateAvailable, isTrue);
    });

    test('11 - older or ambiguous deployment is not an update',
        () async {
      final cases = {
        '2026-12-13T12:10:05Z':
            AppVersionStatus.olderDeployment,
        timestamp:
            AppVersionStatus.differentDeployment,
      };

      for (final entry in cases.entries) {
        final remote = await fetchMetadata(
          metadata(
            time: entry.key,
            id: '$sha-123456790-1',
          ),
        );

        final result = service.compare(
          localIdentity: localIdentity,
          remoteResult: remote,
        );

        expect(result.status, entry.value);
        expect(result.isUpdateAvailable, isFalse);
      }
    });

    test('12 - invalid or unavailable metadata is not an update',
        () async {
      final invalid = await fetchMetadata(
        metadata()..['build_id'] = 'invalid',
      );

      final unavailable = await RemoteVersionMetadataService(
        fetcher: (_) async {
          throw Exception('Offline');
        },
      ).fetchLatest();

      final invalidResult = service.compare(
        localIdentity: localIdentity,
        remoteResult: invalid,
      );

      final unavailableResult = service.compare(
        localIdentity: localIdentity,
        remoteResult: unavailable,
      );

      expect(
        invalidResult.status,
        AppVersionStatus.invalidRemoteIdentity,
      );

      expect(
        unavailableResult.status,
        AppVersionStatus.checkUnavailable,
      );

      expect(invalidResult.isUpdateAvailable, isFalse);
      expect(unavailableResult.isUpdateAvailable, isFalse);
    });
  });
}
