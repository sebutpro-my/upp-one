import 'package:flutter/foundation.dart';

import '../models/access_profile_result.dart';
import '../models/user_access_profile.dart';
import '../security/access_policy.dart';
import '../services/supabase_access_profile_service.dart';

class AccessProfileController extends ChangeNotifier {
  factory AccessProfileController({
    required AccessSessionIdentity? Function()
        identityProvider,
    required bool Function()
        isRecoveryRestricted,
    required Future<AccessProfileResult> Function()
        fetchProfile,
  }) {
    return AccessProfileController._(
      identityProvider,
      isRecoveryRestricted,
      fetchProfile,
    );
  }

  AccessProfileController._(
    this._identityProvider,
    this._isRecoveryRestricted,
    this._fetchProfile,
  );

  final AccessSessionIdentity? Function()
      _identityProvider;

  final bool Function()
      _isRecoveryRestricted;

  final Future<AccessProfileResult> Function()
      _fetchProfile;

  AccessProfileResult _result =
      const AccessProfileResult.idle();

  AccessSessionIdentity? _verifiedIdentity;

  int _generation = 0;

  bool _disposed = false;

  AccessSessionIdentity? _readIdentity() {
    try {
      final identity = _identityProvider();

      if (identity == null ||
          !identity.isValid) {
        return null;
      }

      return identity;
    } catch (_) {
      return null;
    }
  }

  bool _recoveryBlocked() {
    try {
      return _isRecoveryRestricted();
    } catch (_) {
      return true;
    }
  }

  AccessProfileResult get result {
    if (_disposed) {
      return const AccessProfileResult.idle();
    }

    if (_recoveryBlocked()) {
      return const AccessProfileResult.denied(
        error:
            AccessProfileError.recoveryRestricted,
      );
    }

    if (_result.isReady) {
      final currentIdentity = _readIdentity();

      if (currentIdentity == null ||
          !(_verifiedIdentity?.matches(
                currentIdentity,
              ) ??
              false)) {
        return const AccessProfileResult.denied(
          error:
              AccessProfileError.sessionChanged,
        );
      }
    }

    return _result;
  }

  bool get isLoading => result.isLoading;

  bool get isReady => result.isReady;

  bool get isDenied => result.isDenied;

  bool get hasError => result.hasError;

  UserAccessProfile? get profile {
    final currentResult = result;

    if (!currentResult.isReady) {
      return null;
    }

    return currentResult.profile;
  }

  AccessPolicy get policy {
    final identity = _readIdentity();

    final currentResult = result;

    final verified =
        !_disposed &&
        !_recoveryBlocked() &&
        identity != null &&
        currentResult.isReady &&
        (_verifiedIdentity?.matches(
              identity,
            ) ??
            false);

    return AccessPolicy(
      currentUserId: identity?.userId,
      isAuthenticated:
          !_disposed && identity != null,
      isProfileVerified: verified,
      profile:
          verified ? currentResult.profile : null,
    );
  }

  bool get allowsProtectedContent =>
      policy.isEligibleForAccess;

  Future<void> load() async {
    if (_disposed) {
      return;
    }

    final generation = ++_generation;

    _verifiedIdentity = null;

    if (_recoveryBlocked()) {
      _publish(
        const AccessProfileResult.denied(
          error:
              AccessProfileError.recoveryRestricted,
        ),
      );

      return;
    }

    final originalIdentity = _readIdentity();

    if (originalIdentity == null) {
      _publish(
        const AccessProfileResult.denied(
          error:
              AccessProfileError.unauthenticated,
        ),
      );

      return;
    }

    _publish(
      const AccessProfileResult.loading(),
    );

    if (!_isCurrent(generation)) {
      return;
    }

    AccessProfileResult response;

    try {
      response = await _fetchProfile();
    } catch (_) {
      response =
          const AccessProfileResult.failed(
        error:
            AccessProfileError.requestFailed,
      );
    }

    if (!_isCurrent(generation)) {
      return;
    }

    if (_recoveryBlocked()) {
      _publish(
        const AccessProfileResult.denied(
          error:
              AccessProfileError.recoveryRestricted,
        ),
      );

      return;
    }

    final currentIdentity = _readIdentity();

    if (!originalIdentity.matches(
      currentIdentity,
    )) {
      _publish(
        const AccessProfileResult.denied(
          error:
              AccessProfileError.sessionChanged,
        ),
      );

      return;
    }

    if (response.isReady) {
      final loadedProfile = response.profile;

      if (loadedProfile == null ||
          !loadedProfile.matchesIdentity(
            originalIdentity.userId,
          )) {
        _publish(
          const AccessProfileResult.denied(
            error:
                AccessProfileError.identityMismatch,
          ),
        );

        return;
      }

      _verifiedIdentity = originalIdentity;

      _publish(response);

      return;
    }

    if (response.isIdle ||
        response.isLoading) {
      _publish(
        const AccessProfileResult.failed(
          error:
              AccessProfileError.invalidData,
        ),
      );

      return;
    }

    _publish(response);
  }

  Future<void> refresh() => load();

  void recheckIdentity() {
    if (_disposed) {
      return;
    }

    if (_recoveryBlocked()) {
      invalidate(
        error:
            AccessProfileError.recoveryRestricted,
      );

      return;
    }

    final currentIdentity = _readIdentity();

    if (currentIdentity == null) {
      invalidate(
        error:
            AccessProfileError.unauthenticated,
      );

      return;
    }

    if (_verifiedIdentity != null &&
        !_verifiedIdentity!.matches(
          currentIdentity,
        )) {
      invalidate(
        error:
            AccessProfileError.sessionChanged,
      );
    }
  }

  void invalidate({
    AccessProfileError error =
        AccessProfileError.sessionChanged,
  }) {
    if (_disposed) {
      return;
    }

    _generation++;

    _verifiedIdentity = null;

    _publish(
      AccessProfileResult.denied(
        error: error,
      ),
    );
  }

  void clear() {
    if (_disposed) {
      return;
    }

    _generation++;

    _verifiedIdentity = null;

    _publish(
      const AccessProfileResult.idle(),
    );
  }

  bool _isCurrent(int generation) {
    return !_disposed &&
        generation == _generation;
  }

  void _publish(AccessProfileResult value) {
    if (_disposed) {
      return;
    }

    _result = value;

    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;

    _generation++;

    _verifiedIdentity = null;

    _result =
        const AccessProfileResult.idle();

    super.dispose();
  }
}
