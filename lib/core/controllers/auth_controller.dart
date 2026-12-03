import 'package:material_ui/material_ui.dart';

import '../models/auth_result.dart';
import '../services/supabase_auth_service.dart';

class AuthController extends ChangeNotifier {
  final Future<AuthResult> Function({
    required String email,
    required String password,
  }) _authenticator;

  AuthController({
    Future<AuthResult> Function({
      required String email,
      required String password,
    })? authenticator,
  }) : _authenticator =
            authenticator ??
                SupabaseAuthService.signIn;

  AuthResult _result = const AuthResult.idle();

  bool _isDisposed = false;

  bool _isRunning = false;

  int _attemptCount = 0;

  AuthResult get result => _result;

  bool get isIdle => _result.isIdle;

  bool get isAuthenticating =>
      _result.isAuthenticating;

  bool get isAuthenticated =>
      _result.isAuthenticated;

  bool get hasError => _result.hasError;

  String get errorMessage =>
      _result.errorMessage;

  int get attemptCount => _attemptCount;

  bool get canSubmit =>
      !_isDisposed &&
      !_isRunning &&
      !isAuthenticated;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    if (!canSubmit) {
      return;
    }

    _isRunning = true;
    _attemptCount++;

    _result = const AuthResult.authenticating();

    notifyListeners();

    AuthResult nextResult;

    try {
      nextResult = await _authenticator(
        email: email,
        password: password,
      );

      if (!nextResult.isAuthenticated &&
          !nextResult.hasError) {
        nextResult = const AuthResult.failed(
          error: AuthError.serviceUnavailable,
        );
      }
    } catch (_) {
      nextResult = const AuthResult.failed(
        error: AuthError.unknown,
      );
    }

    _isRunning = false;

    if (_isDisposed) {
      return;
    }

    _result = nextResult;

    notifyListeners();
  }

  void clearError() {
    if (_isDisposed ||
        _isRunning ||
        !hasError) {
      return;
    }

    _result = const AuthResult.idle();

    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;

    super.dispose();
  }
}
