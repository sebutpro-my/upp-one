class AuthSessionInfo {
  final String userId;
  final String email;
  final DateTime? expiresAt;

  const AuthSessionInfo({
    required this.userId,
    required this.email,
    this.expiresAt,
  });

  bool get hasValidIdentity =>
      userId.trim().isNotEmpty &&
      email.trim().isNotEmpty;

  bool get hasExpiry =>
      expiresAt != null;

  bool get isExpired =>
      isExpiredAt(DateTime.now());

  bool isExpiredAt(DateTime referenceTime) {
    final expiry = expiresAt;

    if (expiry == null) {
      return true;
    }

    return !referenceTime
        .toUtc()
        .isBefore(expiry.toUtc());
  }

  bool get isActive =>
      isActiveAt(DateTime.now());

  bool isActiveAt(DateTime referenceTime) {
    return hasValidIdentity &&
        hasExpiry &&
        !isExpiredAt(referenceTime);
  }

  Duration? get remainingDuration =>
      remainingDurationAt(DateTime.now());

  Duration? remainingDurationAt(
    DateTime referenceTime,
  ) {
    final expiry = expiresAt;

    if (expiry == null) {
      return null;
    }

    final remaining = expiry
        .toUtc()
        .difference(
          referenceTime.toUtc(),
        );

    if (remaining.isNegative) {
      return Duration.zero;
    }

    return remaining;
  }
}
