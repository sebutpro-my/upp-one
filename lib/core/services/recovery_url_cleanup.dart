import 'recovery_session_guard.dart';

import 'recovery_url_cleanup_stub.dart'
    if (dart.library.js_interop)
        'recovery_url_cleanup_web.dart'
    as platform;

class RecoveryUrlCleanup {
  RecoveryUrlCleanup._();

  static const String cleanPath =
      '/upp-one/';

  static bool requiresCleanup(Uri uri) {
    return RecoverySessionGuard.hasRecoveryLink(
      uri,
    );
  }

  static bool isAllowedOrigin(Uri uri) {
    return uri.scheme == 'https' &&
        uri.host == 'sebutpro-my.github.io' &&
        uri.port == 443 &&
        uri.path == cleanPath &&
        uri.userInfo.isEmpty;
  }

  static void clean({
    required Uri startupUri,
    required bool restrictionPersisted,
    void Function(String path)? replaceAction,
  }) {
    if (!requiresCleanup(startupUri)) {
      return;
    }

    if (!restrictionPersisted) {
      throw StateError(
        'Recovery restriction is not persisted.',
      );
    }

    if (!isAllowedOrigin(startupUri)) {
      throw StateError(
        'Recovery URL origin is invalid.',
      );
    }

    final action =
        replaceAction ?? platform.replaceUrl;

    action(cleanPath);
  }
}
