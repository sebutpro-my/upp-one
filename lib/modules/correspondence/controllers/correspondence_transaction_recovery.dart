// UPP ONE — 3.5C-1A. In-memory transaction context; no network or storage.
import 'dart:math';

import '../../../core/config/correspondence_release_config.dart';
import '../../../core/services/supabase_access_profile_service.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../models/correspondence_result_models.dart';

/// A single transaction slot owned above the protected feature widget.
/// The owner must clear it on logout, identity change or permission revocation.
/// A lost response is not proof that a server transaction failed.
enum CorrespondenceTransactionPhase {
  idle,
  dispatched,
  outcomeUnknown,
  conflict,
  confirmed,
  rejected,
}

/// An authorized, immutable view of a single transaction generation.
typedef CorrespondenceTransactionSnapshot = ({
  int generation,
  CorrespondenceRequest request,
  CorrespondenceTransactionPhase phase,
  CorrespondenceMutationResult? result,
});

/// Completion receipt identification; does not infer success from submission.
bool isPicCompletion(CorrespondenceTransactionSnapshot snapshot) =>
    snapshot.request.rpcName == 'update_correspondence_assignment' &&
    snapshot.request.params['p_status'] == 'completed';

/// UI-only draft; independent of the transaction slot and never serialized.
typedef LiveFileEditorDraft = ({
  FileReference? original,
  String number,
  String title,
  bool active,
});

/// Unsaved official incoming form; memory only, separate from RPC state.
typedef LiveIncomingEditorDraft = ({
  FileReference? selectedFile,
  String registrationNumber,
  String referenceNumber,
  String subject,
  String sender,
  String recipient,
  String receivedDate,
  String letterDate,
  String category,
  String notes,
  LetterPriority priority,
  LetterVisibility visibility,
});

typedef LiveOutgoingEditorDraft = ({
  FileReference? selectedFile,
  String fileQuery,
  String volume,
  String sequence,
  bool pickerOpen,
  String referenceNumber,
  String subject,
  String sender,
  String recipient,
  String letterDate,
  String category,
  String notes,
  LetterPriority priority,
  LetterVisibility visibility,
});

// Default-closed release gate for workflow UI and the session owner.
bool get correspondenceWorkflowWritesEnabled => correspondenceReleaseEnabled;
const correspondenceWorkflowRpcNames = <String>{
    'update_correspondence',
    'submit_correspondence', 'review_correspondence',
    'assign_correspondence', 'revoke_correspondence_assignment',
    'update_correspondence_assignment', 'complete_correspondence',
    'sign_correspondence', 'register_signed_correspondence',
    'dispatch_correspondence',
};

/// An unsent, session-owned editor draft. No confirmation or RPC is stored.
typedef LiveWorkflowEditorDraft = ({
  String recordId,
  int recordVersion,
  String action,
  Map<String, String> fields,
  Set<String> pics,
  String? assignmentId,
});

class CorrespondenceTransactionRecovery {
  CorrespondenceTransactionRecovery({
    required this._identity,
    required this._isSameSession,
    required this._allowsOperation,
  });

  final AccessSessionIdentity _identity;
  final bool Function() _isSameSession;
  final bool Function(String) _allowsOperation;
  CorrespondenceRequest? _request;
  CorrespondenceMutationResult? _result;
  CorrespondenceTransactionPhase _phase = CorrespondenceTransactionPhase.idle;
  int _generation = 0;
  bool _disposed = false;
  bool _filePageOpen = false;
  LiveFileEditorDraft? _fileDraft;
  bool _incomingPageOpen = false;
  LiveIncomingEditorDraft? _incomingDraft;
  LiveWorkflowEditorDraft? _workflowDraft;
  // Navigation descriptor only (IDs and destination); no document contents.
  String? _subpageNavigation;

  String? subpageNavigation(AccessSessionIdentity identity) =>
      _matches(identity) ? _subpageNavigation : null;

  void saveSubpageNavigation(AccessSessionIdentity identity, String value) {
    if (_matches(identity) && value.length <= 2048) {
      _subpageNavigation = value;
    }
  }

  void clearSubpageNavigation() {
    _subpageNavigation = null;
  }

  static const _editorRpc = <String, String>{
    'updateIncoming': 'update_correspondence',
    'updateOutgoing': 'update_correspondence',
    'submitIncoming': 'submit_correspondence',
    'submitOutgoing': 'submit_correspondence',
    'assign': 'assign_correspondence',
    'revoke': 'revoke_correspondence_assignment',
    'start': 'update_correspondence_assignment',
    'finish': 'update_correspondence_assignment',
    'close': 'complete_correspondence',
    'return': 'review_correspondence',
    'approve': 'review_correspondence',
    'sign': 'sign_correspondence',
    'registerSigned': 'register_signed_correspondence',
    'dispatch': 'dispatch_correspondence',
  };

