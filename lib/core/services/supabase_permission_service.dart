import 'dart:async';

import 'supabase_access_profile_service.dart';
import 'supabase_service.dart';

enum PermissionReadError {
  serviceUnavailable,
  recoveryRestricted,
  unauthenticated,
  sessionChanged,
  invalidData,
  timeout,
  requestFailed,
}

class PermissionReadException implements Exception {
  final PermissionReadError error;

  const PermissionReadException(
    this.error,
  );
}

class SupabasePermissionService {
  SupabasePermissionService._();

  static const Duration requestTimeout =
      Duration(seconds: 15);

  static Future<List<Map<String, Object?>>> fetch({
    required AccessSessionIdentity expectedIdentity,
    Duration timeout = requestTimeout,
  }) {
    return fetchWith(
      expectedIdentity: expectedIdentity,

      isServiceReady: () =>
          SupabaseService.isInitialized,

      isRecoveryRestricted: () =>
          SupabaseService.recoverySession
              .blocksNormalAccess,

      identityProvider:
          SupabaseAccessProfileService.currentIdentity,

      readPermissions: () async {
        final data =
            await SupabaseService.client
                .from('role_permission_assignments')
                .select(
                  'role_code, permission_code',
                );

        return data;
      },
      timeout: timeout,
    );
  }

  static Future<List<Map<String, Object?>>> fetchWith({
    required AccessSessionIdentity expectedIdentity,

    required bool Function()
        isServiceReady,

    required bool Function()
        isRecoveryRestricted,

    required AccessSessionIdentity? Function()
        identityProvider,

    required Future<Object?> Function()
        readPermissions,

    Duration timeout = requestTimeout,
  }) async {
    try {
      if (!isServiceReady()) {
        throw const PermissionReadException(
          PermissionReadError.serviceUnavailable,
        );
      }

      if (isRecoveryRestricted()) {
        throw const PermissionReadException(
          PermissionReadError.recoveryRestricted,
        );
      }

      final originalIdentity =
          identityProvider();

      if (originalIdentity == null ||
          !originalIdentity.isValid ||
          !expectedIdentity.isValid) {
        throw const PermissionReadException(
          PermissionReadError.unauthenticated,
        );
      }

      if (!expectedIdentity.matches(
        originalIdentity,
      )) {
        throw const PermissionReadException(
          PermissionReadError.sessionChanged,
        );
      }

      final data = await readPermissions()
          .timeout(timeout);

      if (!isServiceReady()) {
        throw const PermissionReadException(
          PermissionReadError.serviceUnavailable,
        );
      }

      if (isRecoveryRestricted()) {
        throw const PermissionReadException(
          PermissionReadError.recoveryRestricted,
        );
      }

      final currentIdentity =
          identityProvider();

      if (!expectedIdentity.matches(
        currentIdentity,
      )) {
        throw const PermissionReadException(
          PermissionReadError.sessionChanged,
        );
      }

      if (data is! List) {
        throw const PermissionReadException(
          PermissionReadError.invalidData,
        );
      }

      final rows = <Map<String, Object?>>[];

      for (final row in data) {
        if (row is! Map) {
          throw const PermissionReadException(
            PermissionReadError.invalidData,
          );
        }

        final roleCode = row['role_code'];

        final permissionCode =
            row['permission_code'];

        if (roleCode is! String ||
            permissionCode is! String ||
            roleCode.isEmpty ||
            permissionCode.isEmpty ||
            roleCode != roleCode.trim() ||
            permissionCode !=
                permissionCode.trim()) {
          throw const PermissionReadException(
            PermissionReadError.invalidData,
          );
        }

        rows.add(
          Map<String, Object?>.unmodifiable(
            {
              'role_code': roleCode,
              'permission_code': permissionCode,
            },
          ),
        );
      }

      return List<Map<String, Object?>>
          .unmodifiable(rows);

    } on PermissionReadException {
      rethrow;

    } on TimeoutException {
      throw const PermissionReadException(
        PermissionReadError.timeout,
      );

    } catch (_) {
      throw const PermissionReadException(
        PermissionReadError.requestFailed,
      );
    }
  }
}
