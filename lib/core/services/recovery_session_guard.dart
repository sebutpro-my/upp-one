enum RecoveryAccessState {
  normal,
  awaitingVerification,
  verifiedRecovery,
  blocked,
}

class RecoverySessionGuard {
  RecoveryAccessState _state =
      RecoveryAccessState.normal;

  String? _verifiedSessionId;

  RecoveryAccessState get state => _state;

  String? get verifiedSessionId =>
      _verifiedSessionId;

  bool get blocksNormalAccess =>
      _state != RecoveryAccessState.normal;

  static bool hasRecoveryLink(
    Uri uri,
  ) {
    try {
      if (_containsAuthParameters(
        uri.queryParameters,
      )) {
        return true;
      }

      final fragment = uri.fragment;

      if (fragment.isEmpty) {
        return false;
      }

      final queryIndex =
          fragment.indexOf('?');

      final parameters = queryIndex >= 0
          ? fragment.substring(queryIndex + 1)
          : fragment;

      return _containsAuthParameters(
        Uri.splitQueryString(parameters),
      );
    } catch (_) {
      // Ambiguous authentication URLs
      // must not grant normal access.
      return true;
    }
  }

  static bool _containsAuthParameters(
    Map<String, String> parameters,
  ) {
    final type =
        parameters['type']?.toLowerCase();

    final recovery =
        parameters['recovery']?.toLowerCase();

    return type == 'recovery' ||
        type == 'invite' ||
        parameters.containsKey('invitation') ||
        parameters.containsKey('invitation_token') ||
        recovery == 'true' ||
        recovery == '1' ||
        parameters.containsKey('code') ||
        parameters.containsKey('token_hash') ||
        parameters.containsKey('recovery_token') ||
        parameters.containsKey('access_token') ||
        parameters.containsKey('refresh_token') ||
        parameters.containsKey('error') ||
        parameters.containsKey('error_code') ||
        parameters.containsKey(
          'error_description',
        );
  }

  void inspectStartupUri(Uri uri) {
    if (hasRecoveryLink(uri)) {
      requireRecoveryVerification();
    }
  }

  void requireRecoveryVerification() {
    _verifiedSessionId = null;

    _state =
        RecoveryAccessState
            .awaitingVerification;
  }

  void restoreRestriction() {
    _verifiedSessionId = null;

    _state = RecoveryAccessState.blocked;
  }

  bool acceptVerifiedRecovery({
    required String? sessionId,
    required bool verifiedByAuthProvider,
    required bool sessionIsValid,
  }) {
    if (!verifiedByAuthProvider ||
        !sessionIsValid ||
        sessionId == null ||
        sessionId.trim().isEmpty) {
      block();

      return false;
    }

    _verifiedSessionId = sessionId;

    _state =
        RecoveryAccessState.verifiedRecovery;

    return true;
  }

  bool allowsPasswordUpdate({
    required String? currentSessionId,
    required bool sessionIsValid,
  }) {
    return
        _state ==
            RecoveryAccessState.verifiedRecovery &&
        _verifiedSessionId != null &&
        _verifiedSessionId == currentSessionId &&
        sessionIsValid;
  }

  void recheck({
    required String? currentSessionId,
    required bool sessionIsValid,
  }) {
    if (_state !=
        RecoveryAccessState.verifiedRecovery) {
      return;
    }

    if (!allowsPasswordUpdate(
      currentSessionId: currentSessionId,
      sessionIsValid: sessionIsValid,
    )) {
      block();
    }
  }

  void block() {
    _verifiedSessionId = null;

    _state = RecoveryAccessState.blocked;
  }

  bool clearAfterTermination({
    required bool? sessionExists,
  }) {
    if (sessionExists != false) {
      block();

      return false;
    }

    _verifiedSessionId = null;

    _state = RecoveryAccessState.normal;

    return true;
  }
}
