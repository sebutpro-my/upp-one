import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/models/supabase_startup_result.dart';
import 'splash_page.dart';
import 'login_page.dart';
import 'startup_error_page.dart';

class AppStartupPage extends StatefulWidget {
  final bool isThemeReady;
  final bool isSupabaseReady;
  final bool hasSupabaseError;
  final SupabaseStartupResult? startupResult;
  final VoidCallback? onRetry;
  final bool isRetrying;
  final VoidCallback onToggleTheme;
  final Duration splashDuration;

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

    _completeStartupIfReady();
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

    setState(() {
      _showLogin = true;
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
          error:
              SupabaseStartupError.initializationFailed,
        );

    return StartupErrorPage(
      key: const Key('startup_error_page'),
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
        key: Key('startup_splash_page'),
      );
    }

    return LoginPage(
      key: const Key('startup_login_page'),
      onToggleTheme: widget.onToggleTheme,
    );
  }
}
