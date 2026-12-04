import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/sign_out_result.dart';
import '../services/session_activity_storage.dart';
import '../services/supabase_sign_out_service.dart';
import 'inactivity_controller.dart';
import 'session_controller.dart';

class SessionCoordinator extends ChangeNotifier {
  final String sessionId;

  final SessionController sessionController;

  final InactivityController inactivityController;

  final String? Function() currentSessionId;

  final bool? Function() sessionExists;

  final Future<SignOutResult> Function()
      _signOutAction;

  final DateTime Function() _clock;

  SessionCoordinator({
    required this.sessionId,
    required this.sessionController,
    required this.inactivityController,
    required this.currentSessionId,
    required this.sessionExists,
    Future<SignOutResult> Function()? signOutAction,
    DateTime Function()? clock,
  })  : _signOutAction =
            signOutAction ??
                SupabaseSignOutService.signOut,
        _clock = clock ?? DateTime.now {
    SessionActivityStorage.storageKey(
      sessionId,
    );

    inactivityController.addListener(
      _onInactivityChanged,
    );
  }

  bool _isDisposed = false;
  bool _isStarted = false;
  bool _isStorageReady = false;
  bool _isTerminationPending = false;
  bool _isProcessing = false;
  bool _isEnded = false;

  String? _errorMessage;

  Future<void> _queue = Future<void>.value();

  bool get isStorageReady =>
      _isStorageReady;

  bool get isTerminationPending =>
      _isTerminationPending;

  bool get isProcessing =>
      _isProcessing;

  bool get isEnded => _isEnded;

  String? get errorMessage =>
      _errorMessage;

  Future<void> get settled => _queue;

  bool get _matchesCurrentSession {
    try {
      return sessionExists() == true &&
          currentSessionId() == sessionId;
    } catch (_) {
      return false;
    }
  }

  bool get _canUseSession =>
      !_isDisposed &&
      !_isEnded &&
      !_isTerminationPending &&
      _matchesCurrentSession &&
      sessionController.allowsProtectedContent;

  bool get allowsProtectedContent =>
      _isStorageReady &&
      _canUseSession &&
      !_isProcessing &&
      inactivityController.allowsInteraction;

  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void _failClosed(String message) {
    if (_isDisposed) {
      return;
    }

    _isStorageReady = false;
    _errorMessage = message;

    _notify();
  }

  Future<void> _enqueue(
    Future<void> Function() operation,
  ) {
    if (_isDisposed) {
      return Future<void>.value();
    }

    _queue = _queue.then<void>((_) async {
      if (_isDisposed) {
        return;
      }

      try {
        await operation();
      } catch (_) {
        _failClosed(
          'Rekod sesi tidak dapat disahkan. '
          'Sila tamatkan sesi dan '
          'Log Masuk semula.',
        );
      }
    });

    return _queue;
  }

  Future<void> start({
    required bool isNewSession,
  }) {
    if (_isDisposed || _isStarted) {
      return _queue;
    }

    _isStarted = true;

    return _enqueue(() async {
      if (!_matchesCurrentSession) {
        _failClosed(
          'Identiti sesi tidak dapat disahkan.',
        );
        return;
      }

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      if (_isDisposed) {
        return;
      }

      if (record?.terminationPending == true) {
        _requestTermination();
        return;
      }

      if (!_canUseSession) {
        _failClosed(
          'Sesi pengguna tidak sah.',
        );
        return;
      }

      if (record == null && !isNewSession) {
        _failClosed(
          'Rekod aktiviti sesi tidak ditemui. '
          'Sila Log Masuk semula.',
        );
        return;
      }

      final lastActivityAt =
          record?.lastActivityAt ??
          _clock().toUtc();

      if (lastActivityAt.isAfter(
        _clock().toUtc(),
      )) {
        _failClosed(
          'Masa aktiviti sesi tidak sah. '
          'Sila tamatkan sesi dan '
          'Log Masuk semula.',
        );

        return;
      }

      if (record == null) {
        await SessionActivityStorage.saveActivity(
          sessionId: sessionId,
          lastActivityAt: lastActivityAt,
        );
      }

      if (!_canUseSession) {
        return;
      }

      inactivityController.start(
        lastActivityAt: lastActivityAt,
      );

      if (!_isTerminationPending &&
          !inactivityController.isExpired) {
        _isStorageReady = true;
        _errorMessage = null;
      }

      _notify();
    });
  }

