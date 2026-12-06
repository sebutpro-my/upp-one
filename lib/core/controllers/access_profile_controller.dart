import 'dart:async';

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
    Duration? maxProfileAge,
    DateTime Function()? clock,
  }) {
    if (maxProfileAge != null &&
        maxProfileAge.inMicroseconds <= 0) {
      throw ArgumentError.value(
        maxProfileAge,
        'maxProfileAge',
        'Profile age must be positive.',
      );
    }

    return AccessProfileController._(
      identityProvider,
      isRecoveryRestricted,
      fetchProfile,
      maxProfileAge,
      clock ?? DateTime.now,
    );
  }

  AccessProfileController._(
    this._identityProvider,
    this._isRecoveryRestricted,
    this._fetchProfile,
    this._maxProfileAge,
    this._clock,
  );

  static const revalidationTimeout =
      Duration(seconds: 15);

  static const defaultMaxProfileAge =
      Duration(seconds: 90);

  final AccessSessionIdentity? Function()
      _identityProvider;

  final bool Function()
      _isRecoveryRestricted;

  final Future<AccessProfileResult> Function()
      _fetchProfile;

  final Duration? _maxProfileAge;

  final DateTime Function() _clock;

  AccessProfileResult _result =
      const AccessProfileResult.idle();

  AccessSessionIdentity? _verifiedIdentity;

  AccessSessionIdentity? _pendingIdentity;

  DateTime? _lastVerifiedAt;

  int _generation = 0;

  int? _requestGeneration;

  int? _revalidationGeneration;

  bool _disposed = false;

  DateTime? get lastVerifiedAt =>
      _disposed ? null : _lastVerifiedAt;

  bool get isRequestInProgress =>
      !_disposed &&
      _requestGeneration != null;

  bool get isRevalidating =>
      !_disposed &&
      _revalidationGeneration != null;

  bool get isProfileFresh {
    if (_disposed || !_result.isReady) {
      return false;
    }

    final verifiedAt = _lastVerifiedAt;

    if (verifiedAt == null) {
      return false;
    }

    final maxAge = _maxProfileAge;

    if (maxAge == null) {
      return true;
    }

    try {
      final age = _clock()
          .toUtc()
          .difference(verifiedAt);

      return !age.isNegative &&
          age.compareTo(maxAge) < 0;
    } catch (_) {
      return false;
    }
  }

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

      if (!isProfileFresh) {
        return const AccessProfileResult.failed(
          error: AccessProfileError.timeout,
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

  Future<void> load() =>
      _requestProfile(silent: false);

  Future<void> refresh() => load();

  Future<void> revalidate() async {
    if (_disposed ||
        isRequestInProgress) {
      return;
    }

    if (_recoveryBlocked()) {
      invalidate(
        error:
            AccessProfileError.recoveryRestricted,
      );

      return;
    }

    recheckIdentity();

    if (!allowsProtectedContent) {
      return;
    }

    await _requestProfile(silent: true);
  }

  Future<void> _requestProfile({
    required bool silent,
  }) async {
    if (_disposed) {
      return;
    }

    if (silent &&
        (isRequestInProgress ||
            !allowsProtectedContent)) {
      return;
    }

    final generation = ++_generation;

    _requestGeneration = generation;

    _revalidationGeneration =
        silent ? generation : null;

    _pendingIdentity = null;

    if (!silent) {
      _verifiedIdentity = null;

      _lastVerifiedAt = null;
    }

    try {
      if (_recoveryBlocked()) {
        _finishRequest(
          generation,
          const AccessProfileResult.denied(
            error: AccessProfileError
                .recoveryRestricted,
          ),
        );

        return;
      }

      final originalIdentity = _readIdentity();

      if (originalIdentity == null) {
        _finishRequest(
          generation,
          const AccessProfileResult.denied(
            error:
                AccessProfileError.unauthenticated,
          ),
        );

        return;
      }

      _pendingIdentity = originalIdentity;

      if (silent) {
        if (!(_verifiedIdentity?.matches(
                  originalIdentity,
                ) ??
                false)) {
          _finishRequest(
            generation,
            const AccessProfileResult.denied(
              error:
                  AccessProfileError.sessionChanged,
            ),
          );

          return;
        }

        notifyListeners();
      } else {
        _publish(
          const AccessProfileResult.loading(),
        );
      }

      if (!_isCurrent(generation)) {
        return;
      }

      AccessProfileResult response;

      try {
        if (silent) {
          response = await _fetchProfile()
              .timeout(revalidationTimeout);
        } else {
          response = await _fetchProfile();
        }
      } on TimeoutException {
        response =
            const AccessProfileResult.failed(
          error: AccessProfileError.timeout,
        );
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
        _finishRequest(
          generation,
          const AccessProfileResult.denied(
            error: AccessProfileError
                .recoveryRestricted,
          ),
        );

        return;
      }

      final currentIdentity = _readIdentity();

      if (!originalIdentity.matches(
        currentIdentity,
      )) {
        _finishRequest(
          generation,
          const AccessProfileResult.denied(
            error:
                AccessProfileError.sessionChanged,
          ),
        );

        return;
      }

      if (silent && !isProfileFresh) {
        _finishRequest(
          generation,
          const AccessProfileResult.failed(
            error: AccessProfileError.timeout,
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
          _finishRequest(
            generation,
            const AccessProfileResult.denied(
              error: AccessProfileError
                  .identityMismatch,
            ),
          );

          return;
        }

        _verifiedIdentity = originalIdentity;

        _finishRequest(
          generation,
          response,
        );

        return;
      }

      if (response.isIdle ||
          response.isLoading) {
        _finishRequest(
          generation,
          const AccessProfileResult.failed(
            error:
                AccessProfileError.invalidData,
          ),
        );

        return;
      }

      _finishRequest(
        generation,
        response,
      );
    } finally {
      if (_requestGeneration == generation) {
        _requestGeneration = null;

        _pendingIdentity = null;
      }

      if (_revalidationGeneration == generation) {
        _revalidationGeneration = null;
      }
    }
  }

  void _finishRequest(
    int generation,
    AccessProfileResult value,
  ) {
    if (!_isCurrent(generation)) {
      return;
    }

    var finalResult = value;

    if (finalResult.isReady) {
      try {
        _lastVerifiedAt = _clock().toUtc();
      } catch (_) {
        finalResult =
            const AccessProfileResult.failed(
          error:
              AccessProfileError.serviceUnavailable,
        );
      }
    }

    if (!finalResult.isReady) {
      _verifiedIdentity = null;

      _lastVerifiedAt = null;
    }

    _pendingIdentity = null;

    _requestGeneration = null;

    _revalidationGeneration = null;

    _publish(finalResult);
  }

  void enforceProfileFreshness() {
    if (_disposed) {
      return;
    }

    recheckIdentity();

    if (_result.isReady &&
        !isProfileFresh) {
      invalidate(
        error: AccessProfileError.timeout,
      );
    }
  }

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

    final pendingIdentity =
        _pendingIdentity;

    if (pendingIdentity != null &&
        !pendingIdentity.matches(
          currentIdentity,
        )) {
      invalidate(
        error:
            AccessProfileError.sessionChanged,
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

    _requestGeneration = null;

    _revalidationGeneration = null;

    _verifiedIdentity = null;

    _pendingIdentity = null;

    _lastVerifiedAt = null;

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

    _requestGeneration = null;

    _revalidationGeneration = null;

    _verifiedIdentity = null;

    _pendingIdentity = null;

    _lastVerifiedAt = null;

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

    _requestGeneration = null;

    _revalidationGeneration = null;

    _verifiedIdentity = null;

    _pendingIdentity = null;

    _lastVerifiedAt = null;

    _result =
        const AccessProfileResult.idle();

    super.dispose();
  }
}
