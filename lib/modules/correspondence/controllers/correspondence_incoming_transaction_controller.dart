// UPP ONE — Module 3.5C-3B-1. Guarded incoming registration.
import '../../../core/config/correspondence_release_config.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_request_models.dart';
import '../repositories/correspondence_repository.dart';
import 'correspondence_live_mutation_controller.dart';
import 'correspondence_transaction_recovery.dart';

/// Client-side safety lock. Default closed until an approved release.
const bool correspondenceRegistrationWritesEnabled = correspondenceReleaseEnabled;

/// Immutable input for the incoming creation RPC; no browser persistence.
class IncomingRegistrationInput {
  const IncomingRegistrationInput({
    required this.registrationNumber,
    required this.receivedDate,
    required this.subject,
    required this.sender,
    required this.recipient,
    this.referenceNumber,
    this.fileReferenceId,
    this.letterDate,
    this.category,
    this.notes,
    this.priority = LetterPriority.normal,
    this.visibility = LetterVisibility.restricted,
  });

  final String registrationNumber;
  final String receivedDate;
  final String subject;
  final String sender;
  final String recipient;
  final String? referenceNumber;
  final String? fileReferenceId;
  final String? letterDate;
  final String? category;
  final String? notes;
  final LetterPriority priority;
  final LetterVisibility visibility;

  static String? _optional(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  static bool _validText(String? value, int max, {
    bool requiredField = false,
    bool multiline = false,
  }) {
    final text = value?.trim() ?? '';
    if ((requiredField && text.isEmpty) || text.runes.length > max) {
      return false;
    }
    if (multiline) {
      // Preserve ordinary line breaks in notes, never allow NUL.
      return !text.contains('\u0000');
    }
    return !(value ?? '').runes.any(
      (code) => code < 32 || (code >= 127 && code <= 159),
    );
  }

  static bool _validDate(String? value, {bool requiredField = false}) {
    final text = _optional(value);
    if (text == null) {
      return !requiredField;
    }
    try {
      RpcJson.date(text);
      return true;
    } catch (_) {
      return false;
    }
  }

  bool get _validFile {
    try {
      if (fileReferenceId != null) RpcJson.uuid(fileReferenceId!);
      return true;
    } catch (_) { return false; }
  }

  bool get isValid =>
      _validFile &&
      _validText(registrationNumber, 200, requiredField: true) &&
      _validDate(receivedDate, requiredField: true) &&
      _validText(subject, 500, requiredField: true) &&
      _validText(sender, 500, requiredField: true) &&
      _validText(recipient, 500, requiredField: true) &&
      _validText(referenceNumber, 200) &&
      _validDate(letterDate) &&
      _validText(category, 100) &&
      _validText(notes, 4000, multiline: true);

  CorrespondenceRequest _request(String requestId) =>
      CorrespondenceRequest.registerIncoming(
        requestId: requestId,
        registrationNumber: registrationNumber.trim(),
        receivedDate: receivedDate.trim(),
        subject: subject.trim(),
        sender: sender.trim(),
        recipient: recipient.trim(),
        referenceNumber: _optional(referenceNumber),
        fileReferenceId: fileReferenceId,
        letterDate: _optional(letterDate),
        category: _optional(category),
        notes: _optional(notes),
        priority: priority,
        visibility: visibility,
      );
}

/// Authoritative record obtained for one specific transaction generation.
class IncomingRegistrationVerification {
  const IncomingRegistrationVerification._(this.generation, this.record);

  final int generation;
  final CorrespondenceRecord record;
}

/// Owns only local verification state; the mutation slot belongs to the session.
/// The optional release dependency is for isolated offline tests.
class CorrespondenceIncomingTransactionController {
  CorrespondenceIncomingTransactionController({
    required this._mutation,
    required this._repository,
    required this._allowsAccess,
    required this._allowsRegistration,
    bool Function()? releaseAllowsWrite,
  }) : _releaseAllowsWrite = releaseAllowsWrite ?? _defaultReleaseGate;

  final CorrespondenceLiveMutationController _mutation;
  final CorrespondenceRepository _repository;
  final bool Function() _allowsAccess;
  final bool Function() _allowsRegistration;
  final bool Function() _releaseAllowsWrite;

  bool _disposed = false;
  int _verificationTicket = 0;
  IncomingRegistrationVerification? _proof;

  static bool _defaultReleaseGate() =>
      correspondenceRegistrationWritesEnabled;

