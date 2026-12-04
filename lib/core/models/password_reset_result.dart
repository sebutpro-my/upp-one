enum PasswordResetStatus {
  idle,
  updating,
  terminating,
  completed,
  failed,
  blocked,
}

enum PasswordResetError {
  none,
  invalidPassword,
  invalidRecoverySession,
  updateFailed,
  terminationFailed,
}

class PasswordResetResult {
  final PasswordResetStatus status;

  final PasswordResetError error;

  const PasswordResetResult({
    required this.status,
    this.error = PasswordResetError.none,
  });

  bool get isProcessing =>
      status == PasswordResetStatus.updating ||
      status == PasswordResetStatus.terminating;

  bool get isCompleted =>
      status == PasswordResetStatus.completed;

  bool get isBlocked =>
      status == PasswordResetStatus.blocked;

  bool get hasError =>
      error != PasswordResetError.none;

  String get message {
    switch (error) {
      case PasswordResetError.invalidPassword:
        return 'Kata laluan tidak memenuhi '
            'polisi keselamatan UPP ONE.';

      case PasswordResetError.invalidRecoverySession:
        return 'Sesi pemulihan tidak sah '
            'atau telah tamat tempoh. '
            'Sila dapatkan pautan baharu.';

      case PasswordResetError.updateFailed:
        return 'Kata laluan tidak dapat '
            'dikemas kini. '
            'Sila cuba semula.';

      case PasswordResetError.terminationFailed:
        return 'Sesi pemulihan belum dapat '
            'ditamatkan. Akses kekal disekat. '
            'Sila cuba semula.';

      case PasswordResetError.none:
        break;
    }

    switch (status) {
      case PasswordResetStatus.idle:
        return '';

      case PasswordResetStatus.updating:
        return 'Kata laluan sedang dikemas kini.';

      case PasswordResetStatus.terminating:
        return 'Sesi pemulihan sedang ditamatkan.';

      case PasswordResetStatus.completed:
        return 'Kata laluan berjaya dikemas kini. '
            'Sila Log Masuk semula.';

      case PasswordResetStatus.failed:
        return 'Permohonan tidak dapat diproses.';

      case PasswordResetStatus.blocked:
        return 'Akses sesi pemulihan disekat.';
    }
  }
}
