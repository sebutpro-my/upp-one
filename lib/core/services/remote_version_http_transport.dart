
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'remote_version_metadata_service.dart';

class RemoteVersionHttpTransport {
  const RemoteVersionHttpTransport();

  static const String allowedHost =
      'sebutpro-my.github.io';

  static const String allowedPath =
      '/upp-one/deployment.json';

  static const Duration requestTimeout =
      Duration(seconds: 10);

  bool isAllowedUri(Uri uri) {
    return uri.scheme == 'https' &&
        uri.host == allowedHost &&
        uri.port == 443 &&
        uri.path == allowedPath &&
        uri.userInfo.isEmpty &&
        !uri.hasFragment;
  }

  Future<RemoteVersionResponse> fetch(Uri uri) async {
    if (!isAllowedUri(uri)) {
      throw const FormatException(
        'Deployment metadata endpoint is not allowed.',
      );
    }

    final client = http.Client();

    try {
      return await _executeRequest(
        client,
        uri,
      ).timeout(requestTimeout);
    } finally {
      client.close();
    }
  }

  Future<RemoteVersionResponse> _executeRequest(
    http.Client client,
    Uri uri,
  ) async {
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['Accept'] = 'application/json';

    final response = await client.send(request);

    if (response.statusCode != 200) {
      return RemoteVersionResponse(
        statusCode: response.statusCode,
        body: '',
      );
    }

    final contentLength = response.contentLength;

    if (contentLength != null &&
        contentLength >
            RemoteVersionMetadataService.maxResponseBytes) {
      throw const FormatException(
        'Deployment metadata response is too large.',
      );
    }

    final bytes = <int>[];

    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length >
          RemoteVersionMetadataService.maxResponseBytes) {
        throw const FormatException(
          'Deployment metadata response is too large.',
        );
      }

      bytes.addAll(chunk);
    }

    return RemoteVersionResponse(
      statusCode: response.statusCode,
      body: utf8.decode(bytes),
    );
  }

  RemoteVersionMetadataService createService({
    DateTime Function()? clock,
  }) {
    return RemoteVersionMetadataService(
      fetcher: fetch,
      clock: clock,
      timeout: requestTimeout,
    );
  }
}
