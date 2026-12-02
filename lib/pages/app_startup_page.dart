import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'splash_page.dart';
import 'login_page.dart';

class AppStartupPage extends StatefulWidget {
  final bool isThemeReady;
  final bool isSupabaseReady;
  final bool hasSupabaseError;
  final VoidCallback onToggleTheme;
  final Duration splashDuration;

  const AppStartupPage({
    super.key,
    required this.isThemeReady,
    required this.onToggleTheme,
    this.isSupabaseReady = true,
    this.hasSupabaseError = false,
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

    if (oldWidget.isThemeReady !=
            widget.isThemeReady ||
        oldWidget.isSupabaseReady !=
            widget.isSupabaseReady ||
        oldWidget.hasSupabaseError !=
            widget.hasSupabaseError) {
      _completeStartupIfReady();
    }
  }

  void _completeStartupIfReady() {
    if (!mounted || _showLogin) {
      return;
    }

    if (!_minimumDurationElapsed ||
        !widget.isThemeReady ||
        !widget.isSupabaseReady ||
        widget.hasSupabaseError) {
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
    return Scaffold(
      key: const Key('startup_error_page'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Theme.of(context)
                      .colorScheme
                      .error,
                ),
                const SizedBox(height: 20),
                Text(
                  'Sistem Belum Bersedia',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall,
                ),
                const SizedBox(height: 12),
                const Text(
                  'UPP ONE tidak dapat dimulakan. '
                  'Sila muat semula aplikasi '
                  'untuk mencuba lagi.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hasSupabaseError) {
      return _buildStartupError();
    }

    if (!_showLogin ||
        !widget.isSupabaseReady) {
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
