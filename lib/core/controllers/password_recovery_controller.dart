import 'package:material_ui/material_ui.dart';

import '../models/password_recovery_result.dart';
import '../services/supabase_password_recovery_service.dart';

class PasswordRecoveryController
    extends ChangeNotifier {
  final Future<PasswordRecoveryResult> Function({
    required String email,
  }) _requestAction;

  PasswordRecoveryController({
    Future<PasswordRecoveryResult> Function({
      required String email,
    })? requestAction,
  }) : _requestAction =
            requestAction ??
                SupabasePasswordRecoveryService
                    .requestRecovery;

  PasswordRecoveryResult _result =
      const PasswordRecoveryResult.idle();

  bool _isDisposed = false;

  bool _isRunning = false;

  int _attemptCount = 0;

  PasswordRecoveryResult get result =>
      _result;

  bool get isIdle => _result.isIdle;

  bool get isSubmitting =>
      _result.isSubmitting;

  bool get isSubmitted =>
      _result.isSubmitted;

  bool get hasError => _result.hasError;

  String get errorMessage =>
      _result.errorMessage;

  String get successMessage =>
      _result.successMessage;

  int get attemptCount => _attemptCount;

  bool get canSubmit =>
      !_isDisposed &&
      !_isRunning &&
      !isSubmitted;

  Future<void> requestRecovery({
    required String email,
  }) async {
    if (!canSubmit) {
      return;
    }

    _isRunning = true;
    _attemptCount++;

    _result =
        const PasswordRecoveryResult
            .submitting();

    notifyListeners();

    PasswordRecoveryResult nextResult;

    try {
      nextResult = await _requestAction(
        email: email,
      );

      if (!nextResult.isSubmitted &&
          !nextResult.hasError) {
        nextResult =
            const PasswordRecoveryResult.failed(
          error: PasswordRecoveryError
              .serviceUnavailable,
        );
      }
    } catch (_) {
      nextResult =
          const PasswordRecoveryResult.failed(
        error: PasswordRecoveryError.unknown,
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

    _result =
        const PasswordRecoveryResult.idle();

    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;

    super.dispose();
  }
}
