
import 'dart:async';
import 'dart:convert';

import '../models/app_build_identity.dart';

class RemoteDeploymentMetadata {
  const RemoteDeploymentMetadata({
    required this.schemaVersion,
    required this.appName,
    required this.version,
    required this.buildNumber,
    required this.identity,
  });

  final int schemaVersion;
  final String appName;
  final String version;
  final String buildNumber;
  final AppBuildIdentity identity;

  factory RemoteDeploymentMetadata.fromJson(
    Map<String, dynamic> json,
  ) {
    if (json['schema_version'] is! int ||
        json['schema_version'] != 1) {
      throw const FormatException(
        'Unsupported deployment metadata schema.',
      );
    }

    if (json['app_name'] != 'UPP ONE') {
      throw const FormatException(
        'Invalid application name.',
      );
    }

    String readString(String key) {
      final value = json[key];

      if (value is! String ||
          value.isEmpty ||
          value.trim() != value) {
        throw FormatException(
          'Invalid metadata field: $key',
        );
      }

      return value;
    }

    final version = readString('version');
    final buildNumber = readString('build_number');

    if (!RegExp(
      r'^[0-9]+$',
    ).hasMatch(buildNumber)) {
      throw const FormatException(
        'Invalid build number.',
      );
    }

    final identity = AppBuildIdentity(
      commitSha: readString('commit_sha'),
      buildTimestamp: readString('build_timestamp'),
      buildId: readString('build_id'),
    );

    if (!identity.isValid) {
      throw const FormatException(
        'Invalid deployment build identity.',
      );
    }

    return RemoteDeploymentMetadata(
      schemaVersion: 1,
      appName: 'UPP ONE',
      version: version,
      buildNumber: buildNumber,
      identity: identity,
    );
  }
}

class RemoteVersionResponse {
  const RemoteVersionResponse({
    required this.statusCode,
    required this.body,
  });

  final int statusCode;
  final String body;
}

typedef RemoteVersionFetcher =
    Future<RemoteVersionResponse> Function(Uri uri);

enum RemoteVersionStatus {
  success,
  timeout,
  networkError,
  httpError,
  invalidMetadata,
}

class RemoteVersionResult {
  const RemoteVersionResult._({
    required this.status,
    this.metadata,
    this.httpStatusCode,
  });

  final RemoteVersionStatus status;
  final RemoteDeploymentMetadata? metadata;
  final int? httpStatusCode;

  bool get isSuccess =>
      status == RemoteVersionStatus.success &&
      metadata != null;
}

class RemoteVersionMetadataService {  
  RemoteVersionMetadataService({
    required RemoteVersionFetcher fetcher,
    DateTime Function()? clock,
    this.timeout = const Duration(seconds: 10),
  }) : _fetcher = _initializeFetcher(fetcher),
       _clock = clock ?? DateTime.now;

  static RemoteVersionFetcher _initializeFetcher(
    RemoteVersionFetcher fetcher,
  ) => fetcher;


  final RemoteVersionFetcher _fetcher;
  final DateTime Function() _clock;
  final Duration timeout;

  static const int maxResponseBytes = 16384;

  static const String deploymentUrl =
      'https://sebutpro-my.github.io/upp-one/deployment.json';

  Uri createRequestUri() {
    return Uri.parse(deploymentUrl).replace(
      queryParameters: {
        'v': _clock()
            .toUtc()
            .microsecondsSinceEpoch
            .toString(),
      },
    );
  }

  Future<RemoteVersionResult> fetchLatest() async {
    try {
      final response = await _fetcher(
        createRequestUri(),
      ).timeout(timeout);

      if (response.statusCode != 200) {
        return RemoteVersionResult._(
          status: RemoteVersionStatus.httpError,
          httpStatusCode: response.statusCode,
        );
      }

      if (response.body.isEmpty ||
          utf8.encode(response.body).length >
              maxResponseBytes) {
        return const RemoteVersionResult._(
          status: RemoteVersionStatus.invalidMetadata,
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        return const RemoteVersionResult._(
          status: RemoteVersionStatus.invalidMetadata,
        );
      }

      final metadata =
          RemoteDeploymentMetadata.fromJson(decoded);

      return RemoteVersionResult._(
        status: RemoteVersionStatus.success,
        metadata: metadata,
        httpStatusCode: response.statusCode,
      );
    } on TimeoutException {
      return const RemoteVersionResult._(
        status: RemoteVersionStatus.timeout,
      );
    } on FormatException {
      return const RemoteVersionResult._(
        status: RemoteVersionStatus.invalidMetadata,
      );
    } on Exception {
      return const RemoteVersionResult._(
        status: RemoteVersionStatus.networkError,
      );
    }
  }
}
