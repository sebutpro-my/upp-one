import 'package:material_ui/material_ui.dart';

import '../models/sign_out_result.dart';
import '../services/supabase_sign_out_service.dart';

class SignOutController extends ChangeNotifier {
  final Future<SignOutResult> Function()
      _signOutAction;

  SignOutController({
    Future<SignOutResult> Function()?
        signOutAction,
  }) : _signOutAction =
            signOutAction ??
                SupabaseSignOutService.signOut;

  SignOutResult _result =
      const SignOutResult.idle();

  bool _isDisposed = false;
  bool _isRunning = false;

  int _attemptCount = 0;

  SignOutResult get result =>
      _result;

  bool get isIdle =>
      _result.isIdle;

  bool get isSigningOut =>
      _result.isSigningOut;

  bool get isSignedOut =>
      _result.isSignedOut;

  bool get hasError =>
      _result.hasError;

  String get errorMessage =>
      _result.errorMessage;

  int get attemptCount =>
      _attemptCount;

  bool get canSignOut =>
      !_isDisposed &&
      !_isRunning &&
      !isSignedOut;

  Future<void> signOut() async {
    if (!canSignOut) {
      return;
    }

    _isRunning = true;
    _attemptCount++;

    _result =
        const SignOutResult.signingOut();

    notifyListeners();

    SignOutResult nextResult;

    try {
      nextResult = await _signOutAction();

      if (!nextResult.isSignedOut &&
          !nextResult.hasError) {
        nextResult =
            const SignOutResult.failed(
          error:
              SignOutError.serviceUnavailable,
        );
      }
    } catch (_) {
      nextResult =
          const SignOutResult.failed(
        error: SignOutError.unknown,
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
        const SignOutResult.idle();

    notifyListeners();
  }

    void resetForSessionRecovery() {
    if (_isDisposed ||
        _isRunning ||
        !isSignedOut) {
      return;
    }

    _result =
        const SignOutResult.idle();

    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;

    super.dispose();
  }
}
