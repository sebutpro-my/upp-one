import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../core/controllers/session_controller.dart';
import '../core/controllers/inactivity_controller.dart';
import '../core/controllers/session_coordinator.dart';
import '../core/controllers/session_lifecycle_controller.dart';
import '../core/models/auth_session_info.dart';
import '../core/models/registration_draft.dart';
import '../core/models/sign_out_result.dart';
import '../core/services/supabase_auth_state_service.dart';
import '../core/services/supabase_session_identity_service.dart';
import '../core/services/supabase_sign_out_service.dart';
import '../core/services/supabase_access_profile_runtime.dart';
import '../core/services/supabase_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../widgets/app_button.dart';
import '../core/models/access_profile_result.dart';
import '../core/models/user_permission.dart';
import '../core/models/user_role.dart';
import '../widgets/access_guard.dart';
import 'access_status_page.dart';
import '../widgets/app_card.dart';
import '../widgets/app_logo.dart';
import '../widgets/session_guard.dart';
import '../widgets/logout_confirmation_dialog.dart';
import '../widgets/session_lifecycle_observer.dart';
import 'authentication_success_page.dart';
import 'staff_management_page.dart';
import 'my_profile_page.dart';
import 'application_shell_page.dart';
import 'unit_head_dashboard_page.dart';
import 'technical_dashboard_page.dart';
import 'administration_dashboard_page.dart';
import 'operational_support_dashboard_page.dart';
import 'finance_dashboard_page.dart';
import 'system_admin_dashboard_page.dart';
import '../core/models/app_navigation_item.dart';
import '../core/services/supabase_access_profile_service.dart';
import '../modules/correspondence/pages/correspondence_module_page.dart';
import '../modules/correspondence/repositories/correspondence_form_recovery.dart';
import '../modules/correspondence/repositories/form_recovery_storage.dart';
import '../modules/correspondence/repositories/correspondence_simulated_registration.dart';

class ManagedSessionPage extends StatefulWidget {
  final bool isNewSession;

  final VoidCallback onSessionEnded;

  final VoidCallback? onToggleTheme;

  final AuthSessionInfo? Function()?
      sessionProvider;

  final bool? Function()? sessionExists;

  final String? Function()? currentSessionId;

  final Stream<SessionAuthSignal> Function()?
      authEvents;

  final Future<SignOutResult> Function()?
      signOutAction;

  final DateTime Function()? clock;

  final SupabaseAccessProfileRuntime Function()?
    accessProfileRuntimeFactory;
  
  const ManagedSessionPage({
    super.key,
    required this.isNewSession,
    required this.onSessionEnded,
    this.onToggleTheme,
    this.sessionProvider,
    this.sessionExists,
    this.currentSessionId,
    this.authEvents,
    this.signOutAction,
    this.clock,
    this.accessProfileRuntimeFactory,
  });

  @override
  State<ManagedSessionPage> createState() =>
      _ManagedSessionPageState();
}