  bool get _canRead {
    try {
      return !_disposed && _mutation.canRead && _allowsAccess();
    } catch (_) {
      return false;
    }
  }

  bool get _permitted {
    try {
      return _canRead && _allowsRegistration();
    } catch (_) {
      return false;
    }
  }

  bool get _canWrite {
    try {
      return _permitted && _releaseAllowsWrite();
    } catch (_) {
      return false;
    }
  }

  bool get canRegister => _canWrite &&
      _mutation.phase == CorrespondenceTransactionPhase.idle;

  bool get hasPendingTransaction => _canRead &&
      _mutation.phase != CorrespondenceTransactionPhase.idle;

  CorrespondenceTransactionSnapshot? get _snapshot =>
      _permitted ? _mutation.incomingTransaction : null;

  CorrespondenceTransactionPhase? get incomingPhase => _snapshot?.phase;

  bool get canRetryCreation => _canWrite &&
      incomingPhase == CorrespondenceTransactionPhase.outcomeUnknown;

  Future<bool> register(IncomingRegistrationInput input) async {
    if (!canRegister || !input.isValid) {
      return false;
    }
    _discardVerification();
    final request = input._request(
      CorrespondenceTransactionRecovery.newRequestId(),
    );
    return _mutation.submit(request);
  }

  /// The SQL creation contract deduplicates by actor + request ID + payload.
  /// Never invent a replacement UUID when the original outcome is unknown.
  Future<bool> retryCreation() async {
    if (!canRetryCreation) {
      return false;
    }
    _discardVerification();
    return _mutation.retryIncomingCreation(idempotencyVerified: true);
  }

  bool _stillCurrent(CorrespondenceTransactionSnapshot expected, int ticket) {
    final current = _snapshot;
    return ticket == _verificationTicket && current != null &&
        current.generation == expected.generation &&
        identical(current.request, expected.request) &&
        current.phase == expected.phase;
  }

  /// Unknown creation is resolved by explicit replay, not a search by number.
  /// Verify a confirmed creation using its returned record UUID and version.
  Future<IncomingRegistrationVerification?> verify() async {
    _discardVerification();
    final ticket = _verificationTicket;
    final snapshot = _snapshot;
    final result = snapshot?.result;
    if (snapshot == null || result == null ||
        snapshot.phase != CorrespondenceTransactionPhase.confirmed) {
      return null;
    }
    try {
      final data = RpcJson.object(snapshot.request.params['p_data']);
      final number = RpcJson.text(data, 'registration_number');
      final record = await _repository.get(
        CorrespondenceRequest.get(result.id),
        expectedIdentity: _mutation.scope.identity,
      );
      if (!_stillCurrent(snapshot, ticket) ||
          record.id.toLowerCase() != result.id.toLowerCase() ||
          record.direction != LetterDirection.incoming ||
          record.registrationNumber != number ||
          record.fileReferenceId != RpcJson.optionalUuid(data, 'file_reference_id') ||
          record.version < result.version) {
        return null;
      }
      final proof = IncomingRegistrationVerification._(
        snapshot.generation, record,
      );
      _proof = proof;
      return proof;
    } catch (_) {
      // Unavailable or malformed reads never clear a pending transaction.
      return null;
    }
  }

  /// Explicit acknowledgement after the UI presents the verified record.
  bool acknowledgeVerified(IncomingRegistrationVerification proof) {
    final snapshot = _snapshot;
    if (snapshot == null || !identical(_proof, proof) ||
        snapshot.phase != CorrespondenceTransactionPhase.confirmed ||
        snapshot.generation != proof.generation) {
      return false;
    }
    final acknowledged = _mutation.acknowledgeIncomingTransaction(
      proof.generation,
    );
    if (acknowledged) {
      _discardVerification();
    }
    return acknowledged;
  }

  /// The bridge only marks definitive first-attempt rejection, never an
  /// uncertain outcome or a failed replay. The operator must acknowledge it.
  bool acknowledgeRejected() {
    final snapshot = _snapshot;
    if (snapshot == null ||
        snapshot.phase != CorrespondenceTransactionPhase.rejected) {
      return false;
    }
    final acknowledged = _mutation.acknowledgeIncomingTransaction(
      snapshot.generation,
    );
    if (acknowledged) {
      _discardVerification();
    }
    return acknowledged;
  }

  void _discardVerification() {
    ++_verificationTicket;
    _proof = null;
  }

  void dispose() {
    _disposed = true;
    _discardVerification();
  }
}
