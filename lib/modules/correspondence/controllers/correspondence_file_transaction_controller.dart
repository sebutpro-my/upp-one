// UPP ONE — Module 3.5C-2C-1. Guarded file transaction and reconciliation.
import '../../../core/config/correspondence_release_config.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../repositories/correspondence_repository.dart';
import 'correspondence_live_mutation_controller.dart';
import 'correspondence_transaction_recovery.dart';

/// Default closed; enabled only by an explicitly released build.
/// This is a client-side safety lock, not a substitute for backend authorization.
const bool correspondenceFileWritesEnabled = correspondenceReleaseEnabled;

/// A verified read for one particular transaction generation.
/// This is not necessarily evidence that the original write committed.
class FileReferenceVerification {
  const FileReferenceVerification._({
    required this.generation,
    required this.phase,
    required this.record,
  });

  final int generation;
  final CorrespondenceTransactionPhase phase;
  final FileReference? record;
}

/// Uses the existing session-owned mutation bridge. Owns no shared recovery.
/// Only the two file reference RPCs may be dispatched from this feature.
/// The optional gate dependency is for isolated tests; production uses the lock.
class CorrespondenceFileTransactionController {
  CorrespondenceFileTransactionController({
    required this._mutation,
    required this._repository,
    required this._allowsAccess,
    required this._allowsCreate,
    required this._allowsUpdate,
    bool Function()? releaseAllowsWrite,
  }) : _releaseAllowsWrite = releaseAllowsWrite ?? _defaultReleaseGate;

  final CorrespondenceLiveMutationController _mutation;
  final CorrespondenceRepository _repository;
  final bool Function() _allowsAccess;
  final bool Function() _allowsCreate;
  final bool Function() _allowsUpdate;
  final bool Function() _releaseAllowsWrite;

  bool _disposed = false;
  int _verificationTicket = 0;
  FileReferenceVerification? _lastVerification;

  static bool _defaultReleaseGate() => correspondenceFileWritesEnabled;

  bool get _canRead {
    try {
      return !_disposed && _mutation.canRead && _allowsAccess();
    } catch (_) {
      return false;
    }
  }

  bool _permits(String operation) {
    try {
      if (!_canRead) return false;
      return switch (operation) {
        'create_file_reference' => _allowsCreate(),
        'update_file_reference' => _allowsUpdate(),
        _ => false,
      };
    } catch (_) {
      return false;
    }
  }

  bool _canWrite(String operation) {
    try {
      return _permits(operation) && _releaseAllowsWrite();
    } catch (_) {
      return false;
    }
  }

  bool get canCreate => _canWrite('create_file_reference') &&
      _mutation.phase == CorrespondenceTransactionPhase.idle;

  bool get canUpdate => _canWrite('update_file_reference') &&
      _mutation.phase == CorrespondenceTransactionPhase.idle;

  CorrespondenceTransactionSnapshot? get _snapshot {
    if (!_canRead) return null;
    final value = _mutation.fileTransaction;
    return value != null && _permits(value.request.rpcName) ? value : null;
  }

  CorrespondenceTransactionPhase? get filePhase => _snapshot?.phase;

  /// A transaction belonging to another feature must not be cleared here.
  bool get hasPendingTransaction => _canRead &&
      _mutation.phase != CorrespondenceTransactionPhase.idle;

  bool get canRetryCreation {
    final snapshot = _snapshot;
    return snapshot != null &&
        snapshot.request.rpcName == 'create_file_reference' &&
        snapshot.phase == CorrespondenceTransactionPhase.outcomeUnknown &&
        _canWrite(snapshot.request.rpcName);
  }

  static bool validText(String value, int max) =>
      value.trim().isNotEmpty && value.trim().runes.length <= max &&
      !value.runes.any((code) => code < 32 || (code >= 127 && code <= 159));

  Future<bool> create({required String fileNumber, required String title}) async {
    if (!canCreate || !validText(fileNumber, 200) || !validText(title, 500)) {
      return false;
    }
    final request = CorrespondenceRequest.createFile(
      requestId: CorrespondenceTransactionRecovery.newRequestId(),
      fileNumber: fileNumber.trim(),
      title: title.trim(),
    );
    _discardVerification();
    return _mutation.submit(request);
  }

  Future<bool> update({
    required FileReference original,
    required String title,
    required bool isActive,
  }) async {
    if (!canUpdate || !validText(title, 500)) return false;
    final request = CorrespondenceRequest.updateFile(
      id: original.id,
      expectedVersion: original.version,
      title: title.trim(),
      isActive: isActive,
    );
    _discardVerification();
    return _mutation.submit(request);
  }

