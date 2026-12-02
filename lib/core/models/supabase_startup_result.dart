enum SupabaseStartupStatus {
  idle,
  initializing,
  ready,
  failed,
}

enum SupabaseStartupError {
  none,
  invalidConfiguration,
  timeout,
  initializationFailed,
  unknown,
}

class SupabaseStartupResult {
  final SupabaseStartupStatus status;
  final SupabaseStartupError error;

  const SupabaseStartupResult._({
    required this.status,
    this.error = SupabaseStartupError.none,
  });

  const SupabaseStartupResult.idle()
      : this._(
          status: SupabaseStartupStatus.idle,
        );

  const SupabaseStartupResult.initializing()
      : this._(
          status:
              SupabaseStartupStatus.initializing,
        );

  const SupabaseStartupResult.ready()
      : this._(
          status: SupabaseStartupStatus.ready,
        );

  const SupabaseStartupResult.failed({
    required SupabaseStartupError error,
  })  : assert(error != SupabaseStartupError.none),
        this._(
          status: SupabaseStartupStatus.failed,
          error: error,
        );

  bool get isReady =>
      status == SupabaseStartupStatus.ready;

  bool get isInitializing =>
      status ==
      SupabaseStartupStatus.initializing;

  bool get hasError =>
      status == SupabaseStartupStatus.failed;

  bool get canRetry =>
      hasError &&
      error !=
          SupabaseStartupError.invalidConfiguration;

  String get errorMessage {
    switch (error) {
      case SupabaseStartupError.none:
        return '';

      case SupabaseStartupError
            .invalidConfiguration:
        return 'Konfigurasi sistem tidak sah. '
            'Sila hubungi pentadbir sistem.';

      case SupabaseStartupError.timeout:
        return 'Sistem mengambil masa terlalu lama '
            'untuk dimulakan. Sila cuba semula.';

      case SupabaseStartupError
            .initializationFailed:
        return 'UPP ONE tidak dapat dimulakan. '
            'Sila cuba semula.';

      case SupabaseStartupError.unknown:
        return 'Ralat sistem tidak dijangka berlaku. '
            'Sila cuba semula.';
    }
  }
}