  static const _editorFields = <String>{
    'subject', 'sender', 'recipient', 'reference_number', 'letter_date',
    'category', 'priority', 'notes', 'file_query', 'file_reference_id',
    'file_display', 'registration_number', 'method', 'destination',
    'tracking_reference', 'dispatched_at', 'due_date', 'instruction',
  };

  bool _allowsWorkflowDraft(AccessSessionIdentity identity, String action) {
    final rpc = _editorRpc[action];
    return _matches(identity) && correspondenceWorkflowWritesEnabled &&
        _phase == CorrespondenceTransactionPhase.idle &&
        rpc != null && _allowed(rpc);
  }

  LiveWorkflowEditorDraft? workflowDraft(
    AccessSessionIdentity identity, String recordId, int recordVersion,
  ) {
    final draft = _workflowDraft;
    if (draft == null || !_matches(identity) ||
        draft.recordId != recordId) {
      return null;
    }
    if (draft.recordVersion != recordVersion) {
      clearWorkflowDraft();
      return null;
    }
    return _allowsWorkflowDraft(identity, draft.action) ? draft : null;
  }

  void saveWorkflowDraft(
    AccessSessionIdentity identity, LiveWorkflowEditorDraft draft,
  ) {
    if (!_allowsWorkflowDraft(identity, draft.action) ||
        draft.recordId.length != 36 || draft.recordVersion < 1 ||
        draft.fields.length > _editorFields.length ||
        draft.fields.entries.any((entry) =>
            !_editorFields.contains(entry.key) ||
            entry.value.length > 40000) ||
        draft.fields.values.fold<int>(0, (sum, v) => sum + v.length) > 100000 ||
        draft.pics.length > 16 ||
        draft.pics.any((id) => id.length != 36) ||
        (draft.assignmentId != null && draft.assignmentId!.length != 36)) {
      return;
    }
    _workflowDraft = (
      recordId: draft.recordId,
      recordVersion: draft.recordVersion,
      action: draft.action,
      fields: Map<String, String>.unmodifiable(draft.fields),
      pics: Set<String>.unmodifiable(draft.pics),
      assignmentId: draft.assignmentId,
    );
  }

  void clearWorkflowDraft() {
    _workflowDraft = null;
  }

  bool _allowsIncomingPage(AccessSessionIdentity identity) =>
      _matches(identity) && _allowed('register_incoming_correspondence');

  bool incomingPageOpen(AccessSessionIdentity identity) =>
      _allowsIncomingPage(identity) && _incomingPageOpen;

  void openIncomingPage(AccessSessionIdentity identity) {
    if (_allowsIncomingPage(identity)) {
      clearFilePage();
      clearOutgoingPage();
      _incomingPageOpen = true;
    }
  }

  bool _allowsIncomingDraft(AccessSessionIdentity identity) =>
      incomingPageOpen(identity) && _phase == CorrespondenceTransactionPhase.idle;

  LiveIncomingEditorDraft? incomingDraft(AccessSessionIdentity identity) =>
      _allowsIncomingDraft(identity) ? _incomingDraft : null;

  void saveIncomingDraft(
    AccessSessionIdentity identity,
    LiveIncomingEditorDraft draft,
  ) {
    // UTF-16 bounds accommodate Unicode graphemes in editable fields.
    if (!_allowsIncomingDraft(identity) ||
        draft.registrationNumber.length > 2000 ||
        draft.referenceNumber.length > 2000 ||
        draft.subject.length > 5000 ||
        draft.sender.length > 5000 ||
        draft.recipient.length > 5000 ||
        draft.receivedDate.length > 100 ||
        draft.letterDate.length > 100 ||
        draft.category.length > 1000 ||
        draft.notes.length > 40000) {
      return;
    }
    _incomingDraft = draft;
  }

  void clearIncomingDraft() {
    _incomingDraft = null;
  }

  void clearIncomingPage() {
    _incomingPageOpen = false;
    clearIncomingDraft();
  }

  bool _outgoingPageOpen = false;
  LiveOutgoingEditorDraft? _outgoingDraft;

  bool _allowsOutgoingPage(AccessSessionIdentity identity) =>
      _matches(identity) && _allowed('create_outgoing_correspondence');

  bool outgoingPageOpen(AccessSessionIdentity identity) =>
      _allowsOutgoingPage(identity) && _outgoingPageOpen;

