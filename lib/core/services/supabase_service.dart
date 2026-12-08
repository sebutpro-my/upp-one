import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import 'recovery_session_service.dart';
import 'recovery_link_parser.dart';

class SupabaseService {
  SupabaseService._();

  static bool _isInitialized = false;

  static Future<void>? _initializationFuture;

  static Uri? _capturedStartupUri;

  static bool _invitationLaunch = false;

  static bool get invitationLaunch => _invitationLaunch;

  static void captureStartupUri(Uri uri) {
    if (_isInitialized || _capturedStartupUri != null) return;
    _capturedStartupUri = uri;
    _invitationLaunch = RecoveryLinkParser.parse(uri).isInvitation;
  }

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
    final startupUri = _capturedStartupUri ?? Uri.base;

    await recoverySession.prepare(
      startupUri,
    );
    _capturedStartupUri = null;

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
