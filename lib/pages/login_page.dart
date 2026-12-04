import 'package:material_ui/material_ui.dart';

import '../core/controllers/auth_controller.dart';
import '../core/models/auth_result.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/app_validators.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_card.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_button.dart';
import '../core/models/password_recovery_result.dart';
import 'forgot_password_page.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback? onToggleTheme;
  final VoidCallback? onAuthenticated;
  
  final Future<AuthResult> Function({
    required String email,
    required String password,
  })? authenticator;

  const LoginPage({
    super.key,
    this.onToggleTheme,
    this.onAuthenticated,
    this.authenticator,
  });

  @override
  State<LoginPage> createState() =>
      _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final AuthController _authController;
  
  final TextEditingController _emailController =
      TextEditingController();

  final TextEditingController _passwordController =
      TextEditingController();

  bool _obscurePassword = true;
  
  bool get _isInputLocked =>
      _authController.isAuthenticating ||
      _authController.isAuthenticated;
  
  final GlobalKey<FormState> _formKey =
      GlobalKey<FormState>();
  
  @override
  void initState() {
    super.initState();

    _authController = AuthController(
      authenticator: widget.authenticator,
    );

    _authController.addListener(
      _onAuthChanged,
    );
  }

  void _onAuthChanged() {
    if (!mounted) {
      return;
    }

    setState(() {});
  }

  @override
  void dispose() {
    _authController.removeListener(
      _onAuthChanged,
    );

    _authController.dispose();

    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
        ),
      );
  }

   Future<void> _handleLogin() async {
    if (!_authController.canSubmit) {
      return;
    }

    FocusScope.of(context).unfocus();

    final bool isValid =
        _formKey.currentState?.validate() ?? false;

    if (!isValid) {
      _showMessage(
        'Sila semak maklumat log masuk anda.',
      );
      return;
    }

    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    await _authController.signIn(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (!mounted) {
      return;
    }

        if (_authController.isAuthenticated) {
      _passwordController.clear();

      setState(() {
        _obscurePassword = true;
      });

      final onAuthenticated =
          widget.onAuthenticated;

      if (onAuthenticated != null) {
        onAuthenticated();
      } else {
        _showMessage(
          'Log Masuk berjaya.',
        );
      }

      return;
    }
  }

    void _handleForgotPassword() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (pageContext) {
          return ForgotPasswordPage(
            onReturnToLogin: () {
              Navigator.of(pageContext).pop();
            },
            requestAction: ({
              required String email,
            }) async {
              return const PasswordRecoveryResult
                  .failed(
                error: PasswordRecoveryError
                    .serviceUnavailable,
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Scaffold(
      backgroundColor:
          AppColors.background(isDark),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 460,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  if (widget.onToggleTheme != null)
                    _buildThemeControl(isDark),

                  const SizedBox(height: 4),

                  _buildIdentity(isDark),

                  const SizedBox(height: 16),

                  _buildLoginCard(isDark),

                  const SizedBox(height: 16),

                  _buildAccessNotice(isDark),

                  const SizedBox(height: 12),

                  const Divider(),

                  const SizedBox(height: 8),

                  _buildFooter(isDark),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemeControl(bool isDark) {
    return Align(
      alignment: Alignment.centerRight,
      child: IconButton(
        key: const Key('login_theme_toggle'),
        tooltip: isDark
            ? 'Tukar kepada Light Mode'
            : 'Tukar kepada Dark Mode',
        onPressed: widget.onToggleTheme,
        icon: Icon(
          isDark
              ? Icons.light_mode_outlined
              : Icons.dark_mode_outlined,
          color: AppColors.primary(isDark),
        ),
      ),
    );
  }

  Widget _buildIdentity(bool isDark) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        const AppLogo(
          type: AppLogoType.primary,
          height: 144,
          imageKey: Key('login_logo'),
        ),

        const SizedBox(height: 12),

        Text(
          'Unit Pembangunan dan '
          'Penyelenggaraan',
          textAlign: TextAlign.center,
          style: AppTypography.headingSmall(
            isDark,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'Jabatan Agama Islam Negeri Johor',
          textAlign: TextAlign.center,
          style: AppTypography.bodyMedium(
            isDark,
          ).copyWith(
            color: AppColors.secondaryText(
              isDark,
            ),
          ),
        ),

        const SizedBox(height: 12),

        Center(
          child: Container(
            width: 40,
            height: 3,
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius:
                  BorderRadius.circular(4),
            ),
          ),
        ),
      ],
    );
  }
  
  Widget _buildAuthError(bool isDark) {
    final Color errorColor =
        AppColors.statusError(isDark);

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('login_auth_error'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: errorColor.withValues(
            alpha: 0.08,
          ),
          borderRadius:
              BorderRadius.circular(8),
          border: Border.all(
            color: errorColor.withValues(
              alpha: 0.35,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline,
              size: 20,
              color: errorColor,
            ),

            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    'Log Masuk Gagal',
                    style: AppTypography
                        .label(isDark)
                        .copyWith(
                          color: errorColor,
                          fontWeight:
                              FontWeight.w600,
                        ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    _authController.errorMessage,
                    key: const Key(
                      'login_auth_error_message',
                    ),
                    style: AppTypography
                        .bodySmall(isDark)
                        .copyWith(
                          color: errorColor,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginCard(bool isDark) {
    return AppCard(
  padding: const EdgeInsets.all(20),
  child: Form(
    key: _formKey,
    autovalidateMode:
        _authController.isAuthenticated
            ? AutovalidateMode.disabled
            : AutovalidateMode.onUserInteraction,
    child: Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
          Text(
            'Selamat Datang',
            style: AppTypography.headingLarge(
              isDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Sila log masuk ke akaun '
            'kakitangan anda untuk meneruskan.',
            style: AppTypography.bodyMedium(
              isDark,
            ).copyWith(
              color: AppColors.secondaryText(
                isDark,
              ),
            ),
          ),

          const SizedBox(height: 16),

          AppTextField(
            key: const Key('login_email'),
            label: 'Alamat E-mel',
            hint: 'Masukkan alamat e-mel',
            controller: _emailController,
            enabled: !_isInputLocked,
            onChanged: (_) =>
                _authController.clearError(),
            keyboardType:
                TextInputType.emailAddress,
            textInputAction:
                TextInputAction.next,
            prefixIcon: Icons.email_outlined,
isRequired: true,
validator: (value) {
  if (value == null ||
      value.trim().isEmpty) {
    return 'Alamat E-mel wajib diisi.';
  }

  return AppValidators.email(
    value.trim(),
  );
},
),

          const SizedBox(height: 16),

          AppTextField(
            key: const Key('login_password'),
            label: 'Kata Laluan',
            hint: 'Masukkan kata laluan',
            controller: _passwordController,
            enabled: !_isInputLocked,
            onChanged: (_) =>
                _authController.clearError(),
            textInputAction:
                TextInputAction.done,
            prefixIcon: Icons.lock_outline,
            obscureText: _obscurePassword,
isRequired: true,
validator: (value) {
  if (_authController.isAuthenticated) {
    return null;
  }

  if (value == null ||
      value.trim().isEmpty) {
    return 'Kata Laluan wajib diisi.';
  }

  return null;
},
suffixIcon: IconButton(
              key: const Key(
                'login_password_visibility',
              ),
              tooltip: _obscurePassword
                  ? 'Papar kata laluan'
                  : 'Sembunyikan kata laluan',
                  onPressed: _isInputLocked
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

          const SizedBox(height: 8),

          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key(
                'login_forgot_password',
              ),
              onPressed: _isInputLocked
                  ? null
                  : _handleForgotPassword,
              child: Text(
                'Lupa kata laluan?',
                style: AppTypography.label(
                  isDark,
                ).copyWith(
                  color:
                      AppColors.primary(isDark),
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          if (_authController.hasError) ...[
            _buildAuthError(isDark),
            const SizedBox(height: 12),
          ],

          AppButton(
            key: const Key('login_submit'),
            label: 'Log Masuk',
            icon: Icons.login,
            isLoading:
                _authController.isAuthenticating,
            onPressed: _authController.canSubmit
                ? _handleLogin
                : null,
          ),
        ],
      ),
    ),
  );
 }

  Widget _buildAccessNotice(bool isDark) {
    return Row(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: [
        Icon(
          Icons.shield_outlined,
          size: 18,
          color: AppColors.secondaryText(
            isDark,
          ),
        ),

        const SizedBox(width: 8),

        Flexible(
          child: Text(
            'Akses kakitangan yang '
            'dibenarkan sahaja',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall(
              isDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(bool isDark) {
    return Column(
      children: [
        Text(
          'UPP ONE | V1.0',
          textAlign: TextAlign.center,
          style: AppTypography.caption(
            isDark,
          ).copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          'Sistem Pengurusan Dalaman UPP JAINJ',
          textAlign: TextAlign.center,
          style: AppTypography.caption(
            isDark,
          ),
        ),
      ],
    );
  }
}
