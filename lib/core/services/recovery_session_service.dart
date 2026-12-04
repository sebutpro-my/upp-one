import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/password_reset_controller.dart';
import 'recovery_session_guard.dart';
import 'recovery_restriction_storage.dart';
import 'supabase_session_identity_service.dart';
import 'supabase_sign_out_service.dart';

class RecoverySessionService extends ChangeNotifier {
  final RecoverySessionGuard _guard =
      RecoverySessionGuard();

  SupabaseClient? _client;

  StreamSubscription<AuthState>? _subscription;

  PasswordResetController? _controller;

  bool _isReady = false;

  bool _isClosing = false;

  bool _isPersisting = false;

  int _generation = 0;

  String? _errorMessage;

  bool get blocksNormalAccess =>
      !_isReady ||
      _isClosing ||
      _isPersisting ||
      _guard.blocksNormalAccess;

  bool get isProcessing =>
      _isClosing ||
      _isPersisting ||
      (_controller?.isProcessing ?? false);

  PasswordResetController? get controller =>
      _controller;

  String? get errorMessage => _errorMessage;

  bool? get sessionExists {
    try {
      final client = _client;

      if (client == null) {
        return null;
      }

      return client.auth.currentSession != null;
    } catch (_) {
      return null;
    }
  }

  String? get currentSessionId =>
      SupabaseSessionIdentityService
          .currentSessionId;

  bool get sessionIsValid {
    try {
      final session =
          _client?.auth.currentSession;

      final expiresAt = session?.expiresAt;

      if (session == null ||
          expiresAt == null ||
          currentSessionId == null) {
        return false;
      }

      final expiry =
          DateTime.fromMillisecondsSinceEpoch(
        expiresAt * 1000,
        isUtc: true,
      );

      return expiry.isAfter(
        DateTime.now().toUtc(),
      );
    } catch (_) {
      return false;
    }
  }

  bool get allowsPasswordUpdate =>
      _isReady &&
      !_isClosing &&
      !_isPersisting &&
      _guard.allowsPasswordUpdate(
        currentSessionId: currentSessionId,
        sessionIsValid: sessionIsValid,
      );

  Future<void> prepare(Uri startupUri) async {
    _isReady = false;

    _guard.inspectStartupUri(startupUri);

    if (await RecoveryRestrictionStorage
        .isRestricted()) {
      _guard.restoreRestriction();
    }

    if (_guard.blocksNormalAccess) {
      await RecoveryRestrictionStorage.restrict();
    }
  }

  void attach(SupabaseClient client) {
    _client = client;

    _subscription ??=
        client.auth.onAuthStateChange.listen(
      _onAuthChanged,
      onError: (Object error) {
        _generation++;

        _guard.block();

        _errorMessage =
            'Keadaan autentikasi tidak dapat '
            'disahkan. Sila tamatkan sesi.';

        notifyListeners();

        unawaited(_persistRestriction());
      },
    );

    _isReady = true;

    notifyListeners();
  }

  void _onAuthChanged(AuthState state) {
    if (state.event ==
        AuthChangeEvent.passwordRecovery) {
      final generation = ++_generation;

      _guard.requireRecoveryVerification();

      _isPersisting = true;

      _errorMessage = null;

      notifyListeners();

      unawaited(
        _acceptRecoveryEvent(
          generation: generation,
          sessionId: currentSessionId,
        ),
      );

      return;
    }

    if (_guard.blocksNormalAccess &&
        _guard.verifiedSessionId != null) {
      _guard.recheck(
        currentSessionId: currentSessionId,
        sessionIsValid: sessionIsValid,
      );

      _controller?.recheck();

      notifyListeners();
    }
  }

  Future<void> _persistRestriction() async {
    try {
      await RecoveryRestrictionStorage.restrict();
    } catch (_) {
      _guard.block();

      _errorMessage =
          'Sekatan sesi tidak dapat disimpan. '
          'Sila tamatkan sesi.';

      notifyListeners();
    }
  }

  Future<void> _acceptRecoveryEvent({
    required int generation,
    required String? sessionId,
  }) async {
    try {
      await RecoveryRestrictionStorage.restrict();

      if (generation != _generation) {
        return;
      }

      if (_controller != null ||
          _isClosing ||
          sessionId == null ||
          currentSessionId != sessionId) {
        _guard.block();

        return;
      }

      final accepted =
          _guard.acceptVerifiedRecovery(
        sessionId: sessionId,
        verifiedByAuthProvider: true,
        sessionIsValid: sessionIsValid,
      );

      if (!accepted) {
        return;
      }

      _controller = PasswordResetController(
        recoverySessionId: sessionId,
        isRecoveryVerified: () =>
            allowsPasswordUpdate,
        currentSessionId: () =>
            currentSessionId,
        sessionExists: () => sessionExists,
        isSessionExpired: () =>
            !sessionIsValid,
        updateAction: ({
          required String password,
        }) async {
          if (!allowsPasswordUpdate ||
              currentSessionId != sessionId) {
            return false;
          }

          final client = _client;

          if (client == null) {
            return false;
          }

          final response =
              await client.auth.updateUser(
            UserAttributes(
              password: password,
            ),
          );

          return response.user != null;
        },
        signOutAction: () async {
          await SupabaseSignOutService.signOut();
        },
      );

      _controller!.addListener(
        _onControllerChanged,
      );
    } catch (_) {
      _guard.block();

      _errorMessage =
          'Sesi pemulihan tidak dapat disahkan. '
          'Sila dapatkan pautan baharu.';
    } finally {
      if (generation == _generation) {
        _isPersisting = false;

        notifyListeners();
      }
    }
  }

  void _onControllerChanged() {
    notifyListeners();
  }

  void recheck() {
    _guard.recheck(
      currentSessionId: currentSessionId,
      sessionIsValid: sessionIsValid,
    );

    _controller?.recheck();

    notifyListeners();
  }

  Future<bool> closeRecovery() async {
    if (isProcessing) {
      return false;
    }

    _isClosing = true;

    _errorMessage = null;

    notifyListeners();

    try {
      final controller = _controller;

      if (controller != null) {
        if (!await controller.closeRecovery()) {
          throw StateError(
            'Recovery termination failed.',
          );
        }
      } else {
        final exists = sessionExists;

        if (exists == null) {
          throw StateError(
            'Session status unknown.',
          );
        }

        if (exists) {
          await SupabaseSignOutService.signOut();
        }
      }

      if (sessionExists != false) {
        throw StateError(
          'Session termination not confirmed.',
        );
      }

      await RecoveryRestrictionStorage.clear(
        sessionExists: sessionExists,
      );

      if (!_guard.clearAfterTermination(
        sessionExists: sessionExists,
      )) {
        return false;
      }

      _controller?.removeListener(
        _onControllerChanged,
      );

      _controller?.dispose();

      _controller = null;

      return true;
    } catch (_) {
      _guard.block();

      _errorMessage =
          'Sesi belum dapat ditamatkan. '
          'Akses kekal disekat. '
          'Sila cuba semula.';

      return false;
    } finally {
      _isClosing = false;

      notifyListeners();
    }
  }
}