  /// Explicit retry only; the SQL contract was inspected in 3.5C-2A.
  /// The bridge reuses the original UUID and payload.
  Future<bool> retryCreation() async {
    if (!canRetryCreation) return false;
    _discardVerification();
    return _mutation.retryCreation(idempotencyVerified: true);
  }

  bool _stillCurrent(CorrespondenceTransactionSnapshot expected, int ticket) {
    final current = _snapshot;
    return ticket == _verificationTicket && current != null &&
        current.generation == expected.generation &&
        identical(current.request, expected.request) &&
        current.phase == expected.phase;
  }

  /// Read the relevant record through the authorized listing RPC.
  /// Scan a limited number of pages and fail closed if evidence is incomplete.
  /// Unknown creation is never reconciled by file number alone.
  Future<FileReferenceVerification?> verify() async {
    _discardVerification();
    final ticket = _verificationTicket;
    final snapshot = _snapshot;
    if (snapshot == null ||
        snapshot.phase == CorrespondenceTransactionPhase.dispatched ||
        snapshot.phase == CorrespondenceTransactionPhase.idle) {
      return null;
    }
    final request = snapshot.request;
    final creating = request.rpcName == 'create_file_reference';
    if (creating && snapshot.phase == CorrespondenceTransactionPhase.outcomeUnknown) {
      return null; // Resolve only by explicit, idempotent creation replay.
    }

    try {
      final data = RpcJson.object(request.params['p_data']);
      final search = creating ? RpcJson.text(data, 'file_number') : null;
      final targetId = snapshot.result?.id ??
          (creating ? null : request.params['p_id'] as String?);
      if (targetId == null &&
          snapshot.phase != CorrespondenceTransactionPhase.rejected) {
        return null;
      }

      CorrespondenceCursor? cursor;
      final seen = <String>{};
      for (var pageIndex = 0; pageIndex < 20; pageIndex++) {
        if (!_stillCurrent(snapshot, ticket)) return null;
        final page = await _repository.listFiles(
          CorrespondenceRequest.listFiles(
            search: search, activeOnly: false, limit: 100, cursor: cursor,
          ),
          expectedIdentity: _mutation.scope.identity,
        );
        if (!_stillCurrent(snapshot, ticket)) return null;

        for (final record in page.items) {
          final matches = targetId == null
              ? record.fileNumber.trim().toLowerCase() == search?.toLowerCase()
              : record.id.toLowerCase() == targetId.toLowerCase();
          if (!matches) continue;
          if (creating && record.fileNumber.trim() != search &&
              snapshot.phase != CorrespondenceTransactionPhase.rejected) {
            return null;
          }
          final version = snapshot.result?.version;
          if (version != null && record.version < version) return null;
          final expectedVersion = request.params['p_expected_version'];
          if (expectedVersion is int && record.version < expectedVersion) {
            return null;
          }
          return _recordVerification(snapshot, ticket, record);
        }

        final next = page.nextCursor;
        if (next == null) {
          // A definite rejection may have no corresponding record.
          // Do not clear confirmed/conflict/unknown update based on absence.
          return snapshot.phase == CorrespondenceTransactionPhase.rejected
              ? _recordVerification(snapshot, ticket, null)
              : null;
        }
        final cursorKey = '${next.createdAt}|${next.id}';
        if (!seen.add(cursorKey)) return null;
        cursor = next;
      }
    } catch (_) {
      // Network errors, permission denial and malformed data leave the slot.
      return null;
    }
    return null;
  }

  FileReferenceVerification? _recordVerification(
    CorrespondenceTransactionSnapshot snapshot,
    int ticket,
    FileReference? record,
  ) {
    if (!_stillCurrent(snapshot, ticket)) return null;
    final proof = FileReferenceVerification._(
      generation: snapshot.generation,
      phase: snapshot.phase,
      record: record,
    );
    _lastVerification = proof;
    return proof;
  }

  /// Invoke only after showing the authoritative read to the operator.
  /// Unknown update acknowledges the current record, not a successful write.
  /// Stale proofs or proofs from another controller cannot clear the slot.
  bool acknowledgeVerified(FileReferenceVerification proof) {
    final snapshot = _snapshot;
    if (snapshot == null || !identical(_lastVerification, proof) ||
        snapshot.generation != proof.generation || snapshot.phase != proof.phase) {
      return false;
    }
    _discardVerification();
    return _mutation.acknowledgeFileTransaction(proof.generation);
  }

  void _discardVerification() {
    ++_verificationTicket;
    _lastVerification = null;
  }

  void dispose() {
    _disposed = true;
    _discardVerification();
    // Session owner retains recovery; this controller cannot dispose it.
  }
}
