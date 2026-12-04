import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/controllers/password_recovery_controller.dart';
import '../core/models/password_recovery_result.dart';
import '../core/services/supabase_password_recovery_service.dart';

class ForgotPasswordPage extends StatefulWidget {
  final VoidCallback onReturnToLogin;

  final Future<PasswordRecoveryResult> Function({
    required String email,
  })? requestAction;

  const ForgotPasswordPage({
    super.key,
    required this.onReturnToLogin,
    this.requestAction,
  });

  @override
  State<ForgotPasswordPage> createState() =>
      _ForgotPasswordPageState();
}

class _ForgotPasswordPageState
    extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();

  final _emailController =
      TextEditingController();

  late final PasswordRecoveryController
      _controller;

  @override
  void initState() {
    super.initState();

    _controller = PasswordRecoveryController(
      requestAction: widget.requestAction,
    );
  }

  Future<void> _submit() async {
    if (!_controller.canSubmit) {
      return;
    }

    if (_formKey.currentState?.validate() !=
        true) {
      return;
    }

    FocusScope.of(context).unfocus();

    await _controller.requestRecovery(
      email: _emailController.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('forgot_password_page'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 460,
              ),
              child: Column(
                children: [
                  Text(
                    'UPP ONE',
                    style: theme
                        .textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Unit Pembangunan dan '
                    'Penyelenggaraan',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding:
                          const EdgeInsets.all(24),
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, child) {
                          return Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment
                                      .stretch,
                              children: [
                                Icon(
                                  _controller.isSubmitted
                                      ? Icons.mark_email_read_outlined
                                      : Icons.mail_outline,
                                  size: 48,
                                  color: theme
                                      .colorScheme.primary,
                                ),
                                const SizedBox(
                                  height: 16,
                                ),
                                Text(
                                  _controller.isSubmitted
                                      ? 'Semak E-mel Anda'
                                      : 'Lupa Kata Laluan?',
                                  textAlign:
                                      TextAlign.center,
                                  style: theme.textTheme
                                      .titleLarge,
                                ),
                                const SizedBox(
                                  height: 12,
                                ),
                                if (_controller
                                    .isSubmitted)
                                  Text(
                                    _controller
                                        .successMessage,
                                    key: const Key(
                                      'recovery_success',
                                    ),
                                    textAlign:
                                        TextAlign.center,
                                  )
                                else ...[
                                  const Text(
                                    'Masukkan alamat '
                                    'e-mel berdaftar '
                                    'untuk menerima '
                                    'pautan pemulihan '
                                    'kata laluan.',
                                    textAlign:
                                        TextAlign.center,
                                  ),
                                  const SizedBox(
                                    height: 24,
                                  ),
                                  TextFormField(
                                    key: const Key(
                                      'recovery_email',
                                    ),
                                    controller:
                                        _emailController,
                                    enabled: !_controller
                                        .isSubmitting,
                                    keyboardType:
                                        TextInputType
                                            .emailAddress,
                                    textInputAction:
                                        TextInputAction.done,
                                    autocorrect: false,
                                    enableSuggestions:
                                        false,
                                    autofillHints: const [
                                      AutofillHints.email,
                                    ],
                                    decoration:
                                        const InputDecoration(
                                      labelText:
                                          'Alamat E-mel',
                                      prefixIcon: Icon(
                                        Icons.email_outlined,
                                      ),
                                      border:
                                          OutlineInputBorder(),
                                    ),
                                    validator: (value) {
                                      if (!PasswordRecoveryRunner
                                          .isValidEmail(
                                        value ?? '',
                                      )) {
                                        return 'Sila masukkan '
                                            'alamat e-mel '
                                            'yang sah.';
                                      }

                                      return null;
                                    },
                                    onChanged: (_) {
                                      _controller.clearError();
                                    },
                                    onFieldSubmitted: (_) {
                                      unawaited(_submit());
                                    },
                                  ),
                                  if (_controller.hasError)
                                    Padding(
                                      padding:
                                          const EdgeInsets
                                              .only(top: 12),
                                      child: Text(
                                        _controller
                                            .errorMessage,
                                        key: const Key(
                                          'recovery_error',
                                        ),
                                        style: TextStyle(
                                          color: theme
                                              .colorScheme
                                              .error,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(
                                    height: 24,
                                  ),
                                  ElevatedButton(
                                    key: const Key(
                                      'recovery_submit',
                                    ),
                                    onPressed: _controller
                                            .canSubmit
                                        ? () {
                                            unawaited(
                                              _submit(),
                                            );
                                          }
                                        : null,
                                    child: _controller
                                            .isSubmitting
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child:
                                                CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text(
                                            'Hantar Pautan '
                                            'Pemulihan',
                                          ),
                                  ),
                                ],
                                const SizedBox(
                                  height: 12,
                                ),
                                TextButton(
                                  key: const Key(
                                    'recovery_return',
                                  ),
                                  onPressed: _controller
                                          .isSubmitting
                                      ? null
                                      : widget
                                          .onReturnToLogin,
                                  child: const Text(
                                    'Kembali ke Log Masuk',
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('UPP ONE | V1.0'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _emailController.dispose();

    super.dispose();
  }
}
