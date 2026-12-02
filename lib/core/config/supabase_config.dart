class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String publishableKey =
      String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: '',
  );

  static bool get isConfigured =>
      isValidConfiguration(
        projectUrl: url,
        apiKey: publishableKey,
      );

  static bool isValidConfiguration({
    required String projectUrl,
    required String apiKey,
  }) {
    if (projectUrl.isEmpty || apiKey.isEmpty) {
      return false;
    }

    if (projectUrl.trim() != projectUrl ||
        apiKey.trim() != apiKey) {
      return false;
    }

    final Uri? uri = Uri.tryParse(projectUrl);

    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.host.endsWith('.supabase.co') ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return false;
    }

    if (!apiKey.startsWith('sb_publishable_') ||
        apiKey.length <= 'sb_publishable_'.length ||
        apiKey.contains(RegExp(r'\s'))) {
      return false;
    }

    return true;
  }
}
