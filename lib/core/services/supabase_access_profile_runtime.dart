import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/access_profile_controller.dart';
import '../models/access_profile_result.dart';
import 'access_profile_session_binding.dart';
import 'supabase_access_profile_service.dart';
import 'supabase_service.dart';

class SupabaseAccessProfileRuntime
    with WidgetsBindingObserver {
  factory SupabaseAccessProfileRuntime.create() {
    return SupabaseAccessProfileRuntime.withDependencies(
      authEvents: SupabaseService.client.auth
          .onAuthStateChange
          .map((state) => state.event),
      recoveryChanges:
          SupabaseService.recoverySession,
      identityProvider:
          SupabaseAccessProfileService.currentIdentity,
      isRecoveryRestricted: () =>
          SupabaseService.recoverySession
              .blocksNormalAccess,
      fetchProfile:
          SupabaseAccessProfileService.fetch,
      initiallyForeground:
          WidgetsBinding.instance.lifecycleState ==
              null ||
          WidgetsBinding.instance.lifecycleState ==
              AppLifecycleState.resumed,
    );
  }

  factory SupabaseAccessProfileRuntime.withDependencies({
    required Stream<AuthChangeEvent> authEvents,
    required Listenable recoveryChanges,
    required AccessSessionIdentity? Function()
        identityProvider,
    required bool Function()
        isRecoveryRestricted,
    required Future<AccessProfileResult> Function()
        fetchProfile,
    bool initiallyForeground = true,
  }) {
    return SupabaseAccessProfileRuntime._(
      authEvents,
      recoveryChanges,
      identityProvider,
      isRecoveryRestricted,
      fetchProfile,
      initiallyForeground,
    );
  }

  SupabaseAccessProfileRuntime._(
    this._authEvents,
    this._recoveryChanges,
    this._identityProvider,
    this._isRecoveryRestricted,
    this._fetchProfile,
    this._foreground,
  );

  final Stream<AuthChangeEvent> _authEvents;

  final Listenable _recoveryChanges;

  final AccessSessionIdentity? Function()
      _identityProvider;

  final bool Function()
      _isRecoveryRestricted;

  final Future<AccessProfileResult> Function()
      _fetchProfile;

  final _signals =
      StreamController<AccessSessionSignal>
          .broadcast();

  StreamSubscription<AuthChangeEvent>?
      _authSubscription;

  bool _foreground;

  bool _started = false;

  bool _disposed = false;

  bool _healthy = true;

  bool _signedOut = false;

  bool _recoveryEventBlocked = false;

  late bool _lastRecoveryRestricted;

  late final AccessProfileController controller =
      AccessProfileController(
    identityProvider: _readIdentity,
    isRecoveryRestricted: _recoveryBlocked,
    fetchProfile: _fetchProfile,
  );

  late final AccessProfileSessionBinding _binding =
      AccessProfileSessionBinding(
    controller: controller,
    signals: _signals.stream,
  );

  bool get isStarted =>
      _started && !_disposed;

  bool get isHealthy =>
      isStarted &&
      _healthy &&
      _binding.isHealthy;

  bool get isForeground => _foreground;

  bool get allowsProtectedContent =>
      isHealthy &&
      _foreground &&
      !_signedOut &&
      !_recoveryBlocked() &&
      controller.allowsProtectedContent;

  AccessSessionIdentity? _readIdentity() {
    if (!_started ||
        _disposed ||
        !_healthy ||
        !_foreground ||
        _signedOut) {
      return null;
    }

    return _identityProvider();
  }

  bool _recoveryBlocked() {
    if (_recoveryEventBlocked) {
      return true;
    }

    try {
      return _isRecoveryRestricted();
    } catch (_) {
      return true;
    }
  }

  Future<void> start() async {
    if (_started || _disposed) {
      return;
    }

    _started = true;

    _lastRecoveryRestricted =
        _recoveryBlocked();

    try {
      WidgetsBinding.instance.addObserver(this);

      _recoveryChanges.addListener(
        _handleRecoveryChanged,
      );

      final initialLoad = _binding.start();

      try {
        _authSubscription =
            _authEvents.listen(
          _handleAuthEvent,
          onError: (
            Object error,
            StackTrace stackTrace,
          ) {
            _handleAuthFailure();
          },
          onDone: _handleAuthFailure,
        );
      } catch (_) {
        _handleAuthFailure();
      }

      await initialLoad;
    } catch (_) {
      _handleAuthFailure();
    }
  }

  void _handleAuthEvent(
    AuthChangeEvent event,
  ) {
    if (!isStarted || !_healthy) {
      return;
    }

    if (event == AuthChangeEvent.signedOut) {
      _signedOut = true;

      _recoveryEventBlocked = false;

      _lastRecoveryRestricted =
          _recoveryBlocked();

      controller.clear();

      return;
    }

    if (event == AuthChangeEvent.passwordRecovery) {
      _recoveryEventBlocked = true;

      _lastRecoveryRestricted = true;

      controller.invalidate(
        error:
            AccessProfileError.recoveryRestricted,
      );

      return;
    }

    if (event == AuthChangeEvent.signedIn) {
      _signedOut = false;
    }

    if (!_foreground ||
        _signedOut ||
        _recoveryBlocked()) {
      return;
    }

    controller.invalidate();

    switch (event) {
      case AuthChangeEvent.signedIn:
        _emit(
          AccessSessionSignal.signedIn,
        );
        return;

      case AuthChangeEvent.tokenRefreshed:
        _emit(
          AccessSessionSignal.tokenRefreshed,
        );
        return;

      default:
        _emit(
          AccessSessionSignal.identityChanged,
        );
        return;
    }
  }

  void _handleRecoveryChanged() {
    if (!isStarted || !_healthy) {
      return;
    }

    final restricted = _recoveryBlocked();

    if (restricted ==
        _lastRecoveryRestricted) {
      return;
    }

    _lastRecoveryRestricted = restricted;

    if (restricted) {
      controller.invalidate(
        error:
            AccessProfileError.recoveryRestricted,
      );

      return;
    }

    if (_foreground && !_signedOut) {
      controller.clear();

      _emit(
        AccessSessionSignal.recoveryChanged,
      );
    }
  }

  void _emit(AccessSessionSignal signal) {
    if (!isStarted ||
        !_healthy ||
        _signals.isClosed) {
      return;
    }

    _signals.add(signal);
  }

  void _handleAuthFailure() {
    if (!isStarted) {
      return;
    }

    _healthy = false;

    controller.invalidate(
      error:
          AccessProfileError.serviceUnavailable,
    );
  }

  Future<void> refresh() async {
    if (!isHealthy ||
        !_foreground ||
        _signedOut ||
        _recoveryBlocked()) {
      return;
    }

    await _binding.refresh();
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (!isStarted) {
      return;
    }

    if (state != AppLifecycleState.resumed) {
      _foreground = false;

      controller.clear();

      return;
    }

    final wasForeground = _foreground;

    _foreground = true;

    if (!wasForeground) {
      unawaited(refresh());
    }
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }

    _disposed = true;

    _healthy = false;

    if (_started) {
      WidgetsBinding.instance.removeObserver(this);

      _recoveryChanges.removeListener(
        _handleRecoveryChanged,
      );
    }

    _started = false;

    controller.clear();

    final authSubscription =
        _authSubscription;

    _authSubscription = null;

    try {
      await authSubscription?.cancel();
    } finally {
      try {
        await _binding.dispose();
      } finally {
        controller.dispose();

        await _signals.close();
      }
    }
  }
}
