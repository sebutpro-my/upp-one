import 'package:material_ui/material_ui.dart';

import '../models/password_reset_result.dart';
import '../utils/password_policy.dart';

class PasswordResetController
    extends ChangeNotifier {
  final String recoverySessionId;

  final bool Function() isRecoveryVerified;

  final String? Function() currentSessionId;

  final bool? Function() sessionExists;

  final bool Function() isSessionExpired;

  final Future<bool> Function({
    required String password,
  }) updateAction;

  final Future<void> Function() signOutAction;

  PasswordResetController({
    required this.recoverySessionId,
    required this.isRecoveryVerified,
    required this.currentSessionId,
    required this.sessionExists,
    required this.isSessionExpired,
    required this.updateAction,
    required this.signOutAction,
  });

  PasswordResetResult _result =
      const PasswordResetResult(
    status: PasswordResetStatus.idle,
  );

  bool _isDisposed = false;

  bool _isRunning = false;

  bool _passwordUpdated = false;

  bool _recoveryClosed = false;

  PasswordResetResult get result => _result;

  bool get isProcessing => _isRunning;

  bool get passwordUpdated => _passwordUpdated;

  bool get isCompleted => _result.isCompleted;

  bool get canReturnToLogin => _recoveryClosed;

  bool get _matchesIdentity {
    try {
      return recoverySessionId.trim().isNotEmpty &&
          sessionExists() == true &&
          currentSessionId() == recoverySessionId;
    } catch (_) {
      return false;
    }
  }

  bool get _hasValidRecovery {
    try {
      return _matchesIdentity &&
          isRecoveryVerified() &&
          !isSessionExpired();
    } catch (_) {
      return false;
    }
  }

  bool get canUpdatePassword =>
      !_isDisposed &&
      !_isRunning &&
      !_passwordUpdated &&
      !_recoveryClosed &&
      !_result.isBlocked &&
      _hasValidRecovery;

  void _setResult(
    PasswordResetStatus status, {
    PasswordResetError error =
        PasswordResetError.none,
  }) {
    if (_isDisposed) {
      return;
    }

    _result = PasswordResetResult(
      status: status,
      error: error,
    );

    notifyListeners();
  }

  Future<bool> updatePassword({
    required String password,
  }) async {
    if (_isDisposed ||
        _isRunning ||
        _passwordUpdated ||
        _recoveryClosed ||
        _result.isBlocked) {
      return false;
    }

    if (!_hasValidRecovery) {
      _setResult(
        PasswordResetStatus.blocked,
        error: PasswordResetError
            .invalidRecoverySession,
      );

      return false;
    }

    if (!PasswordPolicy.isValid(password)) {
      _setResult(
        PasswordResetStatus.failed,
        error:
            PasswordResetError.invalidPassword,
      );

      return false;
    }

    _isRunning = true;

    _setResult(
      PasswordResetStatus.updating,
    );

    try {
      if (!_hasValidRecovery || _isDisposed) {
        _setResult(
          PasswordResetStatus.blocked,
          error: PasswordResetError
              .invalidRecoverySession,
        );

        return false;
      }

      bool updated;

      try {
        updated = await updateAction(
          password: password,
        );
      } catch (_) {
        updated = false;
      }

      if (updated) {
        _passwordUpdated = true;
      }

      if (_isDisposed) {
        return false;
      }

      if (!updated) {
        if (!_hasValidRecovery) {
          _setResult(
            PasswordResetStatus.blocked,
            error: PasswordResetError
                .invalidRecoverySession,
          );
        } else {
          _setResult(
            PasswordResetStatus.failed,
            error:
                PasswordResetError.updateFailed,
          );
        }

        return false;
      }

      return await _terminateRecovery();
    } finally {
      _isRunning = false;

      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  Future<bool> _terminateRecovery() async {
    _setResult(
      PasswordResetStatus.terminating,
    );

    try {
      if (_isDisposed) {
        return false;
      }

      final exists = sessionExists();

      if (exists == null) {
        throw StateError(
          'Session status is unknown.',
        );
      }

      if (exists) {
        if (!_matchesIdentity) {
          throw StateError(
            'Recovery session identity changed.',
          );
        }

        await signOutAction();
      }

      if (_isDisposed) {
        return false;
      }

      if (sessionExists() != false) {
        throw StateError(
          'Session termination not confirmed.',
        );
      }

      _recoveryClosed = true;

      _setResult(
        _passwordUpdated
            ? PasswordResetStatus.completed
            : PasswordResetStatus.blocked,
      );

      return true;
    } catch (_) {
      _setResult(
        PasswordResetStatus.blocked,
        error:
            PasswordResetError.terminationFailed,
      );

      return false;
    }
  }

  Future<bool> closeRecovery() async {
    if (_isDisposed || _isRunning) {
      return false;
    }

    if (_recoveryClosed) {
      return true;
    }

    _isRunning = true;

    try {
      return await _terminateRecovery();
    } finally {
      _isRunning = false;

      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  void recheck() {
    if (_isDisposed ||
        _isRunning ||
        _recoveryClosed ||
        _result.isBlocked) {
      return;
    }

    if (!_hasValidRecovery) {
      _setResult(
        PasswordResetStatus.blocked,
        error: PasswordResetError
            .invalidRecoverySession,
      );
    }
  }

  @override
  void dispose() {
    _isDisposed = true;

    super.dispose();
  }
}
