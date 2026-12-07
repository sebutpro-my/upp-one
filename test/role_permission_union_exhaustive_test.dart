import 'package:flutter_test/flutter_test.dart';

import 'package:upp_one/core/models/user_role.dart';
import 'package:upp_one/core/models/user_permission.dart';
import 'package:upp_one/core/models/user_access_profile.dart';
import 'package:upp_one/core/security/access_policy.dart';
import 'package:upp_one/core/security/role_permission_matrix.dart';

// UPP ONE
// H-E3A-1I-5
// Exhaustive Role Union and Access Policy
//
// Independent approved reference matrix.
//
// 255 non-empty role combinations.
// 1 empty-role security test.
// 256 additional automated tests.

const _userId = 'union-test-user';

// ==========================================
// INDEPENDENT APPROVED REFERENCE MATRIX
// ==========================================

const _approvedPermissions = <UserRole, String>{
  UserRole.systemAdmin: '''
    dashboard.view
    accounts.view
    accounts.create
    accounts.update
    accounts.manage
    settings.view
    settings.manage
    audit.view
    audit.export
  ''',

  UserRole.management: '''
    dashboard.view
    correspondence.view
    correspondence.review
    correspondence.approve
    documents.view
    documents.review
    documents.approve
    tasks.view
    tasks.assign
    tasks.review
    projects.view
    projects.review
    projects.approve
    finance.view
    finance.review
    finance.approve
    activities.view
    activities.review
    activities.approve
    reports.view
    reports.review
    reports.approve
    reports.export
    accounts.view
    audit.view
  ''',

  UserRole.unitHead: '''
    dashboard.view
    correspondence.view
    correspondence.assign
    correspondence.review
    correspondence.approve
    correspondence.archive
    correspondence.export
    documents.view
    documents.review
    documents.assign
    documents.approve
    documents.archive
    documents.export
    documents.manage
    tasks.view
    tasks.create
    tasks.update
    tasks.assign
    tasks.review
    tasks.approve
    projects.view
    projects.assign
    projects.review
    projects.approve
    finance.view
    finance.review
    finance.approve
    activities.view
    activities.create
    activities.update
    activities.review
    activities.approve
    reports.view
    reports.review
    reports.export
    reports.approve
    accounts.view
    settings.view
    settings.manage
    audit.view
  ''',

  UserRole.technicalOfficer: '''
    dashboard.view
    correspondence.view
    correspondence.create
    correspondence.update
    documents.view
    documents.create
    documents.update
    documents.export
    documents.review
    tasks.view
    tasks.update
    projects.view
    projects.create
    projects.update
    projects.export
    finance.view
    finance.update
    activities.view
    activities.create
    activities.update
    reports.view
    reports.create
    reports.update
    reports.export
  ''',

  UserRole.administration: '''
    dashboard.view
    correspondence.view
    correspondence.create
    correspondence.update
    correspondence.archive
    correspondence.export
    documents.view
    documents.create
    documents.update
    documents.archive
    documents.export
    tasks.view
    tasks.update
    projects.view
    activities.view
    activities.create
    activities.update
    reports.view
    reports.create
    reports.update
    reports.export
  ''',

  UserRole.finance: '''
    dashboard.view
    correspondence.view
    documents.view
    documents.create
    documents.update
    documents.review
    documents.export
    tasks.view
    tasks.update
    projects.view
    finance.view
    finance.create
    finance.update
    finance.review
    finance.export
    activities.view
    reports.view
    reports.create
    reports.update
    reports.review
    reports.export
  ''',

  UserRole.operationalSupport: '''
    dashboard.view
    correspondence.view
    correspondence.update
    documents.view
    tasks.view
    tasks.update
    activities.view
  ''',

  UserRole.viewer: '''
    dashboard.view
    correspondence.view
    documents.view
    tasks.view
    projects.view
    activities.view
    reports.view
  ''',
};

final _referenceMatrix =
    _approvedPermissions.map(
  (role, codes) => MapEntry(
    role,
    codes.trim().split(RegExp(r'\s+')).toSet(),
  ),
);

// ==========================================
// ALL POSSIBLE MODULE-ACTION PERMISSIONS
// ==========================================

final _allPermissions = <UserPermission>{
  for (final module in AccessModule.values)
    for (final action in AccessAction.values)
      UserPermission(
        module: module,
        action: action,
      ),
};

