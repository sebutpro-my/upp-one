import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'splash_page.dart';
import 'login_page.dart';

class AppStartupPage extends StatefulWidget {
  final bool isThemeReady;
  final VoidCallback onToggleTheme;
  final Duration splashDuration;

  const AppStartupPage({
    super.key,
    required this.isThemeReady,
    required this.onToggleTheme,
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
        widget.isThemeReady) {
      _completeStartupIfReady();
    }
  }

  void _completeStartupIfReady() {
    if (!mounted || _showLogin) {
      return;
    }

    if (!_minimumDurationElapsed ||
        !widget.isThemeReady) {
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

  @override
  Widget build(BuildContext context) {
    if (!_showLogin) {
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
