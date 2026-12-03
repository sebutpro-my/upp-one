import 'dart:async';

import 'package:http/http.dart' as http;

import '../config/supabase_config.dart';

enum SupabaseConnectivityStatus {
  connected,
  invalidConfiguration,
  unauthorized,
  timeout,
  networkError,
  serverError,
  unexpectedResponse,
  unknown,
}

class SupabaseConnectivityResult {
  final SupabaseConnectivityStatus status;

  final int? statusCode;

  const SupabaseConnectivityResult({
    required this.status,
    this.statusCode,
  });

  bool get isConnected =>
      status == SupabaseConnectivityStatus.connected;

  bool get hasError => !isConnected;

  String get message {
    switch (status) {
      case SupabaseConnectivityStatus.connected:
        return 'Sambungan ke Supabase berjaya.';

      case SupabaseConnectivityStatus.invalidConfiguration:
        return 'Konfigurasi sistem tidak sah. '
            'Sila hubungi pentadbir sistem.';

      case SupabaseConnectivityStatus.unauthorized:
        return 'Pengesahan akses pelayan gagal. '
            'Sila hubungi pentadbir sistem.';

      case SupabaseConnectivityStatus.timeout:
        return 'Sambungan mengambil masa terlalu lama. '
            'Sila cuba semula.';

      case SupabaseConnectivityStatus.networkError:
        return 'Sambungan ke pelayan tidak dapat dibuat. '
            'Sila semak sambungan internet anda.';

      case SupabaseConnectivityStatus.serverError:
        return 'Pelayan sedang mengalami gangguan. '
            'Sila cuba semula kemudian.';

      case SupabaseConnectivityStatus.unexpectedResponse:
        return 'Respons pelayan tidak dijangka. '
            'Sila hubungi pentadbir sistem.';

      case SupabaseConnectivityStatus.unknown:
        return 'Ralat sambungan tidak dijangka berlaku. '
            'Sila cuba semula.';
    }
  }
}

class SupabaseConnectivityService {
  SupabaseConnectivityService._();

  static const Duration defaultTimeout =
      Duration(seconds: 10);

  static const String healthPath =
      '/auth/v1/health';

  static Future<SupabaseConnectivityResult> check({
    http.Client? client,
    String projectUrl = SupabaseConfig.url,
    String publishableKey =
        SupabaseConfig.publishableKey,
    Duration timeout = defaultTimeout,
  }) async {
    final isValid =
        SupabaseConfig.isValidConfiguration(
      projectUrl: projectUrl,
      apiKey: publishableKey,
    );

    if (!isValid) {
      return const SupabaseConnectivityResult(
        status: SupabaseConnectivityStatus
            .invalidConfiguration,
      );
    }

    final endpoint = Uri.parse(projectUrl).replace(
      path: healthPath,
    );

    final activeClient = client ?? http.Client();

    try {
      final response = await activeClient
          .get(
            endpoint,
            headers: {
              'apikey': publishableKey,
              'Accept': 'application/json',
              'Cache-Control': 'no-cache',
            },
          )
          .timeout(timeout);

      final code = response.statusCode;

      if (code == 200) {
        return SupabaseConnectivityResult(
          status:
              SupabaseConnectivityStatus.connected,
          statusCode: code,
        );
      }

      if (code == 401 || code == 403) {
        return SupabaseConnectivityResult(
          status:
              SupabaseConnectivityStatus.unauthorized,
          statusCode: code,
        );
      }

      if (code >= 500 && code <= 599) {
        return SupabaseConnectivityResult(
          status:
              SupabaseConnectivityStatus.serverError,
          statusCode: code,
        );
      }

      return SupabaseConnectivityResult(
        status: SupabaseConnectivityStatus
            .unexpectedResponse,
        statusCode: code,
      );
    } on TimeoutException {
      return const SupabaseConnectivityResult(
        status:
            SupabaseConnectivityStatus.timeout,
      );
    } on http.ClientException {
      return const SupabaseConnectivityResult(
        status:
            SupabaseConnectivityStatus.networkError,
      );
    } catch (_) {
      return const SupabaseConnectivityResult(
        status:
            SupabaseConnectivityStatus.unknown,
      );
    } finally {
      if (client == null) {
        activeClient.close();
      }
    }
  }
}
