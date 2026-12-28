import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/services/recovery_session_service.dart';
import 'reset_password_page.dart';

class RecoverySessionPage
    extends StatefulWidget {
  final RecoverySessionService service;

  final VoidCallback onReturnToLogin;

  const RecoverySessionPage({
    super.key,
    required this.service,
    required this.onReturnToLogin,
  });

  @override
  State<RecoverySessionPage> createState() =>
      _RecoverySessionPageState();
}

class _RecoverySessionPageState
    extends State<RecoverySessionPage>
    with WidgetsBindingObserver {
  Timer? _recheckTimer;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _recheckTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) {
        widget.service.recheck();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(
    AppLifecycleState state,
  ) {
    if (state == AppLifecycleState.resumed) {
      widget.service.recheck();
    }
  }

  Future<void> _returnToLogin() async {
    final closed =
        await widget.service.closeRecovery();

    if (!mounted || !closed) {
      return;
    }

    widget.onReturnToLogin();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.service,
      builder: (context, child) {
        final service = widget.service;

        final controller = service.controller;

        if (controller != null &&
            !controller.result.isBlocked &&
            !controller.isCompleted &&
            (service.allowsPasswordUpdate ||
                controller.isProcessing)) {
          return ResetPasswordPage(
            key: const Key(
              'recovery_verified_reset_page',
            ),
            isInvitation: service.isInvitation,
            verifiedEmail: service.verifiedUserEmail,
            onUpdatePassword:
                controller.updatePassword,
            onReturnToLogin: () {
              unawaited(_returnToLogin());
            },
          );
        }

        final completed =
            controller?.isCompleted == true;

        final processing =
            service.isProcessing;

        final theme = Theme.of(context);

        final message = completed
            ? (service.isInvitation
                ? 'Kata laluan berjaya ditetapkan. Sila log masuk '
                    'menggunakan kata laluan baharu untuk melengkapkan '
                    'onboarding sebelum pengaktifan.'
                : 'Kata laluan berjaya dikemas kini. '
                    'Sila Log Masuk semula.')
            : service.errorMessage ??
                (controller?.result.hasError == true
                    ? controller!.result.message
                    : service.isInvitation
                        ? 'Sesi jemputan belum dapat disahkan. '
                            'Sila tamatkan sesi atau hubungi pentadbir.'
                        : 'Sesi pemulihan belum dapat '
                            'disahkan. Sila tamatkan '
                            'sesi atau dapatkan '
                            'pautan pemulihan baharu.');

        return Scaffold(
          key: const Key(
            'recovery_session_restricted',
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(
                    maxWidth: 460,
                  ),
                  child: Card(
                    child: Padding(
                      padding:
                          const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize:
                            MainAxisSize.min,
                        crossAxisAlignment:
                            CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'UPP ONE',
                            style: theme.textTheme
                                .headlineMedium,
                            textAlign:
                                TextAlign.center,
                          ),
                          const SizedBox(
                            height: 24,
                          ),
                          Icon(
                            completed
                                ? Icons.check_circle_outline
                                : Icons.lock_outline,
                            size: 56,
                            color: completed
                                ? theme.colorScheme.primary
                                : theme.colorScheme.error,
                          ),
                          const SizedBox(
                            height: 20,
                          ),
                          Text(
                            completed
                                ? 'Kata Laluan Dikemas Kini'
                                : processing
                                    ? (service.isInvitation
                                        ? 'Menyemak Sesi Jemputan'
                                        : 'Menyemak Sesi Pemulihan')
                                    : (service.isInvitation
                                        ? 'Sesi Jemputan Disekat'
                                        : 'Sesi Pemulihan Disekat'),
                            textAlign:
                                TextAlign.center,
                            style: theme.textTheme
                                .titleLarge,
                          ),
                          const SizedBox(
                            height: 16,
                          ),
                          if (processing)
                            const Center(
                              child:
                                  CircularProgressIndicator(),
                            )
                          else
                            Text(
                              message,
                              textAlign:
                                  TextAlign.center,
                            ),
                          const SizedBox(
                            height: 24,
                          ),
                          ElevatedButton(
                            key: const Key(
                              'recovery_close_session',
                            ),
                            onPressed: processing
                                ? null
                                : () {
                                    unawaited(
                                      _returnToLogin(),
                                    );
                                  },
                            child: Text(
                              completed
                                  ? 'Kembali ke Log Masuk'
                                  : 'Tamatkan Sesi',
                            ),
                          ),
                          const SizedBox(
                            height: 16,
                          ),
                          const Text(
                            'UPP ONE | V1.0',
                            textAlign:
                                TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _recheckTimer?.cancel();

    WidgetsBinding.instance.removeObserver(this);

    super.dispose();
  }
}
