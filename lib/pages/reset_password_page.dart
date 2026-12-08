import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/utils/password_policy.dart';
import '../core/services/supabase_session_diagnostic_service.dart';
import '../core/services/supabase_service.dart';

class ResetPasswordPage extends StatefulWidget {
  final Future<bool> Function({
    required String password,
  }) onUpdatePassword;

  final VoidCallback onReturnToLogin;

  const ResetPasswordPage({
    super.key,
    required this.onUpdatePassword,
    required this.onReturnToLogin,
  });

  @override
  State<ResetPasswordPage> createState() =>
      _ResetPasswordPageState();
}

class _ResetPasswordPageState
    extends State<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();

  final _passwordController =
      TextEditingController();

  final _confirmationController =
      TextEditingController();

  bool _obscurePassword = true;

  bool _obscureConfirmation = true;

  bool _isSubmitting = false;

  bool _isCompleted = false;

    String? _errorMessage;

  static const bool _diagnosticEnabled =
      bool.fromEnvironment(
    'UPP_SESSION_DIAGNOSTICS',
    defaultValue: false,
  );

  String? _diagnosticOutput;

  void _captureDiagnostics() {
    final result =
        SupabaseSessionDiagnosticService.capture();

    setState(() {
      _diagnosticOutput =
          const JsonEncoder.withIndent('  ')
              .convert(result);
    });
  }

    bool _isDiagnosticRefreshing = false;

  Future<void> _refreshDiagnosticSession() async {
    if (!_diagnosticEnabled ||
        _isDiagnosticRefreshing ||
        _isSubmitting ||
        _isCompleted) {
      return;
    }

    if (!SupabaseService.recoverySession
        .allowsPasswordUpdate) {
      return;
    }

    setState(() {
      _isDiagnosticRefreshing = true;
    });

    try {
      await SupabaseService.client.auth
          .refreshSession();

      if (!mounted) {
        return;
      }

      _captureDiagnostics();
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _diagnosticOutput =
            'Diagnostic refresh failed.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isDiagnosticRefreshing = false;
        });
      }
    }
  }

    bool _isApiTesting = false;

  Future<void> _testApiIsolation() async {
    if (!_diagnosticEnabled ||
        _isApiTesting ||
        _isDiagnosticRefreshing ||
        _isSubmitting ||
        _isCompleted) {
      return;
    }

    if (!SupabaseService.recoverySession
        .allowsPasswordUpdate) {
      return;
    }

    setState(() {
      _isApiTesting = true;
    });

    try {
      final result =
          await SupabaseSessionDiagnosticService
              .captureApiIsolation();

      if (!mounted) {
        return;
      }

      setState(() {
        _diagnosticOutput =
            const JsonEncoder.withIndent('  ')
                .convert(result);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _diagnosticOutput =
              'API isolation diagnostic failed.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isApiTesting = false;
        });
      }
    }
  }
  
  void _onInputChanged(String value) {
    setState(() {
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting || _isCompleted) {
      return;
    }

    if (_formKey.currentState?.validate() !=
        true) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    bool updated = false;

    try {
      updated = await widget.onUpdatePassword(
        password: _passwordController.text,
      );
    } catch (_) {
      updated = false;
    }

    if (!mounted) {
      return;
    }

    if (updated) {
      _passwordController.clear();
      _confirmationController.clear();
    }

    setState(() {
      _isSubmitting = false;
      _isCompleted = updated;

      if (!updated) {
        _errorMessage =
            'Kata laluan tidak dapat dikemas kini. '
            'Sila cuba semula atau dapatkan '
            'pautan pemulihan baharu.';
      }
    });
  }

  Widget _requirement({
    required String label,
    required bool satisfied,
  }) {
    final theme = Theme.of(context);

    final isDark =
        theme.brightness == Brightness.dark;

    final successColor = isDark
        ? const Color(0xFF4ADE80)
        : const Color(0xFF166534);

    final color = satisfied
        ? successColor
        : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 4,
      ),
      child: Row(
        children: [
          Icon(
            satisfied
                ? Icons.check_circle_outline
                : Icons.radio_button_unchecked,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionDiagnostics() {
    return Card(
      key: const Key('session_diagnostic_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            Text(
              'H-E5B Session Diagnostics',
              style: Theme.of(context)
                  .textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Diagnostik sementara pembangunan. '
              'Tiada token atau ID sebenar '
              'dipaparkan.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key(
                'capture_session_diagnostics',
              ),
              onPressed: _isSubmitting
                  ? null
                  : _captureDiagnostics,
              icon: const Icon(
                Icons.security_outlined,
              ),
              label: const Text(
                'Semak Sesi Recovery',
              ),
            ),
            const SizedBox(height: 8),

            OutlinedButton.icon(
              key: const Key(
                'refresh_session_diagnostics',
              ),
              onPressed:
                  _isSubmitting ||
                  _isDiagnosticRefreshing ||
                  _isCompleted
                      ? null
                      : () {
                          unawaited(
                            _refreshDiagnosticSession(),
                          );
                        },
              icon: const Icon(Icons.refresh),
              label: Text(
                _isDiagnosticRefreshing
                    ? 'Sedang menyemak...'
                    : 'Uji Token Refresh',
              ),
            ),
                        const SizedBox(height: 8),

            OutlinedButton.icon(
              key: const Key(
                'test_api_isolation',
              ),
              onPressed:
                  _isSubmitting ||
                  _isDiagnosticRefreshing ||
                  _isApiTesting ||
                  _isCompleted
                      ? null
                      : () {
                          unawaited(
                            _testApiIsolation(),
                          );
                        },
              icon: const Icon(
                Icons.security_outlined,
              ),
              label: Text(
                _isApiTesting
                    ? 'Sedang menguji API...'
                    : 'Uji Pengasingan API',
              ),
            ),
            if (_diagnosticOutput != null) ...[
              const SizedBox(height: 12),
              SelectableText(
                _diagnosticOutput!,
                key: const Key(
                  'session_diagnostic_output',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text: _diagnosticOutput!,
                    ),
                  );

                  if (!mounted) {
                    return;
                  }

                  ScaffoldMessenger.of(context)
                      .showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Diagnostik disalin.',
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.copy),
                label: const Text(
                  'Salin Keputusan',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final password = _passwordController.text;

    return Scaffold(
      key: const Key('reset_password_page'),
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
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .stretch,
                          children: [
                            Icon(
                              _isCompleted
                                  ? Icons.check_circle_outline
                                  : Icons.lock_outline,
                              size: 48,
                              color:
                                  theme.colorScheme
                                      .primary,
                            ),
                            const SizedBox(
                              height: 16,
                            ),
                            Text(
                              _isCompleted
                                  ? 'Kata Laluan Dikemas Kini'
                                  : 'Tetapkan Kata Laluan Baharu',
                              textAlign:
                                  TextAlign.center,
                              style: theme.textTheme
                                  .titleLarge,
                            ),
                            const SizedBox(
                              height: 12,
                            ),
                            if (_isCompleted)
                              const Text(
                                'Kata laluan baharu '
                                'telah berjaya dikemas kini.',
                                key: Key(
                                  'reset_password_success',
                                ),
                                textAlign:
                                    TextAlign.center,
                              )
                            else ...[
                              const Text(
                                'Sila tetapkan kata laluan '
                                'baharu yang memenuhi '
                                'polisi keselamatan '
                                'UPP ONE.',
                                textAlign:
                                    TextAlign.center,
                              ),
                              const SizedBox(
                                height: 24,
                              ),
                              TextFormField(
                                key: const Key(
                                  'reset_password_input',
                                ),
                                controller:
                                    _passwordController,
                                enabled: !_isSubmitting,
                                obscureText:
                                    _obscurePassword,
                                autocorrect: false,
                                enableSuggestions: false,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                onChanged:
                                    _onInputChanged,
                                validator:
                                    PasswordPolicy.validate,
                                decoration:
                                    InputDecoration(
                                  labelText:
                                      'Kata Laluan Baharu',
                                  border:
                                      const OutlineInputBorder(),
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                  ),
                                  suffixIcon: IconButton(
                                    key: const Key(
                                      'reset_password_visibility',
                                    ),
                                    tooltip:
                                        _obscurePassword
                                            ? 'Papar kata laluan'
                                            : 'Sembunyi kata laluan',
                                    onPressed: _isSubmitting
                                        ? null
                                        : () {
                                            setState(() {
                                              _obscurePassword =
                                                  !_obscurePassword;
                                            });
                                          },
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(
                                height: 12,
                              ),
                              Text(
                                '${PasswordPolicy.satisfiedRequirements(password)}/5 '
                                'syarat dipenuhi',
                                key: const Key(
                                  'password_requirement_count',
                                ),
                              ),
                              const SizedBox(height: 8),
                              _requirement(
                                label:
                                    'Minimum 12 aksara',
                                satisfied:
                                    PasswordPolicy
                                        .hasMinimumLength(
                                  password,
                                ),
                              ),
                              _requirement(
                                label: 'Huruf besar',
                                satisfied:
                                    PasswordPolicy
                                        .hasUppercase(
                                  password,
                                ),
                              ),
                              _requirement(
                                label: 'Huruf kecil',
                                satisfied:
                                    PasswordPolicy
                                        .hasLowercase(
                                  password,
                                ),
                              ),
                              _requirement(
                                label: 'Nombor',
                                satisfied:
                                    PasswordPolicy
                                        .hasNumber(
                                  password,
                                ),
                              ),
                              _requirement(
                                label: 'Simbol khas',
                                satisfied:
                                    PasswordPolicy
                                        .hasSpecialCharacter(
                                  password,
                                ),
                              ),
                              const SizedBox(
                                height: 20,
                              ),
                              TextFormField(
                                key: const Key(
                                  'reset_password_confirmation',
                                ),
                                controller:
                                    _confirmationController,
                                enabled: !_isSubmitting,
                                obscureText:
                                    _obscureConfirmation,
                                autocorrect: false,
                                enableSuggestions: false,
                                onChanged:
                                    _onInputChanged,
                                validator: (value) {
                                  return PasswordPolicy
                                      .validateConfirmation(
                                    password:
                                        _passwordController
                                            .text,
                                    confirmation: value,
                                  );
                                },
                                decoration:
                                    InputDecoration(
                                  labelText:
                                      'Sahkan Kata Laluan',
                                  border:
                                      const OutlineInputBorder(),
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                  ),
                                  suffixIcon: IconButton(
                                    key: const Key(
                                      'reset_confirmation_visibility',
                                    ),
                                    tooltip:
                                        _obscureConfirmation
                                            ? 'Papar pengesahan'
                                            : 'Sembunyi pengesahan',
                                    onPressed: _isSubmitting
                                        ? null
                                        : () {
                                            setState(() {
                                              _obscureConfirmation =
                                                  !_obscureConfirmation;
                                            });
                                          },
                                    icon: Icon(
                                      _obscureConfirmation
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                              ),
                              if (_errorMessage != null)
                                Padding(
                                  padding:
                                      const EdgeInsets.only(
                                    top: 12,
                                  ),
                                  child: Text(
                                    _errorMessage!,
                                    key: const Key(
                                      'reset_password_error',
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
                                  'reset_password_submit',
                                ),
                                onPressed: _isSubmitting
                                    ? null
                                    : () {
                                        unawaited(
                                          _submit(),
                                        );
                                      },
                                child: _isSubmitting
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child:
                                            CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Text(
                                        'Tetapkan Kata Laluan',
                                      ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            TextButton(
                              key: const Key(
                                'reset_password_return',
                              ),
                              onPressed: _isSubmitting
                                  ? null
                                  : widget
                                      .onReturnToLogin,
                              child: const Text(
                                'Kembali ke Log Masuk',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_diagnosticEnabled) ...[
                    const SizedBox(height: 24),
                    _buildSessionDiagnostics(),
                  ],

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
    _passwordController.clear();
    _confirmationController.clear();

    _passwordController.dispose();
    _confirmationController.dispose();

    super.dispose();
  }
}
