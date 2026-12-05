import 'dart:async';

import '../controllers/access_profile_controller.dart';
import '../models/access_profile_result.dart';

enum AccessSessionSignal {
  signedIn,
  signedOut,
  tokenRefreshed,
  identityChanged,
  recoveryChanged,
}

class AccessProfileSessionBinding {
  factory AccessProfileSessionBinding({
    required AccessProfileController controller,
    required Stream<AccessSessionSignal> signals,
  }) {
    return AccessProfileSessionBinding._(
      controller,
      signals,
    );
  }

  AccessProfileSessionBinding._(
    this._controller,
    this._signals,
  );

  final AccessProfileController _controller;

  final Stream<AccessSessionSignal> _signals;

  StreamSubscription<AccessSessionSignal>?
      _subscription;

  bool _started = false;

  bool _healthy = false;

  bool _disposed = false;

  int _generation = 0;

  bool get isStarted =>
      _started && !_disposed;

  bool get isHealthy =>
      isStarted && _healthy;

  Future<void> start() async {
    if (_disposed || _started) {
      return;
    }

    _started = true;

    _healthy = true;

    final generation = ++_generation;

    try {
      _subscription = _signals.listen(
        (signal) {
          if (!_isCurrent(generation) ||
              !_healthy) {
            return;
          }

          _handleSignal(signal);
        },
        onError: (
          Object error,
          StackTrace stackTrace,
        ) {
          _handleStreamFailure(generation);
        },
        onDone: () {
          _handleStreamFailure(generation);
        },
      );
    } catch (_) {
      _handleStreamFailure(generation);

      return;
    }

    if (_isCurrent(generation) &&
        _healthy) {
      await _controller.load();
    }
  }

  void _handleSignal(
    AccessSessionSignal signal,
  ) {
    switch (signal) {
      case AccessSessionSignal.signedOut:
        _controller.clear();
        return;

      case AccessSessionSignal.signedIn:
      case AccessSessionSignal.tokenRefreshed:
      case AccessSessionSignal.identityChanged:
      case AccessSessionSignal.recoveryChanged:
        unawaited(refresh());
        return;
    }
  }

  Future<void> refresh() async {
    if (!isHealthy) {
      return;
    }

    await _controller.refresh();
  }

  Future<void> onAppResumed() {
    return refresh();
  }

  void _handleStreamFailure(
    int generation,
  ) {
    if (!_isCurrent(generation)) {
      return;
    }

    _healthy = false;

    _controller.invalidate(
      error:
          AccessProfileError.serviceUnavailable,
    );
  }

  bool _isCurrent(int generation) {
    return !_disposed &&
        _started &&
        generation == _generation;
  }

  Future<void> stop() async {
    if (_disposed || !_started) {
      return;
    }

    _started = false;

    _healthy = false;

    _generation++;

    final subscription = _subscription;

    _subscription = null;

    _controller.clear();

    await subscription?.cancel();
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }

    _disposed = true;

    _started = false;

    _healthy = false;

    _generation++;

    final subscription = _subscription;

    _subscription = null;

    _controller.clear();

    await subscription?.cancel();
  }
}
