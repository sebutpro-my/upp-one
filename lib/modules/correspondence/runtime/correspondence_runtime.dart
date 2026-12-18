// UPP ONE — Module 3.5C-1C. Feature lifetime ownership.
import '../../../core/services/supabase_access_profile_service.dart';
import '../controllers/correspondence_live_mutation_controller.dart';
import '../controllers/correspondence_mutation_controller.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../controllers/correspondence_transaction_recovery.dart';
import '../repositories/correspondence_repository.dart';
import '../repositories/supabase_correspondence_repository.dart';

/// Owns one set of controllers for one verified access scope.
/// Never retain this runtime across session changes.
/// Transaction recovery is borrowed from the session owner.
class CorrespondenceRuntime {
  final CorrespondenceReadScope scope;
  final CorrespondenceListController list;
  final CorrespondenceDetailController detail;
  final FileReferenceController files;
  final CorrespondenceMutationController mutation;
  final CorrespondenceLiveMutationController? liveMutation;

  bool _invalidated = false;
  bool _disposed = false;

  CorrespondenceRuntime._(
    this.scope,
    CorrespondenceRepository repository,
    CorrespondenceTransactionRecovery? transactionRecovery,
  ) : list = CorrespondenceListController(scope, repository),
      detail = CorrespondenceDetailController(scope, repository),
      files = FileReferenceController(scope, repository),
      mutation = CorrespondenceMutationController(scope, repository),
      liveMutation = transactionRecovery == null
          ? null
          : CorrespondenceLiveMutationController(
              scope, repository, transactionRecovery,
            );

  /// The callback must read live Foundation policy and lifecycle state,
  /// not a permission snapshot captured during widget construction.
  factory CorrespondenceRuntime.foundation({
    required AccessSessionIdentity identity,
    required bool Function() allowsAccess,
    CorrespondenceTransactionRecovery? transactionRecovery,
  }) => CorrespondenceRuntime.withDependencies(
    scope: CorrespondenceReadScope.foundation(
      identity: identity,
      allowsAccess: allowsAccess,
    ),
    repository: SupabaseCorrespondenceRepository(),
    transactionRecovery: transactionRecovery,
  );

  factory CorrespondenceRuntime.withDependencies({
    required CorrespondenceReadScope scope,
    required CorrespondenceRepository repository,
    CorrespondenceTransactionRecovery? transactionRecovery,
  }) {
    if (!scope.isCurrent) {
      throw StateError('Correspondence access is unavailable.');
    }
    return CorrespondenceRuntime._(scope, repository, transactionRecovery);
  }

  bool get isAvailable => !_disposed && !_invalidated && scope.isCurrent;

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
    liveMutation?.invalidate();
    list.invalidate();
    detail.invalidate();
    files.invalidate();
    mutation.invalidate();
  }

  /// Does not cancel or reverse already dispatched server transactions.
  /// Never dispose the session-owned transaction recovery here.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    liveMutation?.dispose();
    list.dispose();
    detail.dispose();
    files.dispose();
    mutation.dispose();
  }
}
