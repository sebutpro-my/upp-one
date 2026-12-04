enum PasswordRecoveryStatus {
  idle,
  submitting,
  submitted,
  failed,
}

enum PasswordRecoveryError {
  none,
  invalidInput,
  serviceUnavailable,
  rateLimited,
  networkError,
  timeout,
  unknown,
}

class PasswordRecoveryResult {
  final PasswordRecoveryStatus status;

  final PasswordRecoveryError error;

  const PasswordRecoveryResult._({
    required this.status,
    this.error = PasswordRecoveryError.none,
  });

  const PasswordRecoveryResult.idle()
      : this._(
          status: PasswordRecoveryStatus.idle,
        );

  const PasswordRecoveryResult.submitting()
      : this._(
          status:
              PasswordRecoveryStatus.submitting,
        );

  const PasswordRecoveryResult.submitted()
      : this._(
          status:
              PasswordRecoveryStatus.submitted,
        );

  const PasswordRecoveryResult.failed({
    required this.error,
  })  : assert(
          error != PasswordRecoveryError.none,
        ),
        status = PasswordRecoveryStatus.failed;

  bool get isIdle =>
      status == PasswordRecoveryStatus.idle;

  bool get isSubmitting =>
      status ==
      PasswordRecoveryStatus.submitting;

  bool get isSubmitted =>
      status ==
      PasswordRecoveryStatus.submitted;

  bool get hasError =>
      status == PasswordRecoveryStatus.failed;

  String get successMessage =>
      'Jika alamat e-mel tersebut berdaftar, '
      'arahan pemulihan kata laluan akan '
      'dihantar. Sila semak peti masuk '
      'dan folder spam anda.';

  String get errorMessage {
    switch (error) {
      case PasswordRecoveryError.none:
        return '';

      case PasswordRecoveryError.invalidInput:
        return 'Sila masukkan alamat '
            'e-mel yang sah.';

      case PasswordRecoveryError
            .serviceUnavailable:
        return 'Perkhidmatan pemulihan '
            'kata laluan belum tersedia. '
            'Sila cuba semula kemudian.';

      case PasswordRecoveryError.rateLimited:
        return 'Terlalu banyak permohonan. '
            'Sila tunggu sebelum '
            'mencuba semula.';

      case PasswordRecoveryError.networkError:
        return 'Sambungan ke pelayan gagal. '
            'Sila semak sambungan internet.';

      case PasswordRecoveryError.timeout:
        return 'Permohonan mengambil masa '
            'terlalu lama. Sila semak '
            'e-mel sebelum mencuba semula.';

      case PasswordRecoveryError.unknown:
        return 'Permohonan tidak dapat '
            'diproses. Sila cuba semula '
            'kemudian.';
    }
  }
}
