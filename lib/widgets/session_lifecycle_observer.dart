import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/controllers/session_lifecycle_controller.dart';

class SessionLifecycleObserver
    extends StatefulWidget {
  final SessionLifecycleController controller;

  final Widget child;

  const SessionLifecycleObserver({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<SessionLifecycleObserver> createState() =>
      _SessionLifecycleObserverState();
}

class _SessionLifecycleObserverState
    extends State<SessionLifecycleObserver>
    with WidgetsBindingObserver {

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _activateController();
  }

  bool get _isForeground {
    final state =
        WidgetsBinding.instance.lifecycleState;

    return state == null ||
        state == AppLifecycleState.resumed;
  }

  void _activateController() {
    final controller = widget.controller;

    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        if (!mounted ||
            !identical(
              controller,
              widget.controller,
            )) {
          return;
        }

        if (!controller.isStarted) {
          unawaited(
            controller.start(
              isForeground: _isForeground,
            ),
          );

          return;
        }

        if (_isForeground) {
          unawaited(controller.resume());
        } else {
          controller.suspend();
        }
      },
    );
  }

  @override
  void didUpdateWidget(
    covariant SessionLifecycleObserver oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (!identical(
      oldWidget.controller,
      widget.controller,
    )) {
      final previousController =
          oldWidget.controller;

      WidgetsBinding.instance
          .addPostFrameCallback((_) {
        if (!identical(
          previousController,
          widget.controller,
        )) {
          previousController.suspend();
        }
      });

      _activateController();
    }
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        widget.controller.resume(),
      );
    } else {
      widget.controller.suspend();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    final controller = widget.controller;

    scheduleMicrotask(controller.suspend);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}
