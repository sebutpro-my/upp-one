import 'dart:async';

import 'package:material_ui/material_ui.dart';

enum InactivityStatus {
  stopped,
  active,
  warning,
  expired,
}

class InactivityController extends ChangeNotifier {
  final Duration timeout;
  final Duration warningPeriod;
  final Duration checkInterval;
  final DateTime Function() _clock;

  InactivityController({
    this.timeout = const Duration(minutes: 30),
    this.warningPeriod = const Duration(minutes: 5),
    this.checkInterval = const Duration(seconds: 1),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    if (timeout <= Duration.zero ||
        warningPeriod <= Duration.zero ||
        warningPeriod >= timeout ||
        checkInterval <= Duration.zero) {
      throw ArgumentError(
        'Invalid inactivity configuration.',
      );
    }
  }

  InactivityStatus _status =
      InactivityStatus.stopped;

  DateTime? _lastActivityAt;

  Timer? _timer;

  bool _isDisposed = false;

  Duration _remaining = Duration.zero;

  InactivityStatus get status => _status;

  DateTime? get lastActivityAt =>
      _lastActivityAt;

  Duration get remaining => _remaining;

  Duration get warningThreshold =>
      timeout - warningPeriod;

  bool get isActive =>
      _status == InactivityStatus.active;

  bool get isWarning =>
      _status == InactivityStatus.warning;

  bool get isExpired =>
      _status == InactivityStatus.expired;

  bool get isStopped =>
      _status == InactivityStatus.stopped;

  bool get allowsInteraction {
    if (_isDisposed ||
        !isActive ||
        _lastActivityAt == null) {
      return false;
    }

    final elapsed = _clock()
        .toUtc()
        .difference(_lastActivityAt!);

    return !elapsed.isNegative &&
        elapsed < warningThreshold;
  }

  void start({
    DateTime? lastActivityAt,
  }) {
    if (_isDisposed || !isStopped) {
      return;
    }

    _lastActivityAt =
        (lastActivityAt ?? _clock()).toUtc();

    _status = InactivityStatus.active;
    _remaining = timeout;

    recheck();

    if (!isExpired) {
      _timer = Timer.periodic(
        checkInterval,
        (_) => recheck(),
      );
    }

    if (isActive) {
      notifyListeners();
    }
  }

  void recheck() {
    if (_isDisposed ||
        isStopped ||
        isExpired ||
        _lastActivityAt == null) {
      return;
    }

    final elapsed = _clock()
        .toUtc()
        .difference(_lastActivityAt!);

    if (elapsed.isNegative ||
        elapsed >= timeout) {
      _expire();
      return;
    }

    final previousStatus = _status;
    final previousRemaining = _remaining;

    _remaining = timeout - elapsed;

    if (elapsed >= warningThreshold) {
      _status = InactivityStatus.warning;
    }

    if (_status != previousStatus ||
        (isWarning &&
            _remaining != previousRemaining)) {
      notifyListeners();
    }
  }

  bool recordActivity() {
    if (_isDisposed ||
        isStopped ||
        isExpired) {
      return false;
    }

    recheck();

    if (!isActive) {
      return false;
    }

    _lastActivityAt = _clock().toUtc();
    _remaining = timeout;

    notifyListeners();

    return true;
  }

  bool continueSession({
    required bool sessionVerified,
  }) {
    if (_isDisposed ||
        isStopped ||
        isExpired) {
      return false;
    }

    recheck();

    if (!isWarning || !sessionVerified) {
      return false;
    }

    _lastActivityAt = _clock().toUtc();
    _remaining = timeout;
    _status = InactivityStatus.active;

    notifyListeners();

    return true;
  }

  void _expire() {
    _timer?.cancel();
    _timer = null;

    _remaining = Duration.zero;
    _status = InactivityStatus.expired;

    notifyListeners();
  }

  void stop() {
    if (_isDisposed || isStopped) {
      return;
    }

    _timer?.cancel();
    _timer = null;

    _lastActivityAt = null;
    _remaining = Duration.zero;
    _status = InactivityStatus.stopped;

    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;

    _timer?.cancel();
    _timer = null;

    super.dispose();
  }
}
