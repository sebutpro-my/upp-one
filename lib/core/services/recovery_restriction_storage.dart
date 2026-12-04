import 'package:shared_preferences/shared_preferences.dart';

class RecoveryRestrictionStorage {
  RecoveryRestrictionStorage._();

  static const String storageKey =
      'upp_one_recovery_restriction_v1';

  static Future<bool> isRestricted() async {
    try {
      final preferences =
          await SharedPreferences.getInstance();

      await preferences.reload();

      return preferences.containsKey(
        storageKey,
      );
    } catch (_) {
      // Unknown storage state must fail closed.
      return true;
    }
  }

  static Future<void> restrict() async {
    final preferences =
        await SharedPreferences.getInstance();

    final saved =
        await preferences.setBool(
      storageKey,
      true,
    );

    if (!saved) {
      throw StateError(
        'Unable to persist recovery restriction.',
      );
    }
  }

  static Future<void> clear({
    required bool? sessionExists,
  }) async {
    if (sessionExists != false) {
      throw StateError(
        'Session termination is not confirmed.',
      );
    }

    final preferences =
        await SharedPreferences.getInstance();

    await preferences.reload();

    final removed =
        await preferences.remove(
      storageKey,
    );

    if (!removed) {
      throw StateError(
        'Unable to clear recovery restriction.',
      );
    }
  }
}
