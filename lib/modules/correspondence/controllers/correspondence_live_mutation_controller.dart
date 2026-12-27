// UPP ONE — Module 3.5C-1C. Session-owned recovery bridge.
import '../models/correspondence_request_models.dart';
import '../models/correspondence_result_models.dart';
import '../repositories/correspondence_repository.dart';
import 'correspondence_mutation_controller.dart';
import 'correspondence_read_controllers.dart';
import 'correspondence_transaction_recovery.dart';

/// The recovery slot outlives this feature controller, but not its session.
/// Only the five operations allowed by the slot can be submitted here.
/// No widget automatically dispatches or retries a transaction.
class CorrespondenceLiveMutationController
    extends ScopedCorrespondenceController {
  CorrespondenceLiveMutationController(
    super.scope,
    this._repository,
    this._recovery,
  );

  final CorrespondenceRepository _repository;
  final CorrespondenceTransactionRecovery _recovery;

  int? _activeTicket;
  CorrespondenceMutationController? _activeController;

  CorrespondenceTransactionPhase get phase => canRead
      ? _recovery.phase(scope.identity)
      : CorrespondenceTransactionPhase.idle;

  CorrespondenceMutationResult? get result =>
      canRead ? _recovery.result(scope.identity) : null;

  bool get isBusy =>
      canRead && phase == CorrespondenceTransactionPhase.dispatched;

  /// True means accepted by the mutation controller, not committed.
  /// A false return is not proof of rollback. Always inspect the recovered
  /// phase and reconcile authoritative data before submitting another write.
  Future<bool> submit(CorrespondenceRequest request) async {
    if (!canRead || _activeTicket != null ||
        (correspondenceWorkflowRpcNames.contains(request.rpcName) &&
         request.rpcName != 'update_correspondence' &&
         !correspondenceWorkflowWritesEnabled)) {
      return false;
    }
    final ticket = _recovery.begin(scope.identity, request);
    if (ticket == null) {
      return false;
    }
    return _execute(ticket, request, replay: false);
  }

  /// An explicit replay must reuse the original UUID and exact payload.
  /// Only a caller that has verified server idempotency may request it.
  Future<bool> retryCreation({required bool idempotencyVerified}) async {
    if (!idempotencyVerified || !canRead || _activeTicket != null) {
      return false;
    }
    final retry = _recovery.retryCreation(scope.identity);
    if (retry == null) {
      return false;
    }
    return _execute(retry.ticket, retry.request, replay: true);
  }

  Future<bool> _execute(
    int ticket,
    CorrespondenceRequest request, {
    required bool replay,
  }) async {
    final identity = scope.identity;
    _activeTicket = ticket;
    // A fresh transport controller avoids carrying local conflict/error state
    // into a later, explicitly reconciled transaction or creation replay.
    final controller = CorrespondenceMutationController(scope, _repository);
    _activeController = controller;

    try {
      if (!canRead) {
        _notDispatched(ticket, replay: replay);
        return false;
      }

      // No external listener runs between claiming the authorized slot and
      // starting the existing mutation controller.
      final pending = controller.submit(request);
      notifyListeners();
      final accepted = await pending;
      // The owner may already have invalidated or disposed this bridge.
      if (_activeTicket != ticket) {
        return accepted;
      }
      if (!accepted) {
        _notDispatched(ticket, replay: replay);
        return false;
      }
      if (!canRead) {
        _recovery.markUnknown(identity, ticket);
        return true;
      }

      final response = controller.result;
      if (response != null &&
          (controller.phase == CorrespondenceMutationPhase.succeeded ||
              controller.phase == CorrespondenceMutationPhase.conflict)) {
        if (!_recovery.recordResult(identity, ticket, response)) {
          _recovery.markUnknown(identity, ticket);
        }
        return true;
      }

      final error = controller.error;
      // A refusal of a replay does not prove the original write failed.
      if (!replay && controller.phase == CorrespondenceMutationPhase.failed &&
          error != null) {
        if (!_recovery.recordRejection(identity, ticket, error)) {
          _recovery.markUnknown(identity, ticket);
        }
      } else {
        // Timeout, lost authorization, malformed response, or unknown outcome.
        _recovery.markUnknown(identity, ticket);
      }
      return true;
    } catch (_) {
      if (_activeTicket == ticket) {
        _recovery.markUnknown(identity, ticket);
      }
      return false;
    } finally {
      if (_activeTicket == ticket) {
        _activeTicket = null;
        _activeController = null;
        controller.dispose();
        if (canRead) {
          notifyListeners();
        } else {
          invalidate();
        }
      }
    }
  }

  void _notDispatched(int ticket, {required bool replay}) {
    if (replay) {
      // Even if this attempt never ran, the original outcome is still unknown.
      _recovery.markUnknown(scope.identity, ticket);
    } else {
      _recovery.markNotDispatched(scope.identity, ticket);
    }
  }

  /// Feature-specific recovery view. No letter payload is exposed here.
  CorrespondenceTransactionSnapshot? get fileTransaction => canRead
      ? _recovery.snapshot(scope.identity, const {
          'create_file_reference', 'update_file_reference',
        })
      : null;

  /// Use only with authoritative evidence for this exact generation.
  bool acknowledgeFileTransaction(int generation) {
    final snapshot = fileTransaction;
    if (!canRead || _activeTicket != null || snapshot == null ||
        snapshot.generation != generation) {
      return false;
    }
    final acknowledged = _recovery.acknowledgeSnapshot(
      scope.identity, generation,
    );
    if (acknowledged) notifyListeners();
    return acknowledged;
  }

  /// Incoming creation only; never expose another feature's payload.
  CorrespondenceTransactionSnapshot? get incomingTransaction => canRead
      ? _recovery.snapshot(scope.identity, const {
          'register_incoming_correspondence',
        })
      : null;

  /// The feature controller enforces its release gate and verified replay
  /// contract before calling this method.
  Future<bool> retryIncomingCreation({required bool idempotencyVerified}) async {
    final snapshot = incomingTransaction;
    if (snapshot == null ||
        snapshot.phase != CorrespondenceTransactionPhase.outcomeUnknown) {
      return false;
    }
    return retryCreation(idempotencyVerified: idempotencyVerified);
  }

  /// Accept only the exact authorized incoming generation after verification
  /// or a definitive initial rejection. Never clear another feature's slot.
  bool acknowledgeIncomingTransaction(int generation) {
    final snapshot = incomingTransaction;
    if (!canRead || _activeTicket != null || snapshot == null ||
        snapshot.generation != generation ||
        (snapshot.phase != CorrespondenceTransactionPhase.confirmed &&
            snapshot.phase != CorrespondenceTransactionPhase.rejected)) {
      return false;
    }
    final acknowledged = _recovery.acknowledgeSnapshot(
      scope.identity, generation,
    );
    if (acknowledged) {
      notifyListeners();
    }
    return acknowledged;
  }

  /// Outgoing creation only; never expose another feature's payload.
  CorrespondenceTransactionSnapshot? get outgoingTransaction => canRead
      ? _recovery.snapshot(scope.identity, const {
          'create_outgoing_correspondence',
        })
      : null;

  /// The feature controller enforces its release gate and verified replay
  /// contract before calling this method.
  Future<bool> retryOutgoingCreation({required bool idempotencyVerified}) async {
    final snapshot = outgoingTransaction;
    if (snapshot == null ||
        snapshot.phase != CorrespondenceTransactionPhase.outcomeUnknown) {
      return false;
    }
    return retryCreation(idempotencyVerified: idempotencyVerified);
  }

  /// Accept only the exact authorized outgoing generation after verification
  /// or a definitive initial rejection. Never clear another feature's slot.
  bool acknowledgeOutgoingTransaction(int generation) {
    final snapshot = outgoingTransaction;
    if (!canRead || _activeTicket != null || snapshot == null ||
        snapshot.generation != generation ||
        (snapshot.phase != CorrespondenceTransactionPhase.confirmed &&
            snapshot.phase != CorrespondenceTransactionPhase.rejected)) {
      return false;
    }
    final acknowledged = _recovery.acknowledgeSnapshot(
      scope.identity, generation,
    );
    if (acknowledged) {
      notifyListeners();
    }
    return acknowledged;
  }

  /// UI draft recovery is separate from transaction dispatch.
  LiveWorkflowEditorDraft? readWorkflowDraft(String recordId, int version) =>
      canRead ? _recovery.workflowDraft(scope.identity, recordId, version) : null;

  void saveWorkflowDraft(LiveWorkflowEditorDraft draft) {
    if (canRead) {
      _recovery.saveWorkflowDraft(scope.identity, draft);
    }
  }

  void clearWorkflowDraft() {
    if (canRead) {
      _recovery.clearWorkflowDraft();
    }
  }

  /// Workflow writes have a separate release gate, independent of creation.
  Future<bool> submitWorkflow(CorrespondenceRequest request) async {
    if (!correspondenceWorkflowWritesEnabled ||
        !correspondenceWorkflowRpcNames.contains(request.rpcName)) {
      return false;
    }
    return submit(request);
  }

  CorrespondenceTransactionSnapshot? workflowTransaction([String? id]) {
    if (!canRead) return null;
    final snapshot = _recovery.snapshot(scope.identity, correspondenceWorkflowRpcNames);
    return id == null || snapshot?.request.params['p_id'] == id ? snapshot : null;
  }

  /// Only definitive server outcomes. Unknown writes must never be retried or
  /// cleared by this feature. A conflict requires a fresh authorized read.
  bool acknowledgeWorkflow(String id, int generation, {required bool conflictRead}) {
    final snapshot = workflowTransaction(id);
    if (snapshot == null || _activeTicket != null ||
        snapshot.generation != generation ||
        !(snapshot.phase == CorrespondenceTransactionPhase.confirmed ||
          snapshot.phase == CorrespondenceTransactionPhase.rejected ||
          (snapshot.phase == CorrespondenceTransactionPhase.conflict && conflictRead))) {
      return false;
    }
    final accepted = _recovery.acknowledgeSnapshot(scope.identity, generation);
    if (accepted) notifyListeners();
    return accepted;
  }

  /// Call only after an authorized authoritative read has reconciled the
  /// actual server outcome. This does not perform reconciliation itself.
  bool acknowledgeReconciled() {
    if (!canRead || _activeTicket != null) {
      return false;
    }
    final acknowledged = _recovery.acknowledgeReconciled(scope.identity);
    if (acknowledged) {
      notifyListeners();
    }
    return acknowledged;
  }

  @override
  void clearState() {
    final ticket = _activeTicket;
    final controller = _activeController;
    _activeTicket = null;
    _activeController = null;
    if (ticket != null) {
      // Disposal cannot prove that an already dispatched write was rolled back.
      _recovery.markUnknown(scope.identity, ticket);
    }
    controller?.dispose();
    // The session owner alone clears or disposes the shared recovery slot.
  }
}
