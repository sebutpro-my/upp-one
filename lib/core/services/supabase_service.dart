import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import 'recovery_session_service.dart';

class SupabaseService {
  SupabaseService._();

  static bool _isInitialized = false;

  static Future<void>? _initializationFuture;

  static final RecoverySessionService
      recoverySession = RecoverySessionService();

  static bool get isInitialized =>
      _isInitialized;

  static SupabaseClient get client {
    if (!_isInitialized) {
      throw StateError(
        'Supabase has not been initialized.',
      );
    }

    return Supabase.instance.client;
  }

  static Future<void> initialize() async {
    if (_isInitialized) {
      return;
    }

    if (!SupabaseConfig.isConfigured) {
      throw StateError(
        'Supabase configuration is missing or invalid.',
      );
    }

    final Future<void> future =
        _initializationFuture ??= _initializeSdk();

    try {
      await future;
    } finally {
      if (identical(
        _initializationFuture,
        future,
      )) {
        _initializationFuture = null;
      }
    }
  }

  static Future<void> _initializeSdk() async {
    final startupUri = Uri.base;

    await recoverySession.prepare(
      startupUri,
    );

    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey:
          SupabaseConfig.publishableKey,
    );

    _isInitialized = true;

    await recoverySession.attach(
      Supabase.instance.client,
   );
  }
}
