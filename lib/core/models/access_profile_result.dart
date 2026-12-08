import 'user_access_profile.dart';

enum AccessProfileStatus {
  idle,
  loading,
  ready,
  denied,
  failed,
}

enum AccessProfileError {
  none,
  unauthenticated,
  recoveryRestricted,
  missingProfile,
  identityMismatch,
  inactiveAccount,
  missingRoles,
  invalidData,
  serviceUnavailable,
  sessionChanged,
  timeout,
  requestFailed,
}

class AccessProfileResult {
  final AccessProfileStatus status;

  final AccessProfileError error;

  final UserAccessProfile? profile;

  final bool isPendingActivation;

  const AccessProfileResult._({
    required this.status,
    this.error = AccessProfileError.none,
    this.profile,
    this.isPendingActivation = false,
  });

  const AccessProfileResult.idle()
      : this._(
          status: AccessProfileStatus.idle,
        );

  const AccessProfileResult.loading()
      : this._(
          status: AccessProfileStatus.loading,
        );

  factory AccessProfileResult.ready(
    UserAccessProfile profile,
  ) {
    if (!profile.isEligibleForAccess) {
      throw ArgumentError(
        'Access profile is not eligible.',
      );
    }

    return AccessProfileResult._(
      status: AccessProfileStatus.ready,
      profile: profile,
    );
  }

  const AccessProfileResult.denied({
    required AccessProfileError error,
    bool isPendingActivation = false,
  }) : this._(
          status: AccessProfileStatus.denied,
          error: error,
          isPendingActivation: isPendingActivation,
        );

  const AccessProfileResult.failed({
    required AccessProfileError error,
  }) : this._(
          status: AccessProfileStatus.failed,
          error: error,
        );

  bool get isIdle =>
      status == AccessProfileStatus.idle;

  bool get isLoading =>
      status == AccessProfileStatus.loading;

  bool get isReady =>
      status == AccessProfileStatus.ready &&
      profile?.isEligibleForAccess == true;

  bool get isDenied =>
      status == AccessProfileStatus.denied;

  bool get hasError =>
      isDenied ||
      status == AccessProfileStatus.failed;

  String get message {
    switch (error) {
      case AccessProfileError.none:
        return isReady
            ? 'Profil akses telah disahkan.'
            : 'Profil akses sedang disemak.';

      case AccessProfileError.unauthenticated:
        return 'Sila Log Masuk terlebih dahulu.';

      case AccessProfileError.recoveryRestricted:
        return 'Akses tidak dibenarkan '
            'semasa pemulihan kata laluan.';

      case AccessProfileError.missingProfile:
        return 'Profil akses anda belum '
            'didaftarkan. Hubungi pentadbir.';

      case AccessProfileError.identityMismatch:
        return 'Identiti profil akses '
            'tidak sepadan.';

      case AccessProfileError.inactiveAccount:
        if (isPendingActivation) {
          return 'Akaun anda sedang menunggu pengaktifan oleh pentadbir. '
              'Akses dashboard belum dibenarkan.';
        }
        return 'Akaun anda tidak aktif. '
            'Hubungi pentadbir.';

      case AccessProfileError.missingRoles:
        return 'Peranan pengguna belum '
            'ditetapkan. Hubungi pentadbir.';

      case AccessProfileError.invalidData:
        return 'Maklumat profil akses '
            'tidak dapat disahkan.';

      case AccessProfileError.serviceUnavailable:
        return 'Perkhidmatan profil akses '
            'tidak tersedia.';

      case AccessProfileError.sessionChanged:
        return 'Sesi pengguna telah berubah. '
            'Sila Log Masuk semula.';

      case AccessProfileError.timeout:
        return 'Semakan profil akses '
            'melebihi tempoh masa.';

      case AccessProfileError.requestFailed:
        return 'Profil akses tidak dapat '
            'diperoleh. Sila cuba semula.';
    }
  }
}
