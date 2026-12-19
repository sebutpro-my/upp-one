// UPP ONE — Module 2.3C-2. Session-bound mutation state.
import '../models/correspondence_request_models.dart';
import '../models/correspondence_result_models.dart';
import '../repositories/correspondence_repository.dart';
import 'correspondence_read_controllers.dart';

enum CorrespondenceMutationPhase {
  idle, submitting, succeeded, conflict, failed, outcomeUnknown,
}

/// One instance per authorized session. The owner must invalidate on logout,
/// recovery or access revocation and dispose when leaving the feature.
/// A successful write does not automatically refresh any read controller.
class CorrespondenceMutationController extends ScopedCorrespondenceController {
  CorrespondenceMutationController(super.scope, this._repository);

  final CorrespondenceRepository _repository;
  CorrespondenceMutationPhase _phase = CorrespondenceMutationPhase.idle;
  CorrespondenceMutationResult? _result;
  CorrespondenceError? _error;
  CorrespondenceRequest? _pending;

  static const _creationNames = {
    'create_file_reference', 'register_incoming_correspondence',
    'create_outgoing_correspondence',
  };
  static const _mutationNames = {
    ..._creationNames,
    'update_file_reference', 'update_correspondence',
    'submit_correspondence', 'review_correspondence',
    'assign_correspondence', 'revoke_correspondence_assignment',
    'update_correspondence_assignment', 'complete_correspondence',
    'sign_correspondence', 'register_signed_correspondence', 'dispatch_correspondence',
  };

  CorrespondenceMutationPhase get phase =>
      canRead ? _phase : CorrespondenceMutationPhase.idle;
  CorrespondenceMutationResult? get result => canRead ? _result : null;
  CorrespondenceError? get error => canRead ? _error : null;
  bool get isBusy => canRead && _phase == CorrespondenceMutationPhase.submitting;
  bool get needsReconciliation =>
      canRead && _phase == CorrespondenceMutationPhase.outcomeUnknown;
  bool get canRetryCreation => needsReconciliation &&
      _creationNames.contains(_pending?.rpcName);

  /// Returns false when blocked, including duplicate in-flight submissions.
  /// True means a request was accepted, not necessarily committed.
  Future<bool> submit(CorrespondenceRequest request) async {
    if (!canRead) {
      invalidate();
      return false;
    }
    if (isBusy || needsReconciliation ||
        _phase == CorrespondenceMutationPhase.conflict) {
      return false;
    }
    if (!_mutationNames.contains(request.rpcName)) {
      return false;
    }
    await _execute(request);
    return true;
  }

  /// Explicit retry of the identical creation request, never a new UUID.
  Future<bool> retryCreation() async {
    if (!canRead) {
      invalidate();
      return false;
    }
    final request = _pending;
    if (!canRetryCreation || request == null) {
      return false;
    }
    await _execute(request);
    return true;
  }

  Future<void> _execute(CorrespondenceRequest request) async {
    final ticket = beginRequest();
    _pending = request;
    _result = null;
    _error = null;
    _phase = CorrespondenceMutationPhase.submitting;
    notifyListeners();
    if (!accepts(ticket)) {
      checkAfterRequest(ticket);
      return;
    }
    try {
      final response = await _repository.mutate(
        request, expectedIdentity: scope.identity,
      );
      if (!accepts(ticket)) {
        return;
      }
      _result = response;
      _pending = null;
      _phase = response.isConflict
          ? CorrespondenceMutationPhase.conflict
          : CorrespondenceMutationPhase.succeeded;
    } on CorrespondenceException catch (exception) {
      if (accepts(ticket)) {
        _handleError(exception.error);
      }
    } catch (_) {
      if (accepts(ticket)) {
        _handleError(CorrespondenceError.outcomeUnknown);
      }
    } finally {
      if (accepts(ticket)) {
        notifyListeners();
      } else {
        checkAfterRequest(ticket);
      }
    }
  }

  void _handleError(CorrespondenceError error) {
    switch (error) {
      case CorrespondenceError.sessionChanged:
      case CorrespondenceError.unauthenticated:
      case CorrespondenceError.recoveryRestricted:
      case CorrespondenceError.accessDenied:
      case CorrespondenceError.serviceUnavailable:
        invalidate();
        return;
      case CorrespondenceError.invalidInput:
      case CorrespondenceError.duplicate:
      case CorrespondenceError.notFound:
        _pending = null;
        _error = error;
        _phase = CorrespondenceMutationPhase.failed;
        return;
      case CorrespondenceError.outcomeUnknown:
      case CorrespondenceError.timeout:
      case CorrespondenceError.requestFailed:
      case CorrespondenceError.invalidData:
        _error = CorrespondenceError.outcomeUnknown;
        _phase = CorrespondenceMutationPhase.outcomeUnknown;
        return;
    }
  }

  /// The caller must first reload authoritative data and verify the outcome.
  /// This method acknowledges that external reconciliation; it does not prove it.
  /// A subsequent update must use the freshly loaded expected version.
  bool acknowledgeReconciled() {
    if (!canRead) {
      invalidate();
      return false;
    }
    if (isBusy || (!needsReconciliation &&
        _phase != CorrespondenceMutationPhase.conflict)) {
      return false;
    }
    clearState();
    notifyListeners();
    return true;
  }

  bool resetCompleted() {
    if (!canRead) {
      invalidate();
      return false;
    }
    if (isBusy || needsReconciliation ||
        _phase == CorrespondenceMutationPhase.conflict) {
      return false;
    }
    clearState();
    notifyListeners();
    return true;
  }

  @override
  void clearState() {
    _pending = null;
    _result = null;
    _error = null;
    _phase = CorrespondenceMutationPhase.idle;
  }
}
