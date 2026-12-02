import 'dart:async';

import '../config/supabase_config.dart';
import '../models/supabase_startup_result.dart';
import 'supabase_service.dart';

class SupabaseStartupService {
  SupabaseStartupService._();

  static const Duration defaultTimeout =
      Duration(seconds: 15);

  static final SupabaseStartupRunner _runner =
      SupabaseStartupRunner(
    isConfigured: () =>
        SupabaseConfig.isConfigured,
    isInitialized: () =>
        SupabaseService.isInitialized,
    initializer: SupabaseService.initialize,
  );

  static bool get isInitializationInProgress =>
      _runner.isInitializationInProgress;

  static bool get canRetry =>
      _runner.canRetry;

  static Future<SupabaseStartupResult> initialize({
    Duration timeout = defaultTimeout,
  }) {
    return _runner.initialize(
      timeout: timeout,
    );
  }
}

class SupabaseStartupRunner {
  final bool Function() isConfigured;

  final bool Function() isInitialized;

  final Future<void> Function() initializer;

  Future<void>? _activeInitialization;

  SupabaseStartupRunner({
    required this.isConfigured,
    required this.isInitialized,
    required this.initializer,
  });

  bool get isInitializationInProgress =>
      _activeInitialization != null;

  bool get canRetry =>
      !isInitializationInProgress;

  Future<SupabaseStartupResult> initialize({
    Duration timeout =
        SupabaseStartupService.defaultTimeout,
  }) async {
    try {
      if (isInitialized()) {
        return const SupabaseStartupResult.ready();
      }

      if (!isConfigured()) {
        return const SupabaseStartupResult.failed(
          error:
              SupabaseStartupError.invalidConfiguration,
        );
      }

      final Future<void> initialization =
          _activeInitialization ??
              _startInitialization();

      await initialization.timeout(timeout);

      if (isInitialized()) {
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

  Future<void> _startInitialization() {
    final Future<void> initialization =
        Future<void>.microtask(initializer)
            .whenComplete(() {
      _activeInitialization = null;
    });

    _activeInitialization = initialization;

    return initialization;
  }
}
