import 'package:flutter/widgets.dart';

import '../core/models/access_profile_result.dart';
import '../core/models/user_permission.dart';
import '../core/security/access_policy.dart';

class AccessGuard extends StatelessWidget {
  final AccessProfileResult result;

  final AccessPolicy policy;

  final bool runtimeAllowsAccess;

  final UserPermission requiredPermission;

  final Widget loadingContent;

  final Widget blockedContent;

  final Widget child;

  const AccessGuard({
    super.key,
    required this.result,
    required this.policy,
    required this.runtimeAllowsAccess,
    required this.requiredPermission,
    required this.loadingContent,
    required this.blockedContent,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (result.isIdle ||
        result.isLoading) {
      return loadingContent;
    }

    if (!runtimeAllowsAccess ||
        !result.isReady ||
        !policy.isEligibleForAccess) {
      return blockedContent;
    }

    final verifiedProfile = result.profile;

    if (verifiedProfile == null ||
        !identical(
          verifiedProfile,
          policy.profile,
        )) {
      return blockedContent;
    }

    final decision = policy.evaluate(
      requiredPermission,
    );

    if (!decision.isAllowed) {
      return blockedContent;
    }

    return child;
  }
}
