enum SignOutStatus {
  idle,
  signingOut,
  signedOut,
  failed,
}

enum SignOutError {
  none,
  serviceUnavailable,
  networkError,
  timeout,
  rateLimited,
  sessionStillActive,
  unknown,
}

class SignOutResult {
  final SignOutStatus status;
  final SignOutError error;

  const SignOutResult._({
    required this.status,
    this.error = SignOutError.none,
  });

  const SignOutResult.idle()
      : this._(
          status: SignOutStatus.idle,
        );

  const SignOutResult.signingOut()
      : this._(
          status: SignOutStatus.signingOut,
        );

  const SignOutResult.signedOut()
      : this._(
          status: SignOutStatus.signedOut,
        );

  const SignOutResult.failed({
    required this.error,
  })  : assert(error != SignOutError.none),
        status = SignOutStatus.failed;

  bool get isIdle =>
      status == SignOutStatus.idle;

  bool get isSigningOut =>
      status == SignOutStatus.signingOut;

  bool get isSignedOut =>
      status == SignOutStatus.signedOut;

  bool get hasError =>
      status == SignOutStatus.failed;

  String get errorMessage {
    switch (error) {
      case SignOutError.none:
        return '';

      case SignOutError.serviceUnavailable:
        return 'Perkhidmatan tamat sesi '
            'belum bersedia. '
            'Sila cuba semula kemudian.';

      case SignOutError.networkError:
        return 'Sambungan ke pelayan gagal. '
            'Sila semak sambungan internet anda.';

      case SignOutError.timeout:
        return 'Proses tamat sesi mengambil '
            'masa terlalu lama. '
            'Sila cuba semula.';

      case SignOutError.rateLimited:
        return 'Terlalu banyak percubaan. '
            'Sila tunggu sebelum mencuba semula.';

      case SignOutError.sessionStillActive:
        return 'Sesi pengguna masih aktif. '
            'Sila cuba tamatkan sesi semula.';

      case SignOutError.unknown:
        return 'Sesi ujian tidak dapat '
            'ditamatkan. '
            'Sila cuba semula.';
    }
  }
}
