import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models/auth_result.dart';
import '../core/models/auth_session_info.dart';
import '../core/models/sign_out_result.dart';
import '../core/models/supabase_startup_result.dart';
import '../core/services/supabase_service.dart';

import 'splash_page.dart';
import 'login_page.dart';
import 'startup_error_page.dart';
import 'authentication_session_page.dart';

class AppStartupPage extends StatefulWidget {
  final bool isThemeReady;
  final bool isSupabaseReady;
  final bool hasSupabaseError;

  final SupabaseStartupResult? startupResult;

  final VoidCallback? onRetry;
  final bool isRetrying;

  final VoidCallback onToggleTheme;

  final Duration splashDuration;

  final bool enableAuthenticationFlow;

  final Future<AuthResult> Function({
    required String email,
    required String password,
  })? authenticator;

  final AuthSessionInfo? Function()?
      sessionProvider;

  final bool? Function()?
      sessionExists;

  final Future<SignOutResult> Function()?
      signOutAction;

  const AppStartupPage({
    super.key,
    required this.isThemeReady,
    required this.onToggleTheme,
    this.isSupabaseReady = true,
    this.hasSupabaseError = false,
    this.startupResult,
    this.onRetry,
    this.isRetrying = false,
    this.splashDuration =
        const Duration(seconds: 2),
    this.enableAuthenticationFlow = false,
    this.authenticator,
    this.sessionProvider,
    this.sessionExists,
    this.signOutAction,
  });

  @override
  State<AppStartupPage> createState() =>
      _AppStartupPageState();
}

class _AppStartupPageState
    extends State<AppStartupPage> {
  Timer? _splashTimer;

  bool _minimumDurationElapsed = false;

  bool _showLogin = false;

  bool _showAuthenticationSession = false;

  bool get _isSupabaseReady =>
      widget.startupResult?.isReady ??
      widget.isSupabaseReady;

  bool get _hasSupabaseError =>
      widget.startupResult?.hasError ??
      widget.hasSupabaseError;

  @override
  void initState() {
    super.initState();

    _startSplashTimer();
  }

  void _startSplashTimer() {
    _splashTimer = Timer(
      widget.splashDuration,
      () {
        if (!mounted) {
          return;
        }

        _minimumDurationElapsed = true;

        _completeStartupIfReady();
      },
    );
  }

  @override
  void didUpdateWidget(
    covariant AppStartupPage oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (!widget.enableAuthenticationFlow ||
        _hasSupabaseError ||
        !_isSupabaseReady) {
      _showAuthenticationSession = false;
    }

    _completeStartupIfReady();
  }

  bool? _readSessionExists() {
    try {
      final provider =
          widget.sessionExists;

      if (provider != null) {
        return provider();
      }

      if (!SupabaseService.isInitialized) {
        return null;
      }

      return SupabaseService
              .client.auth.currentSession !=
          null;
    } catch (_) {
      return null;
    }
  }

  void _completeStartupIfReady() {
    if (!mounted || _showLogin) {
      return;
    }

    if (!_minimumDurationElapsed ||
        !widget.isThemeReady ||
        !_isSupabaseReady ||
        _hasSupabaseError) {
      return;
    }

    bool requiresSessionCheck = false;

    if (widget.enableAuthenticationFlow) {
      requiresSessionCheck =
          _readSessionExists() != false;
    }

    setState(() {
      _showLogin = true;

      _showAuthenticationSession =
          requiresSessionCheck;
    });
  }

  void _handleAuthenticated() {
    if (!mounted ||
        !widget.enableAuthenticationFlow ||
        !_isSupabaseReady ||
        _hasSupabaseError ||
        _showAuthenticationSession) {
      return;
    }

    setState(() {
      _showAuthenticationSession = true;
    });
  }

    void _handleSessionEnded() {
    if (!mounted ||
        !_showAuthenticationSession) {
      return;
    }

    // AuthenticationSessionPage has already
    // confirmed that the local session is absent
    // before invoking this callback.

    setState(() {
      _showAuthenticationSession = false;
    });
  }
  
  @override
  void dispose() {
    _splashTimer?.cancel();

    super.dispose();
  }

  Widget _buildStartupError() {
    final result = widget.startupResult ??
        const SupabaseStartupResult.failed(
          error: SupabaseStartupError
              .initializationFailed,
        );

    return StartupErrorPage(
      key: const Key(
        'startup_error_page',
      ),
      result: result,
      onRetry: widget.onRetry,
      isRetrying: widget.isRetrying,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hasSupabaseError) {
      return _buildStartupError();
    }

    if (!_showLogin ||
        !_isSupabaseReady) {
      return const SplashPage(
        key: Key(
          'startup_splash_page',
        ),
      );
    }

    if (widget.enableAuthenticationFlow &&
        _showAuthenticationSession) {
      return AuthenticationSessionPage(
        key: const Key(
          'startup_authentication_session_page',
        ),
        onToggleTheme:
            widget.onToggleTheme,
        onSessionEnded:
            _handleSessionEnded,
        sessionProvider:
            widget.sessionProvider,
        sessionExists:
            widget.sessionExists,
        signOutAction:
            widget.signOutAction,
      );
    }

    return LoginPage(
      key: const Key(
        'startup_login_page',
      ),
      onToggleTheme:
          widget.onToggleTheme,
      authenticator:
          widget.authenticator,
      onAuthenticated:
          widget.enableAuthenticationFlow
              ? _handleAuthenticated
              : null,
    );
  }
}
