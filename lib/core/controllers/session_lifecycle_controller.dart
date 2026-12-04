import 'dart:async';

import 'package:material_ui/material_ui.dart';

class SessionLifecycleController
    extends ChangeNotifier {
  final Future<void> Function() _recheck;

  final Future<void> Function() _recordActivity;

  final bool Function() _canInteract;

  final DateTime Function() _clock;

  final Duration activityInterval;

  final Duration checkInterval;

  SessionLifecycleController({
    required Future<void> Function() recheck,
    required Future<void> Function() recordActivity,
    required bool Function() canInteract,
    DateTime Function()? clock,
    this.activityInterval =
        const Duration(seconds: 1),
    this.checkInterval =
        const Duration(seconds: 5),
  })  : _recheck = (() => recheck()),
      _recordActivity = (() => recordActivity()),
      _canInteract = (() => canInteract()),
      _clock = clock ?? DateTime.now {
    if (activityInterval <= Duration.zero ||
        checkInterval <= Duration.zero) {
      throw ArgumentError(
        'Invalid lifecycle configuration.',
      );
    }
  }

  bool _isStarted = false;

  bool _isDisposed = false;

  bool _isForeground = false;

  bool _isReady = false;

  bool _isChecking = false;

  bool _isRecording = false;

  int _generation = 0;

  DateTime? _lastForwardedActivity;

  Timer? _timer;

  Future<void> _pending =
      Future<void>.value();

  String? _errorMessage;

  bool get isStarted => _isStarted;

  bool get isForeground => _isForeground;

  bool get isChecking => _isChecking;

  bool get isRecording => _isRecording;

  String? get errorMessage => _errorMessage;

  Future<void> get settled => _pending;

  bool get isReady =>
      !_isDisposed &&
      _isStarted &&
      _isForeground &&
      _isReady;

  bool get allowsInteraction {
    if (!isReady || _isChecking) {
      return false;
    }

    try {
      return _canInteract();
    } catch (_) {
      return false;
    }
  }

  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<void> start({
    bool isForeground = true,
  }) {
    if (_isDisposed || _isStarted) {
      return _pending;
    }

    _isStarted = true;

    if (!isForeground) {
      _notify();

      return _pending;
    }

    return resume();
  }

  void suspend() {
    if (_isDisposed || !_isStarted) {
      return;
    }

    _generation++;

    _isForeground = false;
    _isReady = false;

    _timer?.cancel();
    _timer = null;

    _notify();
  }

  Future<void> resume() {
    if (_isDisposed || !_isStarted) {
      return _pending;
    }

    if (_isForeground && _isChecking) {
      return _pending;
    }

    _generation++;

    _isForeground = true;
    _isReady = false;
    _errorMessage = null;

    _timer?.cancel();

    _timer = Timer.periodic(
      checkInterval,
      (_) {
        unawaited(check());
      },
    );

    return check();
  }

  Future<void> check() {
    if (_isDisposed ||
        !_isStarted ||
        !_isForeground) {
      return _pending;
    }

    if (_isChecking) {
      final generation = _generation;

      return _pending.then<void>((_) async {
        if (!_isDisposed &&
            _isForeground &&
            generation == _generation &&
            !_isReady) {
          await check();
        }
      });
    }

    final generation = _generation;

    _isChecking = true;
    _isReady = false;

    _pending = _pending.then<void>((_) async {
      if (_isDisposed) {
        return;
      }

      try {
        await _recheck();

        if (!_isDisposed &&
            _isForeground &&
            generation == _generation) {
          _isReady = true;
          _errorMessage = null;
        }
      } catch (_) {
        if (!_isDisposed &&
            generation == _generation) {
          _isReady = false;

          _errorMessage =
              'Sesi tidak dapat disemak. '
              'Sila cuba semula.';
        }
      } finally {
        if (!_isDisposed) {
          _isChecking = false;
          _notify();
        }
      }
    });

    _notify();

    return _pending;
  }

  Future<void> recordActivity() {
    if (!allowsInteraction ||
        _isRecording) {
      return _pending;
    }

    final now = _clock().toUtc();

    final previous = _lastForwardedActivity;

    if (previous != null) {
      final elapsed = now.difference(
        previous,
      );

      if (elapsed.isNegative) {
        _isReady = false;

        return check();
      }

      if (elapsed < activityInterval) {
        return _pending;
      }
    }

    final generation = _generation;

    _lastForwardedActivity = now;
    _isRecording = true;

    _pending = _pending.then<void>((_) async {
      if (_isDisposed) {
        return;
      }

      try {
        if (generation != _generation ||
            !allowsInteraction) {
          return;
        }

        await _recordActivity();
      } catch (_) {
        if (!_isDisposed &&
            generation == _generation) {
          _isReady = false;

          _errorMessage =
              'Aktiviti sesi tidak dapat '
              'disimpan. Sila cuba semula.';
        }
      } finally {
        if (!_isDisposed) {
          _isRecording = false;
          _notify();
        }
      }
    });

    return _pending;
  }

  @override
  void dispose() {
    _isDisposed = true;

    _generation++;

    _isReady = false;
    _isForeground = false;

    _timer?.cancel();
    _timer = null;

    super.dispose();
  }
}