class _ManagedSessionPageState
    extends State<ManagedSessionPage> {
  late final SessionController
      _sessionController;

  late final InactivityController
      _inactivityController;

  SessionCoordinator? _coordinator;

  SessionLifecycleController? _lifecycle;

  SupabaseAccessProfileRuntime?
    _accessProfileRuntime;

  bool _accessRetrying = false;
  bool _staffOpen = false;
  bool _profileOpen = false;
  bool _settingsOpen = false;
  bool _correspondenceOpen = false;
  final _registrationDraft = RegistrationDraft();
  static const _navigationKey = 'upp_one.navigation.v1';
  bool _navigationRestored = false;

  void _clearNavigation() {
    _navigationRestored = true;
    try {
      removeRecoveryValue(_navigationKey);
      removeRecoveryValue('upp_one.correspondence.navigation.v1');
    } catch (_) {
      // Browser storage is optional; access checks remain mandatory.
    }
  }

  void _setDestination(AppDestination destination) {
    _staffOpen = destination == AppDestination.staff;
    _profileOpen = destination == AppDestination.profile;
    _settingsOpen = destination == AppDestination.settings;
    _correspondenceOpen = destination == AppDestination.correspondence;
  }

  void _saveNavigation(AppDestination destination) {
    try {
      final identity = SupabaseAccessProfileService.currentIdentity();
      if (!_identityMatches || identity == null || !identity.isValid ||
          identity.sessionId != _boundSessionId) {
        return;
      }
      writeRecoveryValue(_navigationKey, jsonEncode({
        'user': identity.userId,
        'session': identity.sessionId,
        'destination': destination.name,
      }));
    } catch (_) {
      // Navigation remains usable when storage is unavailable.
    }
  }

  void _restoreNavigation(List<AppNavigationItem> items) {
    final runtime = _accessProfileRuntime;
    if (_navigationRestored || !_canConfirmLogout ||
        _accessTerminationStarted || runtime == null ||
        !runtime.isHealthy || !runtime.allowsProtectedContent ||
        !runtime.controller.result.isReady) {
      return;
    }
    _navigationRestored = true;
    try {
      if (!SupabaseService.isInitialized ||
          SupabaseService.recoverySession.blocksNormalAccess) {
        _clearNavigation();
        return;
      }
      final identity = SupabaseAccessProfileService.currentIdentity();
      final raw = readRecoveryValue(_navigationKey);
      if (raw == null) {
        return;
      }
      final data = jsonDecode(raw);
      if (identity == null || !identity.isValid ||
          identity.sessionId != _boundSessionId ||
          data is! Map<String, dynamic> ||
          data['user'] != identity.userId ||
          data['session'] != identity.sessionId) {
        _clearNavigation();
        return;
      }
      for (final item in items) {
        if (item.available && item.destination.name == data['destination']) {
          _setDestination(item.destination);
          return;
        }
      }
      _clearNavigation();
    } catch (_) {
      _clearNavigation();
    }
  }

  
  bool _accessTerminationStarted = false;

  bool get _usesCustomSession =>
    widget.sessionProvider != null ||
    widget.sessionExists != null ||
    widget.currentSessionId != null ||
    widget.authEvents != null ||
    widget.signOutAction != null ||
    widget.clock != null;
  
  String? _boundSessionId;

  bool _initializing = true;

  bool _busy = false;

  bool _sessionEnded = false;

  bool _endCallbackScheduled = false;
  DialogRoute<bool>? _logoutDialogRoute;

  bool _logoutDialogOpen = false;
  String? _localError;

  bool? _readSessionExists() {
    try {
      final provider = widget.sessionExists;

      return provider != null
          ? provider()
          : SupabaseSessionIdentityService
              .sessionExists;
    } catch (_) {
      return null;
    }
  }

  String? _readSessionId() {
    try {
      final provider = widget.currentSessionId;

      return provider != null
          ? provider()
          : SupabaseSessionIdentityService
              .currentSessionId;
    } catch (_) {
      return null;
    }
  }

  bool get _identityMatches {
    final sessionId = _boundSessionId;

    return sessionId != null &&
        _readSessionExists() == true &&
        _readSessionId() == sessionId;
  }

  @override
  void initState() {
    super.initState();

    _sessionController = SessionController(
      sessionProvider: widget.sessionProvider,
      sessionExists: _readSessionExists,
      authEvents: widget.authEvents,
      clock: widget.clock,
    );

    _inactivityController =
        InactivityController(
      clock: widget.clock,
    );

    _sessionController.addListener(
      _onStateChanged,
    );

    _inactivityController.addListener(
      _onStateChanged,
    );

    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_initialize());
      }
    });
  }

  Future<void> _initialize() async {
    try {
      _boundSessionId = _readSessionId();

      _sessionController.start();

      final sessionId = _boundSessionId;

      if (sessionId == null) {
        _localError =
            'Identiti sesi tidak dapat '
            'disahkan. Sila Log Masuk semula.';

        return;
      }

      final coordinator = SessionCoordinator(
        sessionId: sessionId,
        sessionController: _sessionController,
        inactivityController:
            _inactivityController,
        currentSessionId: _readSessionId,
        sessionExists: _readSessionExists,
        signOutAction: widget.signOutAction,
        clock: widget.clock,
      );

      _coordinator = coordinator;

      coordinator.addListener(
        _onStateChanged,
      );

      await coordinator.start(
        isNewSession: widget.isNewSession,
      );

      await coordinator.settled;

      if (!mounted || coordinator.isEnded) {
        return;
      }

      final lifecycle =
          SessionLifecycleController(
        recheck: coordinator.recheck,
        recordActivity:
            coordinator.recordActivity,
        canInteract: () =>
            _identityMatches &&
            coordinator.allowsProtectedContent,
        clock: widget.clock,
      );

      _lifecycle = lifecycle;

      lifecycle.addListener(
        _onStateChanged,
      );
      
      _startAccessProfileRuntime();
    } catch (_) {
      _localError =
          'Pengurusan sesi tidak dapat '
          'dimulakan. Sila Log Masuk semula.';
    } finally {
      if (mounted) {
        _initializing = false;

        _onStateChanged();
      }
    }
  }

void _startAccessProfileRuntime() {
  if (!mounted ||
      _sessionEnded ||
      _accessTerminationStarted ||
      _busy ||
      !_identityMatches ||
      _accessProfileRuntime != null) {
    return;
  }

  try {
    final factory =
        widget.accessProfileRuntimeFactory;

    if (factory == null &&
        (_usesCustomSession ||
            !SupabaseService.isInitialized)) {
      return;
    }

    final runtime = factory != null
        ? factory()
        : SupabaseAccessProfileRuntime.create();

    _accessProfileRuntime = runtime;

    unawaited(
      _initializeAccessProfileRuntime(runtime),
    );
  } catch (_) {
    _stopAccessProfileRuntime();
  }
}