  void openOutgoingPage(AccessSessionIdentity identity) {
    if (_allowsOutgoingPage(identity)) {
      clearFilePage();
      clearIncomingPage();
      _outgoingPageOpen = true;
    }
  }

  bool _allowsOutgoingDraft(AccessSessionIdentity identity) =>
      outgoingPageOpen(identity) && _phase == CorrespondenceTransactionPhase.idle;

  LiveOutgoingEditorDraft? outgoingDraft(AccessSessionIdentity identity) =>
      _allowsOutgoingDraft(identity) ? _outgoingDraft : null;

  void saveOutgoingDraft(
    AccessSessionIdentity identity,
    LiveOutgoingEditorDraft draft,
  ) {
    // UTF-16 bounds accommodate Unicode graphemes in editable fields.
    if (!_allowsOutgoingDraft(identity) ||
        draft.fileQuery.length > 2000 ||
        draft.volume.length > 100 ||
        draft.sequence.length > 100 ||
        draft.referenceNumber.length > 2000 ||
        draft.subject.length > 5000 ||
        draft.sender.length > 5000 ||
        draft.recipient.length > 5000 ||
        draft.letterDate.length > 100 ||
        draft.category.length > 1000 ||
        draft.notes.length > 40000) {
      return;
    }
    _outgoingDraft = draft;
  }

  void clearOutgoingDraft() {
    _outgoingDraft = null;
  }

  void clearOutgoingPage() {
    _outgoingPageOpen = false;
    clearOutgoingDraft();
  }

  bool _allowsFilePage(AccessSessionIdentity identity) =>
      _matches(identity) && (_allowed('create_file_reference') ||
          _allowed('update_file_reference'));

  bool filePageOpen(AccessSessionIdentity identity) =>
      _allowsFilePage(identity) && _filePageOpen;

  void openFilePage(AccessSessionIdentity identity) {
    if (_allowsFilePage(identity)) {
      clearIncomingPage();
      clearOutgoingPage();
      _filePageOpen = true;
    }
  }

  bool _allowsDraft(AccessSessionIdentity identity, FileReference? original) =>
      filePageOpen(identity) && _phase == CorrespondenceTransactionPhase.idle &&
      _allowed(original == null ? 'create_file_reference' : 'update_file_reference');

  LiveFileEditorDraft? fileDraft(AccessSessionIdentity identity) {
    final draft = _fileDraft;
    return draft != null && _allowsDraft(identity, draft.original) ? draft : null;
  }

  void saveFileDraft(AccessSessionIdentity identity, LiveFileEditorDraft draft) {
    if (!_allowsDraft(identity, draft.original) ||
        draft.number.length > 2000 || draft.title.length > 4000) {
      return;
    }
    if (draft.original != null && draft.original!.fileNumber != draft.number) {
      return;
    }
    _fileDraft = draft;
  }

  void clearFileDraft() {
    _fileDraft = null;
  }

  void clearFilePage() {
    _filePageOpen = false;
    clearFileDraft();
  }

  static const _creationNames = {
    'create_file_reference',
    'register_incoming_correspondence',
    'create_outgoing_correspondence',
  };
  static const _supportedNames = {
    ..._creationNames,
    'update_file_reference',
    ...correspondenceWorkflowRpcNames,
  };

  static String newRequestId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  bool _matches(AccessSessionIdentity identity) {
    try {
      return !_disposed && _identity.isValid && identity.isValid &&
          _identity.matches(identity) && _isSameSession();
    } catch (_) {
      return false;
    }
  }

  bool _allowed(String name) {
    try {
      return _supportedNames.contains(name) &&
          (!correspondenceWorkflowRpcNames.contains(name) ||
           name == 'update_correspondence' || correspondenceWorkflowWritesEnabled) &&
          _allowsOperation(name);
    } catch (_) {
      return false;
    }
  }

  /// Do not call clear merely because the protected widget is temporarily
  /// removed for session revalidation. No request is exposed while unauthorized.
  CorrespondenceTransactionPhase phase(AccessSessionIdentity identity) {
    if (!_matches(identity)) {
      return CorrespondenceTransactionPhase.idle;
    }
    return _phase;
  }

  /// Claim a new transaction before invoking the mutation controller.
  /// A non-null ticket does not mean that a request reached the server.
  int? begin(AccessSessionIdentity identity, CorrespondenceRequest request) {
    if (!_matches(identity) || !_allowed(request.rpcName) ||
        _phase != CorrespondenceTransactionPhase.idle) {
      return null;
    }
    if (request.rpcName == 'create_file_reference' ||
        request.rpcName == 'update_file_reference') {
      clearFileDraft();
    } else if (request.rpcName == 'register_incoming_correspondence') {
      clearIncomingDraft();
    } else if (request.rpcName == 'create_outgoing_correspondence') {
      clearOutgoingDraft();
    }
    // Once a transaction is claimed, never restore its editor as an
    // unsent operation. Reconciliation uses the existing transaction slot.
    clearWorkflowDraft();
    _request = request;
    _result = null;
    _phase = CorrespondenceTransactionPhase.dispatched;
    return ++_generation;
  }

