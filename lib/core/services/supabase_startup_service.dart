import 'dart:async';

import '../config/supabase_config.dart';
import '../models/supabase_startup_result.dart';
import 'supabase_service.dart';

class SupabaseStartupService {
  SupabaseStartupService._();

  static const Duration defaultTimeout =
      Duration(seconds: 15);

  static Future<void>? _activeInitialization;

  static bool get isInitializationInProgress =>
      _activeInitialization != null;

  static bool get canRetry =>
      !isInitializationInProgress;

  static Future<SupabaseStartupResult> initialize({
    Duration timeout = defaultTimeout,
  }) async {
    if (SupabaseService.isInitialized) {
      return const SupabaseStartupResult.ready();
    }

    if (!SupabaseConfig.isConfigured) {
      return const SupabaseStartupResult.failed(
        error:
            SupabaseStartupError.invalidConfiguration,
      );
    }

    try {
      final Future<void> initialization =
          _activeInitialization ??=
              _initializeAndTrack();

      await initialization.timeout(timeout);

      if (SupabaseService.isInitialized) {
        return const SupabaseStartupResult.ready();
      }

      return const SupabaseStartupResult.failed(
        error:
            SupabaseStartupError.initializationFailed,
      );
    } on TimeoutException {
      return const SupabaseStartupResult.failed(
        error: SupabaseStartupError.timeout,
      );
    } on Exception {
      return const SupabaseStartupResult.failed(
        error:
            SupabaseStartupError.initializationFailed,
      );
    } catch (_) {
      return const SupabaseStartupResult.failed(
        error: SupabaseStartupError.unknown,
      );
    }
  }

  static Future<void> _initializeAndTrack() async {
    try {
      await SupabaseService.initialize();
    } finally {
      _activeInitialization = null;
    }
  }
}