Future<void> _initializeAccessProfileRuntime(
  SupabaseAccessProfileRuntime runtime,
) async {
  try {
    await runtime.start();
  } catch (_) {
    if (identical(
      _accessProfileRuntime,
      runtime,
    )) {
      _stopAccessProfileRuntime();
    }
  } finally {
    if (mounted && !_sessionEnded) {
      setState(() {});
    }
  }
}

void _stopAccessProfileRuntime() {
  final runtime = _accessProfileRuntime;

  _accessProfileRuntime = null;

  if (runtime != null) {
    unawaited(
      _disposeAccessProfileRuntime(runtime),
    );
  }
}

Future<void> _disposeAccessProfileRuntime(
  SupabaseAccessProfileRuntime runtime,
) async {
  try {
    await runtime.dispose();
  } catch (_) {
    // Session management must remain available.
  }
}

Future<void> _retryAccessProfile() async {
  if (!mounted ||
      _sessionEnded ||
      _accessTerminationStarted ||
      _initializing ||
      _busy ||
      _accessRetrying ||
      !_identityMatches ||
      _localError != null) {
    return;
  }

  final coordinator = _coordinator;
  final lifecycle = _lifecycle;

  if (coordinator == null ||
      lifecycle == null ||
      coordinator.isTerminationPending ||
      !coordinator.allowsProtectedContent ||
      !lifecycle.isReady) {
    return;
  }

  setState(() {
    _accessRetrying = true;
  });

  final runtime = _accessProfileRuntime;

  try {
    if (runtime != null &&
        runtime.isHealthy) {
      await runtime.refresh();
    } else {
      _stopAccessProfileRuntime();

      if (!mounted ||
          _sessionEnded ||
          _accessTerminationStarted ||
          _busy ||
          !_identityMatches ||
          _localError != null ||
          coordinator.isTerminationPending ||
          !coordinator.allowsProtectedContent ||
          !lifecycle.isReady) {
        return;
      }

      _startAccessProfileRuntime();
    }
  } catch (_) {
    if (mounted &&
        !_accessTerminationStarted &&
        identical(
          _accessProfileRuntime,
          runtime,
        )) {
      _stopAccessProfileRuntime();
    }
  } finally {
    if (mounted && !_sessionEnded) {
      setState(() {
        _accessRetrying = false;
      });
    }
  }
}

