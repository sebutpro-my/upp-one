import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/sign_out_result.dart';
import 'supabase_service.dart';

class SupabaseSignOutService {
  SupabaseSignOutService._();

  static final SupabaseSignOutRunner _runner =
      SupabaseSignOutRunner(
    isServiceReady: () =>
        SupabaseService.isInitialized,
    hasSession: () =>
        SupabaseService.client.auth.currentSession !=
        null,
    signOutAction: () async {
      await SupabaseService.client.auth.signOut(
        scope: SignOutScope.local,
      );
    },
  );

  static bool get isSigningOut =>
      _runner.isSigningOut;

  static Future<SignOutResult> signOut() {
    return _runner.signOut();
  }
}

class SupabaseSignOutRunner {
  final bool Function() isServiceReady;
  final bool Function() hasSession;
  final Future<void> Function() signOutAction;

  bool _isSigningOut = false;

  SupabaseSignOutRunner({
    required this.isServiceReady,
    required this.hasSession,
    required this.signOutAction,
  });

  bool get isSigningOut =>
      _isSigningOut;

  Future<SignOutResult> signOut() async {
    if (_isSigningOut) {
      return const SignOutResult.signingOut();
    }

    _isSigningOut = true;

    try {
      if (!isServiceReady()) {
        return const SignOutResult.failed(
          error: SignOutError.serviceUnavailable,
        );
      }

      if (!hasSession()) {
        return const SignOutResult.signedOut();
      }

      await signOutAction();

      if (hasSession()) {
        return const SignOutResult.failed(
          error: SignOutError.sessionStillActive,
        );
      }

      return const SignOutResult.signedOut();
    } on AuthRetryableFetchException {
      return const SignOutResult.failed(
        error: SignOutError.serviceUnavailable,
      );
    } on AuthException catch (exception) {
      return SignOutResult.failed(
        error: mapAuthException(exception),
      );
    } on TimeoutException {
      return const SignOutResult.failed(
        error: SignOutError.timeout,
      );
    } on http.ClientException {
      return const SignOutResult.failed(
        error: SignOutError.networkError,
      );
    } catch (_) {
      return const SignOutResult.failed(
        error: SignOutError.unknown,
      );
    } finally {
      _isSigningOut = false;
    }
  }

  static SignOutError mapAuthException(
    AuthException exception,
  ) {
    final code = exception.code;

    final statusCode = int.tryParse(
      exception.statusCode ?? '',
    );

    switch (code) {
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return SignOutError.rateLimited;

      case 'request_timeout':
        return SignOutError.timeout;

      case 'unexpected_failure':
        return SignOutError.serviceUnavailable;
    }

    if (statusCode == 429) {
      return SignOutError.rateLimited;
    }

    if (statusCode == 408 ||
        statusCode == 504) {
      return SignOutError.timeout;
    }

    if (statusCode != null &&
        statusCode >= 500 &&
        statusCode <= 599) {
      return SignOutError.serviceUnavailable;
    }

    return SignOutError.unknown;
  }
}
