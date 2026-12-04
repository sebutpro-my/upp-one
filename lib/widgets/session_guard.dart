import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/controllers/session_controller.dart';
import '../core/controllers/inactivity_controller.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'session_timeout_dialog.dart';

class SessionGuard extends StatelessWidget {
  final SessionController sessionController;

  final InactivityController inactivityController;

  final bool isStorageReady;

  final bool isTerminationPending;

  final bool isProcessing;

  final VoidCallback onActivity;

  final VoidCallback? onContinue;

  final VoidCallback? onLogout;

  final Widget child;

  final Widget blockedContent;

  const SessionGuard({
    super.key,
    required this.sessionController,
    required this.inactivityController,
    required this.isStorageReady,
    required this.onActivity,
    required this.child,
    required this.blockedContent,
    this.isTerminationPending = false,
    this.isProcessing = false,
    this.onContinue,
    this.onLogout,
  });

  bool get _canUseSession =>
      isStorageReady &&
      !isTerminationPending &&
      !isProcessing &&
      sessionController.allowsProtectedContent;

  bool get _canInteract =>
      _canUseSession &&
      inactivityController.allowsInteraction;

  void _recordActivity() {
    if (!_canInteract) {
      return;
    }

    onActivity();
  }

  void _continueSession() {
    if (!_canUseSession) {
      return;
    }

    inactivityController.recheck();

    if (!inactivityController.isWarning ||
        !sessionController
            .allowsProtectedContent) {
      return;
    }

    onContinue?.call();
  }

  void _logout() {
    if (isProcessing) {
      return;
    }

    onLogout?.call();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        sessionController,
        inactivityController,
      ]),
      builder: (context, _) {
        if (isTerminationPending ||
            isProcessing ||
            inactivityController.isExpired) {
          return KeyedSubtree(
            key: const Key(
              'session_guard_ending',
            ),
            child: blockedContent,
          );
        }

        if (!isStorageReady ||
            !sessionController
                .allowsProtectedContent) {
          return KeyedSubtree(
            key: const Key(
              'session_guard_blocked',
            ),
            child: blockedContent,
          );
        }

        if (inactivityController.isWarning) {
          return _buildWarning(context);
        }

        if (!_canInteract) {
          return KeyedSubtree(
            key: const Key(
              'session_guard_blocked',
            ),
            child: blockedContent,
          );
        }

        return Focus(
          key: const Key(
            'session_guard_active',
          ),
          canRequestFocus: false,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent ||
                event is KeyRepeatEvent) {
              _recordActivity();
            }

            return KeyEventResult.ignored;
          },
          child: Listener(
            behavior:
                HitTestBehavior.translucent,
            onPointerDown: (_) =>
                _recordActivity(),
            onPointerMove: (_) =>
                _recordActivity(),
            onPointerSignal: (_) =>
                _recordActivity(),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildWarning(
    BuildContext context,
  ) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      key: const Key(
        'session_guard_warning',
      ),
      backgroundColor:
          AppColors.background(isDark),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'UPP ONE',
                  style:
                      AppTypography.headingMedium(
                    isDark,
                  ),
                ),
                SessionTimeoutDialog(
                  remaining:
                      inactivityController
                          .remaining,
                  onContinue: onContinue == null
                      ? null
                      : _continueSession,
                  onLogout: onLogout == null
                      ? null
                      : _logout,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
