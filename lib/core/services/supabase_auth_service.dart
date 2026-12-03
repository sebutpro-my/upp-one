import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/auth_result.dart';
import 'supabase_service.dart';

class SupabaseAuthService {
  SupabaseAuthService._();

  static final SupabaseAuthRunner _runner =
      SupabaseAuthRunner(
    isServiceReady: () =>
        SupabaseService.isInitialized,
    authenticator: ({
      required String email,
      required String password,
    }) async {
      final response = await SupabaseService
          .client.auth.signInWithPassword(
        email: email,
        password: password,
      );

      return response.user != null &&
          response.session != null;
    },
  );

  static bool get isSigningIn =>
      _runner.isSigningIn;

  static Future<AuthResult> signIn({
    required String email,
    required String password,
  }) {
    return _runner.signIn(
      email: email,
      password: password,
    );
  }
}

class SupabaseAuthRunner {
  final bool Function() isServiceReady;

  final Future<bool> Function({
    required String email,
    required String password,
  }) authenticator;

  bool _isSigningIn = false;

  SupabaseAuthRunner({
    required this.isServiceReady,
    required this.authenticator,
  });

  bool get isSigningIn => _isSigningIn;

  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim();

    final emailPattern = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailPattern.hasMatch(
          normalizedEmail,
        ) ||
        password.trim().isEmpty) {
      return const AuthResult.failed(
        error: AuthError.invalidInput,
      );
    }

    if (_isSigningIn) {
      return const AuthResult.authenticating();
    }

    if (!isServiceReady()) {
      return const AuthResult.failed(
        error: AuthError.serviceUnavailable,
      );
    }

    _isSigningIn = true;

    try {
      final authenticated =
          await authenticator(
        email: normalizedEmail,
        password: password,
      );

      if (authenticated) {
        return const AuthResult.authenticated();
      }

      return const AuthResult.failed(
        error: AuthError.serviceUnavailable,
      );
    } on AuthRetryableFetchException {
      return const AuthResult.failed(
        error: AuthError.serviceUnavailable,
      );
    } on AuthException catch (exception) {
      return AuthResult.failed(
        error: mapAuthException(exception),
      );
    } on TimeoutException {
      return const AuthResult.failed(
        error: AuthError.timeout,
      );
    } on http.ClientException {
      return const AuthResult.failed(
        error: AuthError.networkError,
      );
    } catch (_) {
      return const AuthResult.failed(
        error: AuthError.unknown,
      );
    } finally {
      _isSigningIn = false;
    }
  }

  static AuthError mapAuthException(
    AuthException exception,
  ) {
    final code = exception.code;

    final statusCode = int.tryParse(
      exception.statusCode ?? '',
    );

    switch (code) {
      case 'invalid_credentials':
      case 'user_not_found':
        return AuthError.invalidCredentials;

      case 'email_not_confirmed':
        return AuthError.emailNotConfirmed;

      case 'user_banned':
        return AuthError.accountUnavailable;

      case 'validation_failed':
      case 'bad_json':
        return AuthError.invalidInput;

      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return AuthError.rateLimited;

      case 'request_timeout':
        return AuthError.timeout;

      case 'unexpected_failure':
        return AuthError.serviceUnavailable;
    }

    if (statusCode == 429) {
      return AuthError.rateLimited;
    }

    if (statusCode == 408 ||
        statusCode == 504) {
      return AuthError.timeout;
    }

    if (statusCode == 401) {
      return AuthError.invalidCredentials;
    }

    if (statusCode != null &&
        statusCode >= 500 &&
        statusCode <= 599) {
      return AuthError.serviceUnavailable;
    }

    return AuthError.unknown;
  }
}
