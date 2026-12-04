enum RecoveryLinkStatus {
  absent,
  validFormat,
  invalid,
}

class RecoveryLinkResult {
  final RecoveryLinkStatus status;

  final String? tokenHash;

  const RecoveryLinkResult._({
    required this.status,
    this.tokenHash,
  });

  bool get requiresRestriction =>
      status != RecoveryLinkStatus.absent;

  bool get canVerify =>
      status == RecoveryLinkStatus.validFormat &&
      tokenHash != null;
}

class RecoveryLinkParser {
  RecoveryLinkParser._();

  static const String allowedHost =
      'sebutpro-my.github.io';

  static const String allowedPath =
      '/upp-one/';

  static RecoveryLinkResult parse(Uri uri) {
    try {
      final parameters =
          uri.queryParametersAll;

      final hasRecoveryParameters =
          parameters.containsKey('recovery') ||
          parameters.containsKey('recovery_token');

      if (!hasRecoveryParameters) {
        return const RecoveryLinkResult._(
          status: RecoveryLinkStatus.absent,
        );
      }

      if (uri.scheme != 'https' ||
          uri.host != allowedHost ||
          uri.path != allowedPath ||
          uri.userInfo.isNotEmpty ||
          uri.port != 443 ||
          uri.fragment.isNotEmpty) {
        return const RecoveryLinkResult._(
          status: RecoveryLinkStatus.invalid,
        );
      }

      if (parameters.length != 2) {
        return const RecoveryLinkResult._(
          status: RecoveryLinkStatus.invalid,
        );
      }

      final recovery =
          parameters['recovery'];

      final tokens =
          parameters['recovery_token'];

      if (recovery == null ||
          recovery.length != 1 ||
          recovery.single != 'true' ||
          tokens == null ||
          tokens.length != 1) {
        return const RecoveryLinkResult._(
          status: RecoveryLinkStatus.invalid,
        );
      }

      final token = tokens.single;

      if (token.length < 16 ||
          token.length > 512 ||
          !RegExp(
            r'^[a-zA-Z0-9_-]+$',
          ).hasMatch(token)) {
        return const RecoveryLinkResult._(
          status: RecoveryLinkStatus.invalid,
        );
      }

      return RecoveryLinkResult._(
        status: RecoveryLinkStatus.validFormat,
        tokenHash: token,
      );
    } catch (_) {
      return const RecoveryLinkResult._(
        status: RecoveryLinkStatus.invalid,
      );
    }
  }
}
