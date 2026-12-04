import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/password_recovery_result.dart';
import 'supabase_service.dart';

class SupabasePasswordRecoveryService {
  SupabasePasswordRecoveryService._();

  static const String redirectUrl =
      'https://sebutpro-my.github.io/upp-one/';

  static final PasswordRecoveryRunner _runner =
      PasswordRecoveryRunner(
    isServiceReady: () =>
        SupabaseService.isInitialized,
    requestAction: ({
      required String email,
    }) async {
      await SupabaseService.client.auth
          .resetPasswordForEmail(
        email,
        redirectTo: redirectUrl,
      );
    },
  );

  static bool get isSubmitting =>
      _runner.isSubmitting;

  static Future<PasswordRecoveryResult>
      requestRecovery({
    required String email,
  }) {
    return _runner.requestRecovery(
      email: email,
    );
  }
}

class PasswordRecoveryRunner {
  final bool Function() isServiceReady;

  final Future<void> Function({
    required String email,
  }) requestAction;

  bool _isSubmitting = false;

  PasswordRecoveryRunner({
    required this.isServiceReady,
    required this.requestAction,
  });

  bool get isSubmitting => _isSubmitting;

  static bool isValidEmail(String email) {
    return RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    ).hasMatch(email.trim());
  }

  Future<PasswordRecoveryResult>
      requestRecovery({
    required String email,
  }) async {
    final normalizedEmail = email.trim();

    if (!isValidEmail(normalizedEmail)) {
      return const PasswordRecoveryResult.failed(
        error:
            PasswordRecoveryError.invalidInput,
      );
    }

    if (_isSubmitting) {
      return const PasswordRecoveryResult
          .submitting();
    }

    _isSubmitting = true;

    try {
      if (!isServiceReady()) {
        return const PasswordRecoveryResult.failed(
          error: PasswordRecoveryError
              .serviceUnavailable,
        );
      }

      await requestAction(
        email: normalizedEmail,
      );

      return const PasswordRecoveryResult
          .submitted();
    } on AuthRetryableFetchException {
      return const PasswordRecoveryResult.failed(
        error: PasswordRecoveryError
            .serviceUnavailable,
      );
    } on AuthException catch (exception) {
      if (isAccountSpecificError(exception)) {
        return const PasswordRecoveryResult
            .submitted();
      }

      return PasswordRecoveryResult.failed(
        error: mapAuthException(exception),
      );
    } on TimeoutException {
      return const PasswordRecoveryResult.failed(
        error: PasswordRecoveryError.timeout,
      );
    } on http.ClientException {
      return const PasswordRecoveryResult.failed(
        error:
            PasswordRecoveryError.networkError,
      );
    } catch (_) {
      return const PasswordRecoveryResult.failed(
        error: PasswordRecoveryError.unknown,
      );
    } finally {
      _isSubmitting = false;
    }
  }

  static bool isAccountSpecificError(
    AuthException exception,
  ) {
    switch (exception.code) {
      case 'user_not_found':
      case 'email_not_confirmed':
      case 'user_banned':
        return true;

      default:
        return false;
    }
  }

  static PasswordRecoveryError mapAuthException(
    AuthException exception,
  ) {
    final statusCode = int.tryParse(
      exception.statusCode ?? '',
    );

    switch (exception.code) {
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return PasswordRecoveryError.rateLimited;

      case 'request_timeout':
        return PasswordRecoveryError.timeout;

      case 'unexpected_failure':
        return PasswordRecoveryError
            .serviceUnavailable;
    }

    if (statusCode == 429) {
      return PasswordRecoveryError.rateLimited;
    }

    if (statusCode == 408 ||
        statusCode == 504) {
      return PasswordRecoveryError.timeout;
    }

    if (statusCode != null &&
        statusCode >= 500 &&
        statusCode <= 599) {
      return PasswordRecoveryError
          .serviceUnavailable;
    }

    return PasswordRecoveryError.unknown;
  }
}