  Future<void> recordActivity() {
    if (!allowsProtectedContent) {
      return Future<void>.value();
    }

    return _enqueue(() async {
      if (!allowsProtectedContent) {
        return;
      }

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      if (_isDisposed) {
        return;
      }

      if (record?.terminationPending == true) {
        _requestTermination();
        return;
      }

      if (record == null) {
        _failClosed(
          'Rekod aktiviti sesi tidak ditemui.',
        );
        return;
      }

      if (!allowsProtectedContent) {
        return;
      }

      if (!inactivityController.recordActivity()) {
        return;
      }

      final timestamp =
          inactivityController.lastActivityAt;

      if (timestamp == null) {
        _failClosed(
          'Masa aktiviti tidak dapat disahkan.',
        );
        return;
      }

      await SessionActivityStorage.saveActivity(
        sessionId: sessionId,
        lastActivityAt: timestamp,
      );
    });
  }

  Future<void> continueSession() {
    return _enqueue(() async {
      if (!_isStorageReady ||
          !_canUseSession) {
        return;
      }

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      if (_isDisposed) {
        return;
      }

      if (record?.terminationPending == true) {
        _requestTermination();
        return;
      }

      if (record == null) {
        _failClosed(
          'Rekod aktiviti sesi tidak ditemui.',
        );
        return;
      }

      sessionController.recheck();

      if (!_canUseSession) {
        return;
      }

      final continued =
          inactivityController.continueSession(
        sessionVerified: true,
      );

      if (!continued) {
        return;
      }

      final timestamp =
          inactivityController.lastActivityAt;

      if (timestamp == null) {
        _failClosed(
          'Masa aktiviti tidak dapat disahkan.',
        );
        return;
      }

      await SessionActivityStorage.saveActivity(
        sessionId: sessionId,
        lastActivityAt: timestamp,
      );
    });
  }

  Future<void> recheck() {
    if (_isDisposed || _isEnded) {
      return Future<void>.value();
    }

    sessionController.recheck();
    inactivityController.recheck();

    return _enqueue(() async {
      if (_isEnded ||
          _isTerminationPending) {
        return;
      }

      final record =
          await SessionActivityStorage.read(
        sessionId: sessionId,
      );

      if (_isDisposed) {
        return;
      }

      if (record?.terminationPending == true) {
        _requestTermination();
        return;
      }

      if (record == null ||
          !_matchesCurrentSession ||
          record.lastActivityAt.isAfter(
            _clock().toUtc(),
          )) {
        _failClosed(
          'Rekod sesi tidak dapat disahkan.',
        );
       }
    });
  }

  void _onInactivityChanged() {
    if (_isDisposed || _isEnded) {
      return;
    }

    if (inactivityController.isExpired) {
      _requestTermination();
    }
  }

  Future<void> logout() {
    _requestTermination();

    return _queue;
  }

  Future<void> retryTermination() {
    if (!_isTerminationPending ||
        _isEnded ||
        _isDisposed ||
        _isProcessing) {
      return Future<void>.value();
    }

    _requestTermination();

    return _queue;
  }

  void _requestTermination() {
    if (_isDisposed ||
        _isEnded ||
        _isProcessing) {
      return;
    }

    _isTerminationPending = true;
    _isStorageReady = false;
    _isProcessing = true;
    _errorMessage = null;

    _notify();

    unawaited(
      _enqueue(_performTermination),
    );
  }

  Future<void> _performTermination() async {
    try {
      final existsBefore = sessionExists();

      if (existsBefore == null) {
        throw StateError(
          'Session existence is unknown.',
        );
      }

      if (existsBefore) {
        if (!_matchesCurrentSession) {
          throw StateError(
            'Current session has changed.',
          );
        }

        try {
          await SessionActivityStorage
              .markTerminationPending(
            sessionId: sessionId,
            lastActivityAt:
                inactivityController.lastActivityAt ??
                    _clock().toUtc(),
  );
} catch (_) {
  // Keep access blocked and still attempt sign out
  // when persistent storage is unavailable.
}

        if (_isDisposed) {
          return;
        }

        if (!_matchesCurrentSession) {
          throw StateError(
            'Current session has changed.',
          );
        }

        await _signOutAction();
      }

      if (_isDisposed) {
        return;
      }

      if (sessionExists() != false) {
        throw StateError(
          'Session termination is not confirmed.',
        );
      }

      await SessionActivityStorage.clear(
        sessionId: sessionId,
        sessionTerminationConfirmed: true,
      );

      if (_isDisposed) {
        return;
      }

      inactivityController.stop();

      _isEnded = true;
      _isTerminationPending = false;
      _errorMessage = null;

      sessionController.recheck();
    } catch (_) {
      if (!_isDisposed) {
        _isTerminationPending = true;

        _errorMessage =
            'Sesi belum dapat ditamatkan. '
            'Akses kekal disekat. '
            'Sila cuba semula.';
      }
    } finally {
      if (!_isDisposed) {
        _isProcessing = false;
        _isStorageReady = false;

        _notify();
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;

    inactivityController.removeListener(
      _onInactivityChanged,
    );

    super.dispose();
  }
}
