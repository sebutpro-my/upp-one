// UPP ONE — Module 2.3D-2. Feature lifetime ownership.
import '../../../core/services/supabase_access_profile_service.dart';
import '../controllers/correspondence_mutation_controller.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../repositories/correspondence_repository.dart';
import '../repositories/supabase_correspondence_repository.dart';

/// Owns one set of controllers for one verified access scope.
/// The protected widget owner must synchronize on access changes and
/// dispose on removal. Never retain this object across session changes.
class CorrespondenceRuntime {
  final CorrespondenceReadScope scope;
  final CorrespondenceListController list;
  final CorrespondenceDetailController detail;
  final FileReferenceController files;
  final CorrespondenceMutationController mutation;

  bool _invalidated = false;
  bool _disposed = false;

  CorrespondenceRuntime._(this.scope, CorrespondenceRepository repository)
      : list = CorrespondenceListController(scope, repository),
        detail = CorrespondenceDetailController(scope, repository),
        files = FileReferenceController(scope, repository),
        mutation = CorrespondenceMutationController(scope, repository);

  /// The callback must read live Foundation policy and lifecycle state,
  /// not a permission snapshot captured during widget construction.
  factory CorrespondenceRuntime.foundation({
    required AccessSessionIdentity identity,
    required bool Function() allowsAccess,
  }) => CorrespondenceRuntime.withDependencies(
    scope: CorrespondenceReadScope.foundation(
      identity: identity,
      allowsAccess: allowsAccess,
    ),
    repository: SupabaseCorrespondenceRepository(),
  );

  factory CorrespondenceRuntime.withDependencies({
    required CorrespondenceReadScope scope,
    required CorrespondenceRepository repository,
  }) {
    if (!scope.isCurrent) {
      throw StateError('Correspondence access is unavailable.');
    }
    return CorrespondenceRuntime._(scope, repository);
  }

  bool get isAvailable => !_disposed && !_invalidated && scope.isCurrent;

  /// Call when the live Foundation policy, identity or lifecycle changes.
  /// Invalidated controllers are never reactivated; create a fresh runtime
  /// after authorization has been verified again.
  bool synchronizeAccess() {
    if (!isAvailable) {
      invalidate();
      return false;
    }
    return true;
  }

  void invalidate() {
    if (_disposed || _invalidated) {
      return;
    }
    _invalidated = true;
    list.invalidate();
    detail.invalidate();
    files.invalidate();
    mutation.invalidate();
  }

  /// Does not cancel or reverse already dispatched server transactions.
  /// The next authorized screen must reconcile uncertain writes before retry.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    list.dispose();
    detail.dispose();
    files.dispose();
    mutation.dispose();
  }
}
