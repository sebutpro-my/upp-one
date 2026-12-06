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
  static const defaultPeriodicInterval =
      Duration(seconds: 60);

  static const freshnessWatchdogInterval =
      Duration(seconds: 1);

  factory SupabaseAccessProfileRuntime.create() {
    return SupabaseAccessProfileRuntime
        .withDependencies(
      authEvents: SupabaseService
          .client.auth.onAuthStateChange
          .map((state) => state.event),
      recoveryChanges:
          SupabaseService.recoverySession,
      identityProvider:
          SupabaseAccessProfileService
              .currentIdentity,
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
      periodicInterval: defaultPeriodicInterval,
      maxProfileAge:
          AccessProfileController
              .defaultMaxProfileAge,
    );
  }

  factory SupabaseAccessProfileRuntime
      .withDependencies({
    required Stream<AuthChangeEvent> authEvents,
    required Listenable recoveryChanges,
    required AccessSessionIdentity? Function()
        identityProvider,
    required bool Function()
        isRecoveryRestricted,
    required Future<AccessProfileResult> Function()
        fetchProfile,
    bool initiallyForeground = true,
    Duration? periodicInterval,
    Duration? maxProfileAge,
    DateTime Function()? clock,
  }) {
    if (periodicInterval != null &&
        periodicInterval.inMicroseconds <= 0) {
      throw ArgumentError.value(
        periodicInterval,
        'periodicInterval',
        'Interval must be positive.',
      );
    }

    if (maxProfileAge != null &&
        maxProfileAge.inMicroseconds <= 0) {
      throw ArgumentError.value(
        maxProfileAge,
        'maxProfileAge',
        'Profile age must be positive.',
      );
    }

    return SupabaseAccessProfileRuntime._(
      authEvents,
      recoveryChanges,
      identityProvider,
      isRecoveryRestricted,
      fetchProfile,
      initiallyForeground,
      periodicInterval,
      maxProfileAge,
      clock ?? DateTime.now,
    );
  }

  SupabaseAccessProfileRuntime._(
    this._authEvents,
    this._recoveryChanges,
    this._identityProvider,
    this._isRecoveryRestricted,
    this._fetchProfile,
    this._foreground,
    this._periodicInterval,
    this._maxProfileAge,
    this._clock,
  );

  final Stream<AuthChangeEvent> _authEvents;

  final Listenable _recoveryChanges;

  final AccessSessionIdentity? Function()
      _identityProvider;

  final bool Function()
      _isRecoveryRestricted;

  final Future<AccessProfileResult> Function()
      _fetchProfile;

  final Duration? _periodicInterval;

  final Duration? _maxProfileAge;

  final DateTime Function() _clock;

  final _signals =
      StreamController<AccessSessionSignal>
          .broadcast();

  StreamSubscription<AuthChangeEvent>?
      _authSubscription;

  Timer? _periodicTimer;

  Timer? _freshnessWatchdog;

  bool _foreground;

  bool _started = false;

  bool _disposed = false;

  bool _healthy = true;

  bool _signedOut = false;

  bool _recoveryEventBlocked = false;

  bool _observerAttached = false;

  bool _recoveryListenerAttached = false;

  late bool _lastRecoveryRestricted;

  late final AccessProfileController controller =
      AccessProfileController(
    identityProvider: _readIdentity,
    isRecoveryRestricted: _recoveryBlocked,
    fetchProfile: _fetchProfile,
    maxProfileAge: _maxProfileAge,
    clock: _clock,
  );

  late final AccessProfileSessionBinding
      _binding = AccessProfileSessionBinding(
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

  bool get isPeriodicCheckScheduled =>
      _periodicTimer?.isActive ?? false;

  bool get isFreshnessWatchdogScheduled =>
      _freshnessWatchdog?.isActive ?? false;

  bool get allowsProtectedContent =>
      _canRefresh &&
      controller.allowsProtectedContent;

  bool get _canRefresh =>
      isHealthy &&
      _foreground &&
      !_signedOut &&
      !_recoveryBlocked();

  AccessSessionIdentity? _readIdentity() {
    if (!_started ||
        _disposed ||
        !_healthy ||
        !_foreground ||
        _signedOut) {
      return null;
    }

    try {
      return _identityProvider();
    } catch (_) {
      return null;
    }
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

      _observerAttached = true;

      _recoveryChanges.addListener(
        _handleRecoveryChanged,
      );

      _recoveryListenerAttached = true;

      final subscription = _authEvents.listen(
        _handleAuthEvent,
        onError: (
          Object error,
          StackTrace stackTrace,
        ) {
          _handleAuthFailure();
        },
        onDone: _handleAuthFailure,
      );

      if (_disposed) {
        await subscription.cancel();

        return;
      }

      _authSubscription = subscription;

      if (!_healthy) {
        return;
      }

      final starting = _binding.start();

      _syncPeriodicTimer();

      await starting;

      _syncPeriodicTimer();
    } catch (_) {
      _handleAuthFailure();
    }
  }

  void _syncPeriodicTimer() {
    if (!_canRefresh) {
      _stopPeriodicTimer();

      return;
    }

    _syncFreshnessWatchdog();

    final interval = _periodicInterval;

    if (interval == null) {
      _periodicTimer?.cancel();

      _periodicTimer = null;

      return;
    }

    if (isPeriodicCheckScheduled) {
      return;
    }

    _periodicTimer = Timer.periodic(
      interval,
      (_) {
        _runPeriodicCheck();
      },
    );
  }

  void _syncFreshnessWatchdog() {
    if (_maxProfileAge == null ||
        !_canRefresh) {
      _stopFreshnessWatchdog();

      return;
    }

    if (isFreshnessWatchdogScheduled) {
      return;
    }

    _freshnessWatchdog = Timer.periodic(
      freshnessWatchdogInterval,
      (_) {
        _runFreshnessCheck();
      },
    );
  }

  void _stopFreshnessWatchdog() {
    _freshnessWatchdog?.cancel();

    _freshnessWatchdog = null;
  }

  void _stopPeriodicTimer() {
    _periodicTimer?.cancel();

    _periodicTimer = null;

    _stopFreshnessWatchdog();
  }

  void _runFreshnessCheck() {
    if (!_canRefresh) {
      _stopPeriodicTimer();

      if (isStarted && _recoveryBlocked()) {
        controller.invalidate(
          error: AccessProfileError
              .recoveryRestricted,
        );
      }

      return;
    }

    if (controller.lastVerifiedAt == null &&
        !controller.isRequestInProgress) {
      return;
    }

    controller.enforceProfileFreshness();
  }

  void _runPeriodicCheck() {
    if (!_canRefresh) {
      _stopPeriodicTimer();

      return;
    }

    if (_maxProfileAge != null) {
      _runFreshnessCheck();
    }

    if (!_canRefresh ||
        controller.isRequestInProgress ||
        !controller.allowsProtectedContent) {
      return;
    }

    unawaited(
      controller.revalidate(),
    );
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

      _stopPeriodicTimer();

      controller.clear();

      return;
    }

    if (event ==
        AuthChangeEvent.passwordRecovery) {
      _recoveryEventBlocked = true;

      _lastRecoveryRestricted = true;

      _stopPeriodicTimer();

      controller.invalidate(
        error:
            AccessProfileError.recoveryRestricted,
      );

      return;
    }

    if (event == AuthChangeEvent.signedIn) {
      _signedOut = false;
    }

    if (!_canRefresh) {
      _stopPeriodicTimer();

      return;
    }

    unawaited(refresh());

    _syncPeriodicTimer();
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
      _stopPeriodicTimer();

      controller.invalidate(
        error:
            AccessProfileError.recoveryRestricted,
      );

      return;
    }

    if (_canRefresh) {
      unawaited(refresh());

      _syncPeriodicTimer();
    }
  }

  void _handleAuthFailure() {
    if (!isStarted) {
      return;
    }

    _healthy = false;

    _stopPeriodicTimer();

    controller.invalidate(
      error:
          AccessProfileError.serviceUnavailable,
    );
  }

  Future<void> refresh() async {
    if (!_canRefresh) {
      return;
    }

    _syncPeriodicTimer();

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

      _stopPeriodicTimer();

      controller.clear();

      return;
    }

    final wasForeground = _foreground;

    _foreground = true;

    if (!wasForeground) {
      unawaited(refresh());
    }

    _syncPeriodicTimer();
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }

    _disposed = true;

    _healthy = false;

    _started = false;

    _stopPeriodicTimer();

    if (_observerAttached) {
      WidgetsBinding.instance
          .removeObserver(this);

      _observerAttached = false;
    }

    if (_recoveryListenerAttached) {
      _recoveryChanges.removeListener(
        _handleRecoveryChanged,
      );

      _recoveryListenerAttached = false;
    }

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
