import 'package:material_ui/material_ui.dart';

import '../core/controllers/sign_out_controller.dart';
import '../core/models/auth_session_info.dart';
import '../core/models/sign_out_result.dart';
import '../core/services/supabase_service.dart';
import '../core/services/supabase_session_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/app_logo.dart';
import 'authentication_success_page.dart';

class AuthenticationSessionPage
    extends StatefulWidget {
  final VoidCallback onSessionEnded;
  final VoidCallback? onToggleTheme;

  final AuthSessionInfo? Function()?
      sessionProvider;

  final bool? Function()?
      sessionExists;

  final Future<SignOutResult> Function()?
      signOutAction;

  const AuthenticationSessionPage({
    super.key,
    required this.onSessionEnded,
    this.onToggleTheme,
    this.sessionProvider,
    this.sessionExists,
    this.signOutAction,
  });

  @override
  State<AuthenticationSessionPage>
      createState() =>
          _AuthenticationSessionPageState();
}

class _AuthenticationSessionPageState
    extends State<AuthenticationSessionPage> {
  late final SignOutController
      _signOutController;

  bool _isSessionEnded = false;

  String? _sessionWarning;

  @override
  void initState() {
    super.initState();

    _signOutController = SignOutController(
      signOutAction: widget.signOutAction,
    );

    _signOutController.addListener(
      _onSignOutChanged,
    );
  }

  void _onSignOutChanged() {
    if (!mounted) {
      return;
    }

    setState(() {});
  }

  AuthSessionInfo? _readSession() {
    try {
      final provider =
          widget.sessionProvider;

      if (provider != null) {
        final info = provider();

        if (info == null ||
            !info.isActive) {
          return null;
        }

        return info;
      }

      return SupabaseSessionService
          .activeSessionInfo;
    } catch (_) {
      return null;
    }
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

  void _completeSessionEnd() {
    if (!mounted || _isSessionEnded) {
      return;
    }

    setState(() {
      _isSessionEnded = true;
    });

    widget.onSessionEnded();
  }

   Future<void> _handleEndSession() async {
    if (!mounted ||
        _isSessionEnded ||
        _signOutController.isSigningOut) {
      return;
    }

    final sessionBefore =
        _readSessionExists();

    if (sessionBefore == false) {
      _completeSessionEnd();

      return;
    }

    if (_signOutController.isSignedOut) {
      if (sessionBefore == true) {
        _signOutController
            .resetForSessionRecovery();
      } else {
        setState(() {
          _sessionWarning =
              'Keadaan sesi tidak dapat '
              'disahkan. Sila semak '
              'semula sesi anda.';
        });

        return;
      }
    }

    if (!_signOutController.canSignOut) {
      return;
    }

    setState(() {
      _sessionWarning = null;
    });

    await _signOutController.signOut();

    if (!mounted || _isSessionEnded) {
      return;
    }

    final sessionAfter =
        _readSessionExists();

    if (sessionAfter == false) {
      if (_signOutController.hasError) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Sesi setempat telah tiada. '
                'Pembatalan sesi di pelayan '
                'tidak dapat disahkan.',
              ),
              duration: Duration(seconds: 5),
            ),
          );
      }

      _completeSessionEnd();

      return;
    }

    if (_signOutController.isSignedOut) {
      setState(() {
        _sessionWarning =
            sessionAfter == true
                ? 'Sesi pengguna masih wujud. '
                    'Sila cuba tamatkan '
                    'sesi semula.'
                : 'Keadaan sesi tidak dapat '
                    'disahkan. Sila semak '
                    'semula sesi anda.';
      });
    }
  }

  String? get _errorMessage {
    if (_sessionWarning != null) {
      return _sessionWarning;
    }

    if (_signOutController.hasError) {
      return _signOutController
          .errorMessage;
    }

    return null;
  }

  @override
  void dispose() {
    _signOutController.removeListener(
      _onSignOutChanged,
    );

    _signOutController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _readSession();

    final bool isEnding =
        _signOutController.isSigningOut;

    if (_isSessionEnded) {
      return Scaffold(
        backgroundColor: AppColors.background(
          Theme.of(context).brightness ==
              Brightness.dark,
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (session == null ||
        _signOutController.isSignedOut) {
      return _buildUnavailableSession(
        context,
      );
    }

    return AuthenticationSuccessPage(
      key: const Key(
        'authentication_session_success',
      ),
      email: session.email,
      onToggleTheme: widget.onToggleTheme,
      onEndSession: isEnding
          ? null
          : _handleEndSession,
      isEndingSession: isEnding,
      errorMessage: _errorMessage,
    );
  }

  Widget _buildUnavailableSession(
    BuildContext context,
  ) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final bool isEnding =
        _signOutController.isSigningOut;

    return Scaffold(
      key: const Key(
        'authentication_session_unavailable',
      ),
      backgroundColor:
          AppColors.background(isDark),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 460,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(
                24,
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  if (widget.onToggleTheme !=
                      null)
                    Align(
                      alignment:
                          Alignment.centerRight,
                      child: IconButton(
                        key: const Key(
                          'session_theme_toggle',
                        ),
                        tooltip: isDark
                            ? 'Tukar kepada Light Mode'
                            : 'Tukar kepada Dark Mode',
                        onPressed:
                            widget.onToggleTheme,
                        icon: Icon(
                          isDark
                              ? Icons
                                  .light_mode_outlined
                              : Icons
                                  .dark_mode_outlined,
                          color: AppColors.primary(
                            isDark,
                          ),
                        ),
                      ),
                    ),

                  const AppLogo(
                    type: AppLogoType.primary,
                    height: 144,
                  ),

                  const SizedBox(height: 20),

                  AppCard(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment
                              .stretch,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 48,
                          color:
                              AppColors.statusWarning(
                            isDark,
                          ),
                        ),

                        const SizedBox(
                          height: 16,
                        ),

                        Text(
                          'Sesi Tidak Tersedia',
                          textAlign:
                              TextAlign.center,
                          style:
                              AppTypography
                                  .headingMedium(
                            isDark,
                          ),
                        ),

                        const SizedBox(
                          height: 12,
                        ),

                        Text(
                          'Maklumat sesi pengguna '
                          'tidak dapat disahkan. '
                          'Sila tamatkan sesi '
                          'sebelum Log Masuk semula.',
                          textAlign:
                              TextAlign.center,
                          style:
                              AppTypography
                                  .bodyMedium(
                            isDark,
                          ),
                        ),

                        if (_errorMessage !=
                            null) ...[
                          const SizedBox(
                            height: 16,
                          ),

                          Semantics(
                            liveRegion: true,
                            child: Text(
                              _errorMessage!,
                              key: const Key(
                                'session_recovery_error',
                              ),
                              textAlign:
                                  TextAlign.center,
                              style:
                                  AppTypography
                                      .bodySmall(
                                isDark,
                              ).copyWith(
                                color: AppColors
                                    .statusError(
                                  isDark,
                                ),
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(
                          height: 20,
                        ),

                        AppButton(
                          key: const Key(
                            'session_recovery_button',
                          ),
                          label:
                              _signOutController
                                      .isSignedOut
                                  ? 'Semak Semula Sesi'
                                  : 'Tamatkan Sesi Ujian',
                          icon: Icons.logout,
                          isLoading: isEnding,
                          onPressed: isEnding
                              ? null
                              : _handleEndSession,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  const Divider(),

                  Text(
                    'UPP ONE | V1.0',
                    textAlign: TextAlign.center,
                    style: AppTypography.caption(
                      isDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
