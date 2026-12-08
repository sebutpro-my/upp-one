enum RecoveryLinkStatus {
  absent,
  validFormat,
  invalid,
}

class RecoveryLinkResult {
  final RecoveryLinkStatus status;
  final String? tokenHash;
  final bool isInvitation;

  const RecoveryLinkResult._({
    required this.status,
    this.tokenHash,
    this.isInvitation = false,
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

  static const String allowedPath = '/upp-one/';

  static bool _hasInvitationFields(
    Map<String, List<String>> parameters,
  ) => parameters.containsKey('invitation') ||
      parameters.containsKey('invitation_token');

  static bool _hasRecoveryFields(
    Map<String, List<String>> parameters,
  ) => parameters.containsKey('recovery') ||
      parameters.containsKey('recovery_token');

  static bool _isAllowedLocation(Uri uri) =>
      uri.scheme == 'https' &&
      uri.host == allowedHost &&
      uri.path == allowedPath &&
      uri.userInfo.isEmpty &&
      uri.port == 443;

  static RecoveryLinkResult _invalid({
    bool isInvitation = false,
  }) => RecoveryLinkResult._(
    status: RecoveryLinkStatus.invalid,
    isInvitation: isInvitation,
  );

  static RecoveryLinkResult _parseFields(
    Map<String, List<String>> parameters, {
    required bool isInvitation,
  }) {
    if (parameters.length != 2) {
      return _invalid(isInvitation: isInvitation);
    }
    final flags = parameters[
      isInvitation ? 'invitation' : 'recovery'
    ];
    final tokens = parameters[
      isInvitation ? 'invitation_token' : 'recovery_token'
    ];
    if (flags == null || flags.length != 1 ||
        flags.single != 'true' ||
        tokens == null || tokens.length != 1) {
      return _invalid(isInvitation: isInvitation);
    }
    final token = tokens.single;
    if (token.length < 16 || token.length > 512 ||
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(token)) {
      return _invalid(isInvitation: isInvitation);
    }
    return RecoveryLinkResult._(
      status: RecoveryLinkStatus.validFormat,
      tokenHash: token,
      isInvitation: isInvitation,
    );
  }

  static RecoveryLinkResult parse(Uri uri) {
    try {
      final query = uri.queryParametersAll;
      // Invitation tokens must stay in the fragment: unlike query
      // parameters, fragments are not sent to the static web host.
      final fragment = uri.fragment.isEmpty
          ? const <String, List<String>>{}
          : Uri(query: uri.fragment).queryParametersAll;
      final invitation = _hasInvitationFields(query) ||
          _hasInvitationFields(fragment);
      if (invitation) {
        if (!_isAllowedLocation(uri) || uri.hasQuery ||
            !_hasInvitationFields(fragment)) {
          return _invalid(isInvitation: true);
        }
        return _parseFields(fragment, isInvitation: true);
      }
      if (!_hasRecoveryFields(query)) {
        return const RecoveryLinkResult._(
          status: RecoveryLinkStatus.absent,
        );
      }
      // Preserve the existing official password-recovery URL contract.
      if (!_isAllowedLocation(uri) || uri.fragment.isNotEmpty) {
        return _invalid();
      }
      return _parseFields(query, isInvitation: false);
    } catch (_) {
      return _invalid();
    }
  }
}