void _beginAccessTermination() {
  if (_accessTerminationStarted) {
    return;
  }

  _accessTerminationStarted = true;
  CorrespondenceFormRecovery.clearAll();
  SimulatedCorrespondenceRegistration.clearRecovery();
  _clearNavigation();
  _registrationDraft.clear();
  _staffOpen = false;
  _profileOpen = false;
  _settingsOpen = false;
  _correspondenceOpen = false;

  _stopAccessProfileRuntime();
}
  
  void _onStateChanged() {
  if (!mounted || _sessionEnded) {
    return;
  }

  final coordinator = _coordinator;

  if (_boundSessionId != null && !_identityMatches) {
    CorrespondenceFormRecovery.clearAll();
    SimulatedCorrespondenceRegistration.clearRecovery();
    _clearNavigation();
    _registrationDraft.clear();
    _staffOpen = false;
    _profileOpen = false;
    _settingsOpen = false;
    _correspondenceOpen = false;
  }

  if (coordinator?.isTerminationPending == true ||
      coordinator?.isEnded == true ||
      (!_initializing &&
          _readSessionExists() == false)) {
    _beginAccessTermination();
  }

  if (_logoutDialogOpen &&
      !_canConfirmLogout) {
    _dismissLogoutDialog();
  }

  setState(() {});

  final canEnd =
      _readSessionExists() == false &&
      !_initializing &&
      !_busy &&
      !(coordinator?.isProcessing ?? false);

  if (canEnd) {
    _scheduleSessionEnded();
  }
}

  void _scheduleSessionEnded() {
    if (!mounted ||
        _sessionEnded ||
        _endCallbackScheduled) {
      return;
    }

    _endCallbackScheduled = true;

    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      _endCallbackScheduled = false;

      if (!mounted ||
          _sessionEnded ||
          _readSessionExists() != false ||
          _busy ||
          (_coordinator?.isProcessing ??
              false)) {
        return;
      }

      setState(() {
        _sessionEnded = true;
      });

      widget.onSessionEnded();
    });
  }

  void _recordActivity() {
    if (_busy ||
        !_identityMatches ||
        _sessionEnded) {
      return;
    }

    final lifecycle = _lifecycle;

    if (lifecycle != null) {
      unawaited(lifecycle.recordActivity());
    }
  }

  Future<void> _continueSession() async {
    final coordinator = _coordinator;
    final lifecycle = _lifecycle;

    if (_busy ||
        !_identityMatches ||
        coordinator == null ||
        lifecycle == null ||
        !lifecycle.isReady ||
        !coordinator.isStorageReady ||
        !_inactivityController.isWarning) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await coordinator.continueSession();

      await coordinator.settled;

      if (!mounted) {
        return;
      }

      await lifecycle.check();
    } catch (_) {
      _localError =
          'Sesi tidak dapat diteruskan. '
          'Sila Log Masuk semula.';
    } finally {
      if (mounted) {
        _busy = false;

        _onStateChanged();
      }
    }
  }
  
  bool get _canConfirmLogout {
    final coordinator = _coordinator;
    final lifecycle = _lifecycle;

    return mounted &&
        !_busy &&
        !_initializing &&
        !_sessionEnded &&
        _localError == null &&
        _identityMatches &&
        coordinator != null &&
        coordinator.allowsProtectedContent &&
        lifecycle != null &&
        lifecycle.isReady;
  }

  Future<void> _confirmLogout() async {
    if (_logoutDialogOpen ||
        !_canConfirmLogout) {
      return;
    }

    final navigator = Navigator.of(
      context,
      rootNavigator: true,
    );

    final route = DialogRoute<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          const LogoutConfirmationDialog(),
    );

    _logoutDialogOpen = true;
    _logoutDialogRoute = route;

    bool? confirmed;

    try {
      confirmed = await navigator.push<bool>(
        route,
      );
    } finally {
      if (identical(
        _logoutDialogRoute,
        route,
      )) {
        _logoutDialogRoute = null;
      }

      _logoutDialogOpen = false;
    }

    if (!mounted ||
        confirmed != true ||
        !_canConfirmLogout) {
      return;
    }

    await _logout();
  }

  void _dismissLogoutDialog() {
    final route = _logoutDialogRoute;

    if (route == null) {
      return;
    }

    WidgetsBinding.instance
        .addPostFrameCallback((_) {
      final navigator = route.navigator;

      if (navigator != null &&
          navigator.mounted &&
          route.isActive) {
        navigator.removeRoute(route);
      }
    });

    WidgetsBinding.instance.ensureVisualUpdate();
  }
  
  Future<void> _logout() async {
    final coordinator = _coordinator;

    if (_busy ||
        _initializing ||
        _sessionEnded ||
        (coordinator?.isProcessing ?? false)) {
      return;
    }

    setState(() {
      _busy = true;
    });
   
    _beginAccessTermination();

    try {
      if (_readSessionExists() == false) {
        return;
      }

      if (coordinator != null) {
        if (coordinator.isTerminationPending) {
          await coordinator.retryTermination();
        } else {
          await coordinator.logout();
        }

        await coordinator.settled;
      } else {
        if (_readSessionExists() != true ||
            _readSessionId() != _boundSessionId) {
          throw StateError(
            'Session cannot be identified.',
          );
        }

        final action = widget.signOutAction ??
            SupabaseSignOutService.signOut;

        await action();
      }

      if (!mounted) {
        return;
      }

      if (_readSessionExists() != false) {
        _localError =
            'Sesi belum dapat ditamatkan. '
            'Sila cuba semula.';
      } else {
        _localError = null;
      }
    } catch (_) {
      _localError =
          'Sesi belum dapat ditamatkan. '
          'Akses kekal disekat.';
    } finally {
      if (mounted) {
        _busy = false;

        _onStateChanged();
      }
    }
  }

  Widget _buildBlocked(
    BuildContext context,
  ) {
    final isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final coordinator = _coordinator;

    final lifecycle = _lifecycle;

final isTemporaryCheck =
    coordinator?.isStorageReady == true &&
    coordinator?.isTerminationPending != true &&
    _identityMatches &&
    _localError == null &&
    lifecycle?.errorMessage == null &&
    lifecycle != null &&
    (!lifecycle.isForeground ||
        lifecycle.isChecking ||
        !lifecycle.isStarted);

final processing = _busy ||
    _initializing ||
    isTemporaryCheck ||
    (coordinator?.isProcessing ?? false);

    final message = _localError ??
    coordinator?.errorMessage ??
    _lifecycle?.errorMessage ??
    (isTemporaryCheck
        ? 'Sesi anda sedang disahkan semula.'
        : 'Sila tunggu sementara '
            'keadaan sesi disemak.');

    return Scaffold(
      key: const Key(
        'managed_session_blocked',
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
              padding:
                  const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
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
                          color: AppColors
                              .statusWarning(
                            isDark,
                          ),
                        ),
                        const SizedBox(
                          height: 16,
                        ),
                        Text(
                          processing
                              ? 'Menyemak Sesi'
                              : 'Sesi Tidak Tersedia',
                          textAlign:
                              TextAlign.center,
                          style: AppTypography
                              .headingMedium(
                            isDark,
                          ),
                        ),
                        const SizedBox(
                          height: 12,
                        ),
                        Text(
                          message,
                          textAlign:
                              TextAlign.center,
                          style: AppTypography
                              .bodyMedium(
                            isDark,
                          ),
                        ),
                        const SizedBox(
                          height: 20,
                        ),
                        AppButton(
                          key: const Key(
                            'managed_session_logout',
                          ),
                          label: 'Tamatkan Sesi',
                          icon: Icons.logout,
                          onPressed: processing
                              ? null
                              : () {
                                  unawaited(
                                    _logout(),
                                  );
                                },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'UPP ONE | V1.0',
                    textAlign: TextAlign.center,
                    style:
                        AppTypography.caption(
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

  Widget _buildAccessGuard(
  Widget Function(bool canView, bool canManage, bool canUpdate, bool canCreate, List<AppNavigationItem> items, bool isUnitHead, bool isSystemAdmin, bool isTechnicalOfficer, bool isAdministration, bool isOperationalSupport, bool isFinance, Set<String> operationalPermissions) contentBuilder,
) {
  final runtime = _accessProfileRuntime;

  if (runtime == null) {
    return AccessStatusPage(
      result:
          const AccessProfileResult.failed(
        error:
            AccessProfileError.serviceUnavailable,
      ),
      runtimeAvailable: false,
      isProcessing: _busy,
      onRetry: _accessRetrying
          ? null
          : () {
              unawaited(
                _retryAccessProfile(),
              );
            },
      onLogout: () {
        unawaited(_confirmLogout());
      },
    );
  }

  final controller = runtime.controller;

  return AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final runtimeAvailable =
          runtime.isHealthy;

      final result = runtimeAvailable
          ? controller.result
          : const AccessProfileResult.failed(
              error: AccessProfileError
                  .serviceUnavailable,
            );

      final statusPage = AccessStatusPage(
        result: result,
        runtimeAvailable: runtimeAvailable,
        isProcessing: _busy,
        onRetry: (_accessRetrying ||
                _accessTerminationStarted)
            ? null
            : () {
                unawaited(
                  _retryAccessProfile(),
                );
              },
        onLogout: () {
          unawaited(_confirmLogout());
        },
      );

      // Temporary idle/loading states must not erase working input.
      // Definitive denial, errors or loss of permission discard it.
      if (result.hasError || !_identityMatches ||
          (result.isReady && !controller.policy.allows(
            module: AccessModule.dashboard, action: AccessAction.view,
          ))) {
        _clearNavigation();
        _registrationDraft.clear();
        _staffOpen = false;
        _profileOpen = false;
        _settingsOpen = false;
        _correspondenceOpen = false;
      } else if (result.isReady) {
        final canView = controller.policy.allows(
          module: AccessModule.accounts, action: AccessAction.view,
        );
        final canManage = controller.policy.allows(
          module: AccessModule.accounts, action: AccessAction.manage,
        );
        final canCreate = controller.policy.allows(
          module: AccessModule.accounts, action: AccessAction.create,
        );
        if (!canView || !canManage || !canCreate) {
          _registrationDraft.clear();
        }
        if (!canView) {
          if (_staffOpen) {
            _clearNavigation();
          }
          _staffOpen = false;
        }
      }

      final technicalRole = UserRole.fromCode('technical_officer');
      final adminRole = UserRole.fromCode('system_admin');
      final administrationRole = UserRole.fromCode('administration');
      final operationalRole = UserRole.fromCode('operational_support');
      final financeRole = UserRole.fromCode('finance');

      return AccessGuard(
        result: result,
        policy: controller.policy,
        runtimeAllowsAccess:
            runtime.allowsProtectedContent &&
            !_accessTerminationStarted &&
            !_busy &&
            _identityMatches,
        requiredPermission:
            const UserPermission(
          module: AccessModule.dashboard,
          action: AccessAction.view,
        ),
        loadingContent: statusPage,
        blockedContent: statusPage,
        child: contentBuilder(
          controller.policy.allows(module: AccessModule.accounts, action: AccessAction.view),
          controller.policy.allows(module: AccessModule.accounts, action: AccessAction.manage),
          controller.policy.allows(module: AccessModule.accounts, action: AccessAction.update),
          controller.policy.allows(module: AccessModule.accounts, action: AccessAction.create),
          AppNavigationItem.visibleItems((code) {
            final permission = UserPermission.fromCode(code);
            return result.isReady && permission != null &&
                controller.policy.allows(module: permission.module,
                    action: permission.action);
          }),
          result.isReady &&
              result.profile?.hasRole(UserRole.unitHead) == true &&
              controller.policy.allows(
                module: AccessModule.dashboard,
                action: AccessAction.view,
              ),
          result.isReady &&
              adminRole != null &&
              result.profile?.hasRole(adminRole) == true &&
              controller.policy.allows(
                module: AccessModule.dashboard,
                action: AccessAction.view,
              ),
          result.isReady &&
              technicalRole != null &&
              adminRole != null &&
              result.profile?.hasRole(technicalRole) == true &&
              result.profile?.hasRole(adminRole) == false &&
              controller.policy.allows(
                module: AccessModule.dashboard,
                action: AccessAction.view,
              ),
          result.isReady &&
              administrationRole != null &&
              adminRole != null &&
              result.profile?.hasRole(administrationRole) == true &&
              result.profile?.hasRole(adminRole) == false &&
              controller.policy.allows(
                module: AccessModule.dashboard,
                action: AccessAction.view,
              ),
          result.isReady &&
              operationalRole != null &&
              adminRole != null &&
              result.profile?.hasRole(operationalRole) == true &&
              result.profile?.hasRole(adminRole) == false &&
              controller.policy.allows(
                module: AccessModule.dashboard,
                action: AccessAction.view,
              ),
          result.isReady &&
              financeRole != null &&
              adminRole != null &&
              result.profile?.hasRole(financeRole) == true &&
              result.profile?.hasRole(adminRole) == false &&
              controller.policy.allows(
                module: AccessModule.dashboard,
                action: AccessAction.view,
              ),
          Set<String>.unmodifiable({
            if (result.isReady)
              for (final module in AccessModule.values)
                for (final action in AccessAction.values)
                  if (controller.policy.allows(module: module, action: action))
                    '${module.code}.${action.code}',
          }),
        ),
      );
    },
  );
}
  
  Widget _buildGuard(
    BuildContext context,
  ) {
    final coordinator = _coordinator;
    final lifecycle = _lifecycle;

    if (_initializing ||
        _sessionEnded ||
        coordinator == null ||
        lifecycle == null) {
      return _buildBlocked(context);
    }

    final session =
        _sessionController.state.session;

    final ready =
        _identityMatches &&
        coordinator.isStorageReady &&
        lifecycle.isReady &&
        _localError == null;

    return SessionLifecycleObserver(
      controller: lifecycle,
      child: SessionGuard(
        sessionController:
            _sessionController,
        inactivityController:
            _inactivityController,
        isStorageReady: ready,
        isTerminationPending:
            coordinator.isTerminationPending,
        isProcessing:
            _busy || coordinator.isProcessing,
        onActivity: _recordActivity,
        onContinue: () {
          unawaited(_continueSession());
        },
        onLogout: () {
          unawaited(_logout());
        },
        blockedContent:
            _buildBlocked(context),
        child: AbsorbPointer(
          absorbing: lifecycle.isChecking,
          child: ExcludeFocus(
            excluding: lifecycle.isChecking,
            child: _buildAccessGuard(
              (canView, canManage, canUpdate, canCreate, items, isUnitHead, isSystemAdmin, isTechnicalOfficer, isAdministration, isOperationalSupport, isFinance, operationalPermissions) {
                if (_usesCustomSession) {
                  return AuthenticationSuccessPage(
                    email: session?.email ?? '',
                    logoutLabel: 'Log Keluar',
                    onToggleTheme: widget.onToggleTheme,
                    onEndSession: () => unawaited(_confirmLogout()),
                  );
                }
                _restoreNavigation(items);
                final canOpenCorrespondence = items.any((item) =>
                    item.destination == AppDestination.correspondence &&
                    item.available);
                // Navigation items are empty while the access profile is loading.
                // Only a resolved permission denial may erase registered records.
                if (!canOpenCorrespondence &&
                    _accessProfileRuntime?.controller.result.isReady == true) {
                  CorrespondenceFormRecovery.clearAll();
                  SimulatedCorrespondenceRegistration.clearRecovery();
                  if (_correspondenceOpen &&
                      _accessProfileRuntime?.controller.result.isReady == true) {
                    _clearNavigation();
                    _correspondenceOpen = false;
                  }
                }
                final selected = _correspondenceOpen
                    ? AppDestination.correspondence
                    : _settingsOpen
                    ? AppDestination.settings
                    : _profileOpen
                    ? AppDestination.profile
                    : _staffOpen && canView
                        ? AppDestination.staff
                        : AppDestination.dashboard;
                void select(AppDestination destination) {
                  final runtime = _accessProfileRuntime;
                  if (!mounted || !_canConfirmLogout ||
                      _accessTerminationStarted || runtime == null ||
                      !runtime.isHealthy || !runtime.allowsProtectedContent ||
                      !runtime.controller.result.isReady) {
                    return;
                  }
                  final policy = runtime.controller.policy;
                  if (!policy.allows(module: AccessModule.dashboard,
                      action: AccessAction.view)) {
                    return;
                  }
                  final allowed = AppNavigationItem.items.any((item) {
                    final permission = UserPermission.fromCode(item.permissionCode);
                    return item.destination == destination && item.available &&
                        permission != null && policy.allows(
                          module: permission.module, action: permission.action);
                  });
                  if (!allowed || selected == destination) return;
                  setState(() {
                    if (_staffOpen) _registrationDraft.clear();
                    if (selected == AppDestination.correspondence) {
                      try {
                        removeRecoveryValue('upp_one.correspondence.navigation.v1');
                      } catch (_) {
                        // Browser storage is optional.
                      }
                    }
                    _setDestination(destination);
                    _saveNavigation(destination);
                  });
                }
                bool allowsSettingsAction(String code) {
                  final runtime = _accessProfileRuntime;
                  if (!mounted || !_canConfirmLogout ||
                      _accessTerminationStarted || runtime == null ||
                      !runtime.isHealthy || !runtime.allowsProtectedContent ||
                      !runtime.controller.result.isReady) {
                    return false;
                  }
                  final permission = UserPermission.fromCode(code);
                  final policy = runtime.controller.policy;
                  return permission != null &&
                      policy.allows(module: AccessModule.dashboard,
                          action: AccessAction.view) &&
                      policy.allows(module: permission.module,
                          action: permission.action);
                }
                bool allowsCorrespondence() {
                  try {
                    return _correspondenceOpen &&
                        !_accessTerminationStarted &&
                        _coordinator?.allowsProtectedContent == true &&
                        _lifecycle?.isReady == true &&
                        SupabaseService.isInitialized &&
                        !SupabaseService.recoverySession.blocksNormalAccess &&
                        allowsSettingsAction('correspondence.view');
                  } catch (_) {
                    return false;
                  }
                }
                final Widget content;
                if (selected == AppDestination.settings) {
                  content = const SizedBox.shrink();
                } else if (selected == AppDestination.correspondence) {
                  final identity = SupabaseAccessProfileService.currentIdentity();
                  final permissions = operationalPermissions
                      .where((code) =>
                          code.startsWith('correspondence.') ||
                          code.startsWith('documents.'))
                      .toList()..sort();
                  content = identity == null || !allowsCorrespondence()
                      ? const SizedBox.shrink()
                      : CorrespondenceModulePage(
                          key: ValueKey('correspondence-${identity.userId}-${identity.sessionId}-${permissions.join(",")}'),
                          identity: identity,
                          allowsAccess: allowsCorrespondence,
                          allowsDocumentAction: (code) {
                            return allowsCorrespondence() &&
                                const {
                                  'documents.view',
                                  'documents.create',
                                  'correspondence.update',
                                }.contains(code) &&
                                allowsSettingsAction(code);
                          },
                          allowsIncomingRegistration: () {
                            final role = UserRole.fromCode('administration');
                            return allowsCorrespondence() &&
                                allowsSettingsAction('correspondence.create') &&
                                role != null &&
                                _accessProfileRuntime?.controller.result.profile
                                    ?.hasRole(role) == true;
                          },
                          allowsPicAction: () {
                            final role = UserRole.fromCode('technical_officer');
                            return allowsCorrespondence() &&
                                allowsSettingsAction('correspondence.update') &&
                                role != null &&
                                _accessProfileRuntime?.controller.result.profile
                                    ?.hasRole(role) == true;
                          },
                          allowsIncomingClosure: () {
                            final role = UserRole.fromCode('unit_head');
                            return allowsCorrespondence() &&
                                allowsSettingsAction('correspondence.review') &&
                                role != null &&
                                _accessProfileRuntime?.controller.result.profile
                                    ?.hasRole(role) == true;
                          },
                          allowsAssignment: () {
                            final role = UserRole.fromCode('unit_head');
                            return allowsCorrespondence() &&
                                allowsSettingsAction('correspondence.assign') &&
                                role != null &&
                                _accessProfileRuntime?.controller.result.profile
                                    ?.hasRole(role) == true;
                          },
                          allowsFileUpdate: () {
                            final role = UserRole.fromCode('administration');
                            return allowsCorrespondence() &&
                                allowsSettingsAction('correspondence.update') &&
                                role != null &&
                                _accessProfileRuntime?.controller.result.profile
                                    ?.hasRole(role) == true;
                          },
                          allowsOutgoingAction: (operation) {
                            final profile = _accessProfileRuntime?.controller.result.profile;
                            bool hasRole(String code) {
                              final role = UserRole.fromCode(code);
                              return role != null && profile?.hasRole(role) == true;
                            }
                            if (!allowsCorrespondence()) return false;
                            return switch (operation) {
                              'submit' => allowsSettingsAction('correspondence.update') &&
                                  (hasRole('administration') || hasRole('technical_officer')),
                              'return' => allowsSettingsAction('correspondence.review') &&
                                  (hasRole('unit_head') || hasRole('management')),
                              'approve' => allowsSettingsAction('correspondence.review') &&
                                  allowsSettingsAction('correspondence.approve') &&
                                  (hasRole('unit_head') || hasRole('management')),
                              'sign' || 'send' => allowsSettingsAction('correspondence.update') &&
                                  hasRole('administration'),
                              _ => false,
                            };
                          },
                          allowsOutgoingRegistration: () {
                            final administration = UserRole.fromCode('administration');
                            final technical = UserRole.fromCode('technical_officer');
                            final profile = _accessProfileRuntime?.controller.result.profile;
                            return allowsCorrespondence() &&
                                allowsSettingsAction('correspondence.create') &&
                                ((administration != null && profile?.hasRole(administration) == true) ||
                                 (technical != null && profile?.hasRole(technical) == true));
                          },
                          permissions: Set<String>.unmodifiable(permissions),
                        );
                } else if (selected == AppDestination.profile) {
                  content = MyProfilePage(
                    key: ValueKey('my-profile-$_boundSessionId'),
                    onBack: () => select(AppDestination.dashboard),
                  );
                } else if (selected == AppDestination.staff) {
                  content = StaffManagementPage(
                    key: ValueKey('staff-$canManage-$canUpdate-$canCreate'),
                    registrationDraft: _registrationDraft,
                    canCreate: canCreate,
                    canManage: canManage,
                    canUpdate: canUpdate && canManage,
                    onBack: () => select(AppDestination.dashboard),
                  );
                } else if (isUnitHead) {
                  content = UnitHeadDashboardPage(
                    permissions: Set<String>.unmodifiable(
                      items.map((item) => item.permissionCode),
                    ),
                    onOpenStaff: canView
                        ? () => select(AppDestination.staff)
                        : null,
                    onOpenProfile: () => select(AppDestination.profile),
                  );
                } else if (isSystemAdmin) {
                  content = SystemAdminDashboardPage(
                    permissions: operationalPermissions,
                    onOpenStaff: canView
                        ? () => select(AppDestination.staff)
                        : null,
                    onOpenProfile: () => select(AppDestination.profile),
                  );
                } else if (isTechnicalOfficer) {
                  content = TechnicalDashboardPage(
                    permissions: Set<String>.unmodifiable(
                      items.map((item) => item.permissionCode),
                    ),
                    onOpenProfile: () => select(AppDestination.profile),
                  );
                } else if (isAdministration) {
                  content = AdministrationDashboardPage(
                    permissions: Set<String>.unmodifiable(
                      items.map((item) => item.permissionCode),
                    ),
                    onOpenProfile: () => select(AppDestination.profile),
                  );
                } else if (isOperationalSupport) {
                  content = OperationalSupportDashboardPage(
                    permissions: operationalPermissions,
                    onOpenProfile: () => select(AppDestination.profile),
                  );
                } else if (isFinance) {
                  content = FinanceDashboardPage(
                    permissions: operationalPermissions,
                    onOpenProfile: () => select(AppDestination.profile),
                  );
                } else {
                  final isDark = Theme.of(context).brightness == Brightness.dark;
                  content = ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text('Dashboard', style: AppTypography.headingLarge(isDark)),
                      const SizedBox(height: 12),
                      AppCard(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Selamat datang ke UPP ONE',
                            style: AppTypography.headingSmall(isDark)),
                          const SizedBox(height: 8),
                          Text('Dashboard mengikut peranan akan dibangunkan dalam modul seterusnya.',
                            style: AppTypography.bodyMedium(isDark)),
                        ],
                      )),
                    ],
                  );
                }
                return ApplicationShellPage(
                  key: ValueKey('shell-$_boundSessionId'),
                  items: items,
                  selected: selected,
                  onSelect: select,
                  onLogout: () => unawaited(_confirmLogout()),
                  onToggleTheme: widget.onToggleTheme,
                  content: content,
                  settingsPermissions: operationalPermissions,
                  allowsSettingsAction: allowsSettingsAction,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildGuard(context);
  }

  @override
  void dispose() {
    _registrationDraft.clear();
    _dismissLogoutDialog();
    
    _stopAccessProfileRuntime();
   
    _lifecycle?.removeListener(
      _onStateChanged,
    );

    _lifecycle?.dispose();

    _coordinator?.removeListener(
      _onStateChanged,
    );

    _coordinator?.dispose();

    _inactivityController.removeListener(
      _onStateChanged,
    );

    _inactivityController.dispose();

    _sessionController.removeListener(
      _onStateChanged,
    );

    _sessionController.dispose();

    super.dispose();
  }
}
