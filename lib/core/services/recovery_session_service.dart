import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/password_reset_controller.dart';
import 'recovery_session_guard.dart';
import 'recovery_link_parser.dart';
import 'recovery_url_cleanup.dart';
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
  
  int _restrictionWrites = 0;
  int _generation = 0;

  String? _errorMessage;
  String? _pendingRecoveryToken;

  bool _isInvitation = false;
  String? _verifiedUserId;
  String? _verifiedUserEmail;

  String? get verifiedUserEmail {
    try {
      final id = _verifiedUserId;
      return id != null && _client?.auth.currentSession?.user.id == id
          ? _verifiedUserEmail
          : null;
    } catch (_) {
      return null;
    }
  }

  bool get isInvitation => _isInvitation;
  
  bool get blocksNormalAccess =>
      !_isReady ||
      _isClosing ||
      _isPersisting ||
      _guard.blocksNormalAccess;

  bool get isProcessing =>
    _isClosing ||
    _isPersisting ||
    _restrictionWrites > 0 ||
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
      verifiedUserEmail != null &&
      _guard.allowsPasswordUpdate(
        currentSessionId: currentSessionId,
        sessionIsValid: sessionIsValid,
      );

    Future<void> prepare(Uri startupUri) async {
    _isReady = false;

    _pendingRecoveryToken = null;
    _verifiedUserId = null;
    _verifiedUserEmail = null;

    final link = RecoveryLinkParser.parse(
      startupUri,
    );

    _isInvitation = link.isInvitation;

    _guard.inspectStartupUri(startupUri);

    if (await RecoveryRestrictionStorage
        .isRestricted()) {
      _guard.restoreRestriction();
    }

    if (link.requiresRestriction) {
      _guard.requireRecoveryVerification();

      if (link.canVerify) {
        _pendingRecoveryToken =
            link.tokenHash;
      } else {
        _guard.block();
      }
    }

    if (_guard.blocksNormalAccess) {
      await RecoveryRestrictionStorage.restrict();

      RecoveryUrlCleanup.clean(
        startupUri: startupUri,
        restrictionPersisted: true,
      );
     }
    }

    Future<void> attach(
    SupabaseClient client,
  ) async {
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

    final token = _pendingRecoveryToken;

    _pendingRecoveryToken = null;

    if (token != null) {
      await _verifyRecoveryToken(token);
    }

          _isReady = true;

    notifyListeners();
  }
  
  void _onAuthChanged(AuthState state) {
    if (state.event ==
        AuthChangeEvent.passwordRecovery) {
      if (_isPersisting) {
        return;
      }

      final sessionId = currentSessionId;

      if (_guard.allowsPasswordUpdate(
        currentSessionId: sessionId,
        sessionIsValid: sessionIsValid,
      )) {
        return;
      }

      _generation++;

      _guard.block();

      _errorMessage =
          'Pautan pemulihan tidak dapat '
          'disahkan melalui aliran rasmi. '
          'Sila dapatkan pautan baharu.';

      notifyListeners();

      unawaited(_persistRestriction());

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
  
  Future<void> _verifyRecoveryToken(
    String tokenHash,
  ) async {
    final generation = ++_generation;

    _guard.requireRecoveryVerification();

    _isPersisting = true;

    _errorMessage = null;

    notifyListeners();

    try {
      await RecoveryRestrictionStorage.restrict();

      if (generation != _generation) {
        return;
      }

      final client = _client;

      if (client == null ||
          _controller != null ||
          _isClosing) {
        throw StateError(
          'Recovery verification unavailable.',
        );
      }

      final response =
          await client.auth.verifyOTP(
        tokenHash: tokenHash,
        type: _isInvitation ? OtpType.invite : OtpType.recovery,
      );

      if (generation != _generation) {
        return;
      }

      final verifiedSession = response.session;

      final currentSession =
          client.auth.currentSession;

      final sessionId = currentSessionId;

      if (verifiedSession == null ||
          currentSession == null ||
          sessionId == null ||
          verifiedSession.accessToken !=
              currentSession.accessToken ||
          verifiedSession.user.id !=
              currentSession.user.id ||
          !sessionIsValid) {
        throw StateError(
          'Recovery session could not be verified.',
        );
      }

      final verifiedEmail = verifiedSession.user.email;
      if (verifiedEmail == null || verifiedEmail.trim().isEmpty) {
        throw StateError('Recovery account email unavailable.');
      }

      await _acceptRecoveryEvent(
        generation: generation,
        sessionId: sessionId,
        userId: verifiedSession.user.id,
        email: verifiedEmail,
      );
    } catch (_) {
      if (generation == _generation) {
        _guard.block();

        _errorMessage = _isInvitation
            ? 'Pautan jemputan tidak sah, telah digunakan atau '
                'tidak dapat disahkan. Hubungi pentadbir.'
            : 'Pautan pemulihan tidak sah, '
                'telah digunakan atau tidak '
                'dapat disahkan. Sila dapatkan '
                'pautan pemulihan baharu.';
      }
    } finally {
     _isPersisting = false;

     notifyListeners();
    }
  }
  
    Future<void> _persistRestriction() async {
    _restrictionWrites++;

    notifyListeners();

    try {
      await RecoveryRestrictionStorage.restrict();
    } catch (_) {
      _guard.block();

      _errorMessage =
          'Sekatan sesi tidak dapat disimpan. '
          'Sila tamatkan sesi.';
    } finally {
      _restrictionWrites--;

      notifyListeners();
    }
  }

  Future<void> _acceptRecoveryEvent({
    required int generation,
    required String? sessionId,
    required String userId,
    required String email,
  }) async {
    try {
      await RecoveryRestrictionStorage.restrict();

      if (generation != _generation) {
        return;
      }

      if (_controller != null ||
          _isClosing ||
          sessionId == null ||
          currentSessionId != sessionId ||
          _client?.auth.currentSession?.user.id != userId) {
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

      _verifiedUserId = userId;
      _verifiedUserEmail = email;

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

          if (client == null || client.auth.currentSession?.user.id != userId) {
            return false;
          }

          final response =
              await client.auth.updateUser(
            UserAttributes(
              password: password,
            ),
          );

          return response.user?.id == userId;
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
    if (isProcessing ||
        !_guard.blocksNormalAccess) {
      return false;
    }

    final generation = ++_generation;

    _isClosing = true;

    _errorMessage = null;

    final controller = _controller;

    final closingSessionId =
        currentSessionId;

    _guard.block();

    notifyListeners();

    try {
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
          if (closingSessionId == null ||
              currentSessionId != closingSessionId) {
            throw StateError(
              'Session identity changed.',
            );
          }

          await SupabaseSignOutService.signOut();
        }
      }

      if (generation != _generation ||
          sessionExists != false) {
        throw StateError(
          'Session termination not confirmed.',
        );
      }

      await RecoveryRestrictionStorage.clear(
        sessionExists: sessionExists,
      );

      if (generation != _generation ||
          sessionExists != false) {
        throw StateError(
          'Session changed during cleanup.',
        );
      }

      if (!_guard.clearAfterTermination(
        sessionExists: sessionExists,
      )) {
        throw StateError(
          'Recovery restriction remains active.',
        );
      }

      _controller?.removeListener(
        _onControllerChanged,
      );

      _controller?.dispose();

      _controller = null;
      _isInvitation = false;
      _verifiedUserId = null;
      _verifiedUserEmail = null;

      return true;
    } catch (_) {
      _guard.block();

      _errorMessage =
          'Sesi belum dapat ditamatkan. '
          'Akses kekal disekat. '
          'Sila cuba semula.';

      try {
        await RecoveryRestrictionStorage.restrict();
      } catch (_) {
        _errorMessage =
            'Sekatan sesi tidak dapat disimpan. '
            'Sila cuba tamatkan sesi semula.';
      }

      return false;
    } finally {
      _isClosing = false;

      notifyListeners();
    }
  }
}