// ==========================================
// GENERATE ROLE COMBINATIONS
// ==========================================

Set<UserRole> _rolesForMask(int mask) {
  final roles = <UserRole>{};

  for (var i = 0; i < UserRole.values.length; i++) {
    if ((mask & (1 << i)) != 0) {
      roles.add(UserRole.values[i]);
    }
  }

  return roles;
}

// ==========================================
// INDEPENDENT EXPECTED UNION
// ==========================================

Set<String> _expectedCodes(
  Set<UserRole> roles,
) {
  final result = <String>{};

  for (final role in roles) {
    result.addAll(_referenceMatrix[role]!);
  }

  return result;
}

Set<String> _permissionCodes(
  Set<UserPermission> permissions,
) {
  return permissions
      .map((permission) => permission.code)
      .toSet();
}

// ==========================================
// ACCESS POLICY FACTORY
// ==========================================

AccessPolicy _createPolicy({
  required Set<UserRole> roles,
  UserAccessStatus status =
      UserAccessStatus.active,
  bool authenticated = true,
  bool verified = true,
  bool includeProfile = true,
  String? currentUserId = _userId,
}) {
  return AccessPolicy(
    currentUserId: currentUserId,
    isAuthenticated: authenticated,
    isProfileVerified: verified,
    profile: includeProfile
        ? UserAccessProfile(
            userId: _userId,
            roles: roles,
            status: status,
          )
        : null,
  );
}

// ==========================================
// VERIFY COMPLETE ACCESS DENIAL
// ==========================================

void _expectDenied(
  AccessPolicy policy,
  String reason,
) {
  expect(
    policy.isEligibleForAccess,
    isFalse,
    reason: reason,
  );

  expect(
    policy.effectivePermissions,
    isEmpty,
    reason: reason,
  );

  for (final permission in _allPermissions) {
    expect(
      policy.evaluate(permission).isDenied,
      isTrue,
      reason: '$reason: ${permission.code}',
    );

    expect(
      policy.allows(
        module: permission.module,
        action: permission.action,
      ),
      isFalse,
      reason: '$reason: ${permission.code}',
    );
  }

  const dashboard = UserPermission(
    module: AccessModule.dashboard,
    action: AccessAction.view,
  );

  expect(
    policy.evaluateAny({dashboard}).isDenied,
    isTrue,
    reason: reason,
  );

  expect(
    policy.evaluateAll({dashboard}).isDenied,
    isTrue,
    reason: reason,
  );
}

// ==========================================
// TEST SUITE
// ==========================================

