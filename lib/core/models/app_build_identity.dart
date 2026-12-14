
class AppBuildIdentity {
  const AppBuildIdentity({
    required this.commitSha,
    required this.buildTimestamp,
    required this.buildId,
  });

  final String commitSha;
  final String buildTimestamp;
  final String buildId;

  static const current = AppBuildIdentity(
    commitSha: String.fromEnvironment(
      'APP_COMMIT_SHA',
      defaultValue: '',
    ),
    buildTimestamp: String.fromEnvironment(
      'APP_BUILD_TIMESTAMP',
      defaultValue: '',
    ),
    buildId: String.fromEnvironment(
      'APP_BUILD_ID',
      defaultValue: '',
    ),
  );

  bool get isConfigured =>
      commitSha.isNotEmpty &&
      buildTimestamp.isNotEmpty &&
      buildId.isNotEmpty;

  bool get hasValidCommitSha =>
      RegExp(r'^[0-9a-f]{40}$').hasMatch(commitSha);

  DateTime? get buildDateTime {
    if (!RegExp(
      r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$',
    ).hasMatch(buildTimestamp)) {
      return null;
    }

    final parsed = DateTime.tryParse(buildTimestamp);

    if (parsed == null || !parsed.isUtc) {
      return null;
    }

    final normalized = parsed
        .toIso8601String()
        .replaceFirst('.000Z', 'Z');

    return normalized == buildTimestamp ? parsed : null;
  }

  bool get hasValidBuildId {
    if (!hasValidCommitSha) {
      return false;
    }

    return RegExp(
      '^$commitSha-[1-9][0-9]*-[1-9][0-9]*' r'$',
    ).hasMatch(buildId);
  }

  bool get isValid =>
      isConfigured &&
      hasValidCommitSha &&
      buildDateTime != null &&
      hasValidBuildId;

  String get shortCommitSha {
    if (!hasValidCommitSha) {
      return 'unknown';
    }

    return commitSha.substring(0, 7);
  }

  String get displayBuildId {
    if (!isValid) {
      return 'Local / Development Build';
    }

    return buildId;
  }
}
