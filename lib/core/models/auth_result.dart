enum AuthStatus {
  idle,
  authenticating,
  authenticated,
  failed,
}

enum AuthError {
  none,
  invalidInput,
  invalidCredentials,
  emailNotConfirmed,
  accountUnavailable,
  serviceUnavailable,
  rateLimited,
  timeout,
  networkError,
  unknown,
}

class AuthResult {
  final AuthStatus status;

  final AuthError error;

  const AuthResult._({
    required this.status,
    this.error = AuthError.none,
  });

  const AuthResult.idle()
      : this._(
          status: AuthStatus.idle,
        );

  const AuthResult.authenticating()
      : this._(
          status: AuthStatus.authenticating,
        );

  const AuthResult.authenticated()
      : this._(
          status: AuthStatus.authenticated,
        );

  const AuthResult.failed({
    required this.error,
  })  : assert(error != AuthError.none),
        status = AuthStatus.failed;

  bool get isIdle =>
      status == AuthStatus.idle;

  bool get isAuthenticating =>
      status == AuthStatus.authenticating;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated;

  bool get hasError =>
      status == AuthStatus.failed;

  String get errorMessage {
    switch (error) {
      case AuthError.none:
        return '';

      case AuthError.invalidInput:
        return 'Sila semak alamat e-mel '
            'dan kata laluan anda.';

      case AuthError.invalidCredentials:
        return 'Alamat e-mel atau kata laluan '
            'tidak tepat. Sila cuba semula.';

      case AuthError.emailNotConfirmed:
        return 'Akaun anda belum dapat '
            'disahkan. Sila hubungi '
            'pentadbir sistem.';

      case AuthError.accountUnavailable:
        return 'Akaun tidak dapat digunakan. '
            'Sila hubungi pentadbir sistem.';

      case AuthError.serviceUnavailable:
        return 'Perkhidmatan Log Masuk '
            'belum bersedia. '
            'Sila cuba semula kemudian.';

      case AuthError.rateLimited:
        return 'Terlalu banyak percubaan '
            'Log Masuk. Sila tunggu '
            'sebelum mencuba semula.';

      case AuthError.timeout:
        return 'Proses Log Masuk mengambil '
            'masa terlalu lama. '
            'Sila cuba semula.';

      case AuthError.networkError:
        return 'Sambungan ke pelayan gagal. '
            'Sila semak sambungan internet anda.';

      case AuthError.unknown:
        return 'Ralat Log Masuk tidak dijangka '
            'berlaku. Sila cuba semula.';
    }
  }
}