void main() {
  group('Exhaustive Role Union and Access Policy', () {
    setUpAll(() {
      expect(UserRole.values.length, 8);
      expect(AccessModule.values.length, 11);
      expect(AccessAction.values.length, 10);

      expect(_allPermissions.length, 110);

      expect(
        _referenceMatrix.keys.toSet(),
        UserRole.values.toSet(),
      );

      var totalAssignments = 0;
      final uniqueCodes = <String>{};

      for (final codes in _referenceMatrix.values) {
        totalAssignments += codes.length;
        uniqueCodes.addAll(codes);

        for (final code in codes) {
          expect(
            UserPermission.fromCode(code),
            isNotNull,
          );
        }
      }

      expect(totalAssignments, 154);
      expect(uniqueCodes.length, 56);

      final combinationCount =
          (1 << UserRole.values.length) - 1;

      expect(combinationCount, 255);

      final distribution = <int, int>{};

      for (
        var mask = 1;
        mask <= combinationCount;
        mask++
      ) {
        final size = _rolesForMask(mask).length;

        distribution.update(
          size,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }

      expect(
        distribution,
        <int, int>{
          1: 8,
          2: 28,
          3: 56,
          4: 70,
          5: 56,
          6: 28,
          7: 8,
          8: 1,
        },
      );
    });

    // ======================================
    // ALL 255 NON-EMPTY ROLE COMBINATIONS
    // ======================================

    final limit = 1 << UserRole.values.length;

    for (var mask = 1; mask < limit; mask++) {
      final roles = _rolesForMask(mask);

      final roleNames = roles
          .map((role) => role.name)
          .join(' + ');

      test(
        'Combination $mask: $roleNames',
        () {
          final expected = _expectedCodes(roles);

          // Exact union of permissions.

          final actual =
              RolePermissionMatrix
                  .permissionsForRoles(roles);

          expect(
            _permissionCodes(actual),
            expected,
          );

          expect(
            actual.length,
            expected.length,
          );

          // Order-independent union.

          final reversedRoles =
              roles.toList().reversed.toSet();

          expect(
            RolePermissionMatrix
                .permissionsForRoles(reversedRoles),
            actual,
          );

          // Verify immutable matrix result.

          expect(
            () => actual.clear(),
            throwsUnsupportedError,
          );

          // Valid active account.

          final policy = _createPolicy(
            roles: roles,
          );

          expect(
            policy.isEligibleForAccess,
            isTrue,
          );

          expect(
            _permissionCodes(
              policy.effectivePermissions,
            ),
            expected,
          );

          expect(
            policy.effectivePermissions.length,
            expected.length,
          );

          // Check all 110 module-action pairs.

          final allowed = <UserPermission>{};
          final denied = <UserPermission>{};

          for (final permission in _allPermissions) {
            final shouldAllow =
                expected.contains(permission.code);

            expect(
              policy.evaluate(permission).isAllowed,
              shouldAllow,
              reason: '$roleNames: ${permission.code}',
            );

            expect(
              policy.allows(
                module: permission.module,
                action: permission.action,
              ),
              shouldAllow,
              reason: '$roleNames: ${permission.code}',
            );

            if (shouldAllow) {
              allowed.add(permission);
            } else {
              denied.add(permission);
            }
          }

          expect(
            allowed.length,
            expected.length,
          );

          expect(
            allowed.length + denied.length,
            110,
          );

          expect(allowed, isNotEmpty);
          expect(denied, isNotEmpty);

          // Evaluate ANY and ALL permissions.

          expect(
            policy.evaluateAny(allowed).isAllowed,
            isTrue,
          );

          expect(
            policy.evaluateAll(allowed).isAllowed,
            isTrue,
          );

          expect(
            policy.evaluateAny(denied).isDenied,
            isTrue,
          );

          expect(
            policy.evaluateAll(denied).isDenied,
            isTrue,
          );

          final mixed = <UserPermission>{
            allowed.first,
            denied.first,
          };

          expect(
            policy.evaluateAny(mixed).isAllowed,
            isTrue,
          );

          expect(
            policy.evaluateAll(mixed).isDenied,
            isTrue,
          );

          // Empty permission requests denied.

          expect(
            policy.evaluateAny({}).isDenied,
            isTrue,
          );

          expect(
            policy.evaluateAll({}).isDenied,
            isTrue,
          );

          // Inactive account.

          _expectDenied(
            _createPolicy(
              roles: roles,
              status: UserAccessStatus.inactive,
            ),
            'Inactive account',
          );

          // Suspended account.

          _expectDenied(
            _createPolicy(
              roles: roles,
              status: UserAccessStatus.suspended,
            ),
            'Suspended account',
          );

          // Pending account.

          _expectDenied(
            _createPolicy(
              roles: roles,
              status: UserAccessStatus.pending,
            ),
            'Pending account',
          );

          // Unverified access profile.

          _expectDenied(
            _createPolicy(
              roles: roles,
              verified: false,
            ),
            'Unverified profile',
          );

          // Unauthenticated user.

          _expectDenied(
            _createPolicy(
              roles: roles,
              authenticated: false,
            ),
            'Unauthenticated user',
          );

          // Identity mismatch.

          _expectDenied(
            _createPolicy(
              roles: roles,
              currentUserId: 'different-user',
            ),
            'Identity mismatch',
          );

          // Missing identity.

          _expectDenied(
            _createPolicy(
              roles: roles,
              currentUserId: null,
            ),
            'Missing identity',
          );

          // Missing access profile.

          _expectDenied(
            _createPolicy(
              roles: roles,
              includeProfile: false,
            ),
            'Missing profile',
          );
        },
      );
    }

    // ======================================
    // EMPTY ROLE SECURITY REGRESSION
    // ======================================

    test('Empty role combination denies all access', () {
      final emptyRoles = <UserRole>{};

      expect(
        RolePermissionMatrix
            .permissionsForRoles(emptyRoles),
        isEmpty,
      );

      final policy = _createPolicy(
        roles: emptyRoles,
      );

      _expectDenied(
        policy,
        'No assigned roles',
      );
    });
  });
}