  bool _accepts(AccessSessionIdentity identity, int ticket) =>
      _matches(identity) && ticket == _generation &&
      _phase == CorrespondenceTransactionPhase.dispatched;

  /// Only use if the caller can prove that no RPC was invoked.
  bool markNotDispatched(AccessSessionIdentity identity, int ticket) {
    if (!_accepts(identity, ticket)) {
      return false;
    }
    clear();
    return true;
  }

  /// Called when the outcome cannot be established, including disposal of
  /// the feature widget while a request is in flight.
  bool markUnknown(AccessSessionIdentity identity, int ticket) {
    if (!_accepts(identity, ticket)) {
      return false;
    }
    _phase = CorrespondenceTransactionPhase.outcomeUnknown;
    ++_generation;
    return true;
  }

  bool recordResult(AccessSessionIdentity identity, int ticket,
      CorrespondenceMutationResult result) {
    final request = _request;
    if (!_accepts(identity, ticket) || request == null ||
        !_allowed(request.rpcName)) {
      return false;
    }
    _result = result;
    _phase = result.isConflict
        ? CorrespondenceTransactionPhase.conflict
        : CorrespondenceTransactionPhase.confirmed;
    ++_generation;
    return true;
  }

  /// Only definitive failures from the existing mutation contract are accepted.
  bool recordRejection(AccessSessionIdentity identity, int ticket,
      CorrespondenceError error) {
    final request = _request;
    if (!_accepts(identity, ticket) || request == null ||
        !_allowed(request.rpcName)) {
      return false;
    }
    if (error != CorrespondenceError.invalidInput &&
        error != CorrespondenceError.duplicate &&
        error != CorrespondenceError.notFound) {
      return markUnknown(identity, ticket);
    }
    _phase = CorrespondenceTransactionPhase.rejected;
    ++_generation;
    return true;
  }

  CorrespondenceMutationResult? result(AccessSessionIdentity identity) {
    final request = _request;
    if (!_matches(identity) || request == null || !_allowed(request.rpcName)) {
      return null;
    }
    return _result;
  }

  /// Only expose a transaction to an authorized caller in its own feature.
  CorrespondenceTransactionSnapshot? snapshot(
    AccessSessionIdentity identity,
    Set<String> allowedNames,
  ) {
    final request = _request;
    if (!_matches(identity) || request == null ||
        !allowedNames.contains(request.rpcName) || !_allowed(request.rpcName)) {
      return null;
    }
    return (
      generation: _generation,
      request: request,
      phase: _phase,
      result: _result,
    );
  }

  /// Reject stale reconciliation evidence from an earlier transaction attempt.
  bool acknowledgeSnapshot(AccessSessionIdentity identity, int generation) {
    if (generation != _generation) return false;
    return acknowledgeReconciled(identity);
  }

  /// Explicit same-payload creation replay only. Never generates a new UUID.
  /// The caller must check the live backend idempotency contract before use.
  ({int ticket, CorrespondenceRequest request})? retryCreation(
      AccessSessionIdentity identity) {
    final request = _request;
    if (!_matches(identity) || request == null ||
        _phase != CorrespondenceTransactionPhase.outcomeUnknown ||
        !_creationNames.contains(request.rpcName) ||
        !_allowed(request.rpcName)) {
      return null;
    }
    _phase = CorrespondenceTransactionPhase.dispatched;
    return (ticket: ++_generation, request: request);
  }

  /// Acknowledge only AFTER authoritative reconciliation by the caller.
  /// This class cannot prove that reconciliation has taken place.
  bool acknowledgeReconciled(AccessSessionIdentity identity) {
    final request = _request;
    if (!_matches(identity) || request == null || !_allowed(request.rpcName) ||
        _phase == CorrespondenceTransactionPhase.dispatched ||
        _phase == CorrespondenceTransactionPhase.idle) {
      return false;
    }
    clear();
    return true;
  }

  /// Security cleanup, not an acknowledgement of a server-side outcome.
  void clear() {
    clearWorkflowDraft();
    ++_generation;
    _request = null;
    _result = null;
    _phase = CorrespondenceTransactionPhase.idle;
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    clearFilePage();
    clearIncomingPage();
    clearOutgoingPage();
    clearSubpageNavigation();
    clear();
    _disposed = true;
  }
}
