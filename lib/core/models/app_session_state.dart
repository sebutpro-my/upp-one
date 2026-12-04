import 'auth_session_info.dart';

enum AppSessionStatus {
  checking,
  unauthenticated,
  active,
  warning,
  ending,
  unavailable,
}

enum SessionEndReason {
  none,
  manualLogout,
  inactivityTimeout,
  sessionExpired,
  authStateChanged,
  invalidSession,
  verificationUnavailable,
}

class AppSessionState {
  final AppSessionStatus status;

  final SessionEndReason reason;

  final AuthSessionInfo? session;

  const AppSessionState._({
    required this.status,
    this.reason = SessionEndReason.none,
    this.session,
  });

  const AppSessionState.checking()
      : this._(
          status: AppSessionStatus.checking,
        );

  const AppSessionState.unauthenticated({
    SessionEndReason reason =
        SessionEndReason.none,
  }) : this._(
          status:
              AppSessionStatus.unauthenticated,
          reason: reason,
        );

  factory AppSessionState.active({
    required AuthSessionInfo session,
    required DateTime referenceTime,
  }) {
    if (!session.isActiveAt(referenceTime)) {
      return const AppSessionState.unavailable(
        reason: SessionEndReason.invalidSession,
      );
    }

    return AppSessionState._(
      status: AppSessionStatus.active,
      session: session,
    );
  }

  factory AppSessionState.warning({
    required AuthSessionInfo session,
    required DateTime referenceTime,
  }) {
    if (!session.isActiveAt(referenceTime)) {
      return const AppSessionState.unavailable(
        reason: SessionEndReason.invalidSession,
      );
    }

    return AppSessionState._(
      status: AppSessionStatus.warning,
      session: session,
    );
  }

  const AppSessionState.ending({
    required SessionEndReason reason,
  }) : this._(
          status: AppSessionStatus.ending,
          reason: reason,
        );

  const AppSessionState.unavailable({
    SessionEndReason reason =
        SessionEndReason.verificationUnavailable,
  }) : this._(
          status: AppSessionStatus.unavailable,
          reason: reason,
        );

  bool get isChecking =>
      status == AppSessionStatus.checking;

  bool get isUnauthenticated =>
      status == AppSessionStatus.unauthenticated;

  bool get isActive =>
      status == AppSessionStatus.active;

  bool get isWarning =>
      status == AppSessionStatus.warning;

  bool get isEnding =>
      status == AppSessionStatus.ending;

  bool get isUnavailable =>
      status == AppSessionStatus.unavailable;

  bool allowsProtectedContentAt(
    DateTime referenceTime,
  ) {
    final currentSession = session;

    return isActive &&
        currentSession != null &&
        currentSession.isActiveAt(referenceTime);
  }

  bool get allowsProtectedContent =>
      allowsProtectedContentAt(DateTime.now());

  String get message {
    switch (reason) {
      case SessionEndReason.manualLogout:
        return 'Anda telah Log Keluar.';

      case SessionEndReason.inactivityTimeout:
        return 'Sesi ditamatkan kerana '
            'tiada aktiviti pengguna. '
            'Sila Log Masuk semula.';

      case SessionEndReason.sessionExpired:
        return 'Sesi pengguna telah tamat tempoh. '
            'Sila Log Masuk semula.';

      case SessionEndReason.authStateChanged:
        return 'Keadaan autentikasi telah berubah. '
            'Sila sahkan semula sesi anda.';

      case SessionEndReason.invalidSession:
        return 'Sesi pengguna tidak sah. '
            'Sila sahkan semula sesi anda.';

      case SessionEndReason.verificationUnavailable:
        return 'Sesi pengguna tidak dapat disahkan. '
            'Sila cuba semula.';

      case SessionEndReason.none:
        return '';
    }
  }
}
