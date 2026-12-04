import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/app_session_state.dart';
import '../models/auth_session_info.dart';
import '../services/supabase_service.dart';
import '../services/supabase_session_service.dart';
import '../services/supabase_auth_state_service.dart';

class SessionController extends ChangeNotifier {
  final AuthSessionInfo? Function() _sessionProvider;

  final bool? Function() _sessionExists;

  final Stream<SessionAuthSignal> Function()
      _authEvents;

  final DateTime Function() _clock;

  AppSessionState _state =
      const AppSessionState.checking();

  StreamSubscription<SessionAuthSignal>?
      _subscription;

  Timer? _expiryTimer;

  bool _isStarted = false;

  bool _isDisposed = false;

  bool _streamHealthy = false;

  bool _signedOutObserved = false;

  bool _recoveryRequired = false;

  SessionController({
    AuthSessionInfo? Function()? sessionProvider,
    bool? Function()? sessionExists,
    Stream<SessionAuthSignal> Function()? authEvents,
    DateTime Function()? clock,
  })  : _sessionProvider =
            sessionProvider ??
                _defaultSessionProvider,
        _sessionExists =
            sessionExists ??
                _defaultSessionExists,
        _authEvents =
            authEvents ??
                SupabaseAuthStateService.watch,
        _clock = clock ?? DateTime.now;

  static AuthSessionInfo? _defaultSessionProvider() {
    return SupabaseSessionService
        .currentSessionInfo;
  }

  static bool? _defaultSessionExists() {
    if (!SupabaseService.isInitialized) {
      return null;
    }

    return SupabaseService
            .client.auth.currentSession !=
        null;
  }

  AppSessionState get state => _state;

  bool get isStarted => _isStarted;

  bool get isChecking => _state.isChecking;

  bool get isActive => _state.isActive;

  bool get isUnauthenticated =>
      _state.isUnauthenticated;

  bool get isUnavailable =>
      _state.isUnavailable;

  bool get allowsProtectedContent =>
      !_isDisposed &&
      _isStarted &&
      _streamHealthy &&
      !_signedOutObserved &&
      !_recoveryRequired &&
      _state.allowsProtectedContentAt(
        _clock(),
      );

  void start() {
    if (_isDisposed || _isStarted) {
      return;
    }

    _isStarted = true;

    try {
      _streamHealthy = true;

      _subscription = _authEvents().listen(
        _handleAuthSignal,
        onError: _handleStreamError,
        onDone: _handleStreamDone,
        cancelOnError: false,
      );

      recheck();
    } catch (_) {
      _streamHealthy = false;

      _setState(
        const AppSessionState.unavailable(),
      );
    }
  }

  void recheck() {
    if (_isDisposed || !_isStarted) {
      return;
    }

    if (!_streamHealthy) {
      _setState(
        const AppSessionState.unavailable(),
      );

      return;
    }

    try {
      final exists = _sessionExists();

      if (exists == null) {
        _setState(
          const AppSessionState.unavailable(),
        );

        return;
      }

      if (!exists) {
        _recoveryRequired = false;

        final reason = _signedOutObserved
            ? SessionEndReason.authStateChanged
            : SessionEndReason.none;

        _setState(
          AppSessionState.unauthenticated(
            reason: reason,
          ),
        );

        return;
      }

      if (_signedOutObserved ||
          _recoveryRequired) {
        _setState(
          const AppSessionState.unavailable(
            reason:
                SessionEndReason.authStateChanged,
          ),
        );

        return;
      }

      final session = _sessionProvider();

      if (session == null ||
          !session.hasValidIdentity ||
          !session.hasExpiry) {
        _setState(
          const AppSessionState.unavailable(
            reason:
                SessionEndReason.invalidSession,
          ),
        );

        return;
      }

      final now = _clock();

      if (session.isExpiredAt(now)) {
        _setState(
          const AppSessionState.unavailable(
            reason:
                SessionEndReason.sessionExpired,
          ),
        );

        return;
      }

      _setState(
        AppSessionState.active(
          session: session,
          referenceTime: now,
        ),
      );
    } catch (_) {
      _setState(
        const AppSessionState.unavailable(),
      );
    }
  }

  void _handleAuthSignal(
    SessionAuthSignal signal,
  ) {
    if (_isDisposed) {
      return;
    }

    _streamHealthy = true;

    switch (signal) {
      case SessionAuthSignal.signedOut:
        _signedOutObserved = true;
        _recoveryRequired = false;
        break;

      case SessionAuthSignal.signedIn:
        _signedOutObserved = false;
        break;

      case SessionAuthSignal.passwordRecovery:
        _recoveryRequired = true;
        break;

      case SessionAuthSignal.initialSession:
      case SessionAuthSignal.tokenRefreshed:
      case SessionAuthSignal.userUpdated:
      case SessionAuthSignal.recheckRequired:
        break;
    }

    recheck();
  }

  void _handleStreamError(
    Object error,
    StackTrace stackTrace,
  ) {
    if (_isDisposed) {
      return;
    }

    _streamHealthy = false;

    _setState(
      const AppSessionState.unavailable(),
    );
  }

  void _handleStreamDone() {
    if (_isDisposed) {
      return;
    }

    _streamHealthy = false;

    _setState(
      const AppSessionState.unavailable(),
    );
  }

  void _setState(
    AppSessionState nextState,
  ) {
    if (_isDisposed) {
      return;
    }

    _expiryTimer?.cancel();
    _expiryTimer = null;

    _state = nextState;

    if (_state.isActive) {
      _scheduleExpiryCheck();
    }

    notifyListeners();
  }

  void _scheduleExpiryCheck() {
    final expiresAt =
        _state.session?.expiresAt;

    if (expiresAt == null) {
      return;
    }

    final remaining = expiresAt
        .toUtc()
        .difference(_clock().toUtc());

    final delay = remaining.isNegative
        ? Duration.zero
        : remaining;

    _expiryTimer = Timer(
      delay,
      recheck,
    );
  }

  @override
  void dispose() {
    _isDisposed = true;

    _streamHealthy = false;

    _expiryTimer?.cancel();
    _expiryTimer = null;

    final subscription = _subscription;

    _subscription = null;

    if (subscription != null) {
      unawaited(subscription.cancel());
    }

    super.dispose();
  }
}
