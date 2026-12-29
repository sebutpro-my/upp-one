// UPP ONE — Module 2.3B-1. Immutable RPC requests.
import 'correspondence_models.dart';

class CorrespondenceRequest {
  final String rpcName;
  final JsonMap params;
  CorrespondenceRequest._(this.rpcName, JsonMap params)
      : params = Map<String, Object?>.unmodifiable(params);

  static JsonMap _page(int limit, CorrespondenceCursor? cursor) {
    if (limit < 1 || limit > 100) throw ArgumentError('Invalid page limit');
    return {'p_limit': limit, 'p_before_created_at': cursor?.createdAt,
      'p_before_id': cursor?.id};
  }
  static String? _date(String? value) => value == null ? null : RpcJson.date(value);
  static String? _id(String? value) => value == null ? null : RpcJson.uuid(value);
  static JsonMap _version(String id, int version) => {
    'p_id': RpcJson.uuid(id), 'p_expected_version': RpcJson.version(version),
  };
  static String _required(String value, int max) {
    if (value.trim().isEmpty || value.runes.length > max) {
      throw ArgumentError('Invalid required text');
    }
    return value;
  }
  static JsonMap _payload(JsonMap value) => Map<String, Object?>.unmodifiable(value);

  factory CorrespondenceRequest.list({String? search, LetterDirection? direction,
    LetterStatus? status, LetterPriority? priority, String? fileReferenceId,
    String? dateFrom, String? dateTo, bool assignedToMe = false,
    ArchiveFilter archiveFilter = ArchiveFilter.active, int limit = 20,
    CorrespondenceCursor? cursor}) {
    if (dateFrom != null && dateTo != null && dateFrom.compareTo(dateTo) > 0) {
      throw ArgumentError('Invalid date range');
    }
    return CorrespondenceRequest._('list_correspondence', {
      'p_search': search, 'p_direction': direction?.name, 'p_status': status == null ? null : rpcEnumValue(status),
      'p_priority': priority?.name, 'p_file_reference_id': _id(fileReferenceId),
      'p_date_from': _date(dateFrom), 'p_date_to': _date(dateTo),
      'p_assigned_to_me': assignedToMe, 'p_archive_filter': archiveFilter.name,
      ..._page(limit, cursor),
    });
  }
  factory CorrespondenceRequest.listOwnCompletedAssignments({
    int limit = 20, CorrespondenceCursor? cursor,
  }) => CorrespondenceRequest._('list_my_completed_correspondence_assignments',
      _page(limit, cursor));
  factory CorrespondenceRequest.get(String id) =>
      CorrespondenceRequest._('get_correspondence', {'p_id': RpcJson.uuid(id)});
  factory CorrespondenceRequest.workflow(String id) =>
      CorrespondenceRequest._('get_correspondence_workflow', {'p_id': RpcJson.uuid(id)});
  factory CorrespondenceRequest.listFiles({String? search, bool activeOnly = true,
    int limit = 20, CorrespondenceCursor? cursor}) =>
      CorrespondenceRequest._('list_file_references', {
        'p_search': search, 'p_active_only': activeOnly, ..._page(limit, cursor),
      });
  factory CorrespondenceRequest.createFile({required String requestId,
    required String fileNumber, required String title}) =>
      CorrespondenceRequest._('create_file_reference', {
        'p_request_id': RpcJson.uuid(requestId), 'p_data': _payload({
          'file_number': _required(fileNumber, 200), 'title': _required(title, 500),
        }),
      });
  static JsonMap _letter({required String subject, required String sender,
    required String recipient, String? referenceNumber, String? fileReferenceId,
    String? letterDate, String? category, LetterPriority priority = LetterPriority.normal,
    LetterVisibility visibility = LetterVisibility.restricted, String? notes}) => {
      'subject': _required(subject, 500), 'sender': _required(sender, 500),
      'recipient': _required(recipient, 500), 'reference_number': referenceNumber,
      'file_reference_id': _id(fileReferenceId), 'letter_date': _date(letterDate),
      'category': category, 'priority': priority.name, 'visibility': visibility.name,
      'notes': notes,
    };
  factory CorrespondenceRequest.registerIncoming({required String requestId,
    required String registrationNumber, required String receivedDate,
    required String subject, required String sender, required String recipient,
    String? referenceNumber, String? fileReferenceId, String? letterDate,
    String? category, LetterPriority priority = LetterPriority.normal,
    LetterVisibility visibility = LetterVisibility.restricted, String? notes}) =>
      CorrespondenceRequest._('register_incoming_correspondence', {
        'p_request_id': RpcJson.uuid(requestId), 'p_data': _payload({
          ..._letter(subject: subject, sender: sender, recipient: recipient,
            referenceNumber: referenceNumber, fileReferenceId: fileReferenceId,
            letterDate: letterDate, category: category, priority: priority,
            visibility: visibility, notes: notes),
          'registration_number': _required(registrationNumber, 200),
          'received_date': RpcJson.date(receivedDate),
        }),
      });
  factory CorrespondenceRequest.createOutgoing({required String requestId,
    required String subject, required String sender, required String recipient,
    String? referenceNumber, String? fileReferenceId, String? letterDate,
    String? category, LetterPriority priority = LetterPriority.normal,
    LetterVisibility visibility = LetterVisibility.restricted, String? notes}) =>
      CorrespondenceRequest._('create_outgoing_correspondence', {
        'p_request_id': RpcJson.uuid(requestId), 'p_data': _payload(_letter(
          subject: subject, sender: sender, recipient: recipient,
          referenceNumber: referenceNumber, fileReferenceId: fileReferenceId,
          letterDate: letterDate, category: category, priority: priority,
          visibility: visibility, notes: notes)),
      });
  // Absent key = unchanged; present null = clear optional field.
  factory CorrespondenceRequest.update({required String id, required int expectedVersion,
    required Map<String, String?> changes}) {
    const allowed = {'reference_number', 'file_reference_id', 'subject', 'sender',
      'recipient', 'letter_date', 'category', 'priority', 'notes'};
    if (changes.keys.any((key) => !allowed.contains(key))) {
      throw ArgumentError('Unsupported correspondence field');
    }
    final data = Map<String, String?>.from(changes);
    for (final key in ['subject', 'sender', 'recipient']) {
      if (data.containsKey(key)) _required(data[key] ?? '', 500);
    }
    if (data.containsKey('priority')) RpcJson.choice(data['priority'], LetterPriority.values);
    _id(data['file_reference_id']);
    _date(data['letter_date']);
    return CorrespondenceRequest._('update_correspondence', {
      ..._version(id, expectedVersion), 'p_data': _payload(data),
    });
  }
  factory CorrespondenceRequest.updateFile({required String id, required int expectedVersion,
    String? title, bool? isActive}) => CorrespondenceRequest._('update_file_reference', {
      ..._version(id, expectedVersion), 'p_data': _payload({
        if (title != null) 'title': _required(title, 500),
        'is_active': ?isActive,
      }),
    });
  factory CorrespondenceRequest.submit({required String id, required int expectedVersion}) =>
      CorrespondenceRequest._('submit_correspondence', _version(id, expectedVersion));
  factory CorrespondenceRequest.review({required String id, required int expectedVersion,
    required ReviewDecision decision, required String instruction}) =>
      CorrespondenceRequest._('review_correspondence', {..._version(id, expectedVersion),
        'p_decision': rpcEnumValue(decision), 'p_instruction': _required(instruction, 4000)});
  factory CorrespondenceRequest.listAssignees() =>
      CorrespondenceRequest._('list_correspondence_assignees', {});
  factory CorrespondenceRequest.assign({required String id, required int expectedVersion,
    required String instruction, required List<String> assigneeIds, String? dueDate}) {
    final ids = List<String>.unmodifiable(assigneeIds.map(RpcJson.uuid));
    if (ids.isEmpty || ids.length > 16 || ids.map((id) => id.toLowerCase()).toSet().length != ids.length) {
      throw ArgumentError('Invalid assignee list');
    }
    return CorrespondenceRequest._('assign_correspondence', {..._version(id, expectedVersion),
      'p_instruction': _required(instruction, 4000), 'p_assignee_ids': ids,
      'p_due_date': _date(dueDate)});
  }
  static JsonMap _assignment(String id, int version, String assignmentId, int assignmentVersion) => {
    ..._version(id, version), 'p_assignment_id': RpcJson.uuid(assignmentId),
    'p_expected_assignment_version': RpcJson.version(assignmentVersion),
  };
  factory CorrespondenceRequest.revokeAssignment({required String id, required int expectedVersion,
    required String assignmentId, required int expectedAssignmentVersion, required String reason}) =>
      CorrespondenceRequest._('revoke_correspondence_assignment', {
        ..._assignment(id, expectedVersion, assignmentId, expectedAssignmentVersion),
        'p_reason': _required(reason, 4000),
      });
  factory CorrespondenceRequest.updateAssignment({required String id, required int expectedVersion,
    required String assignmentId, required int expectedAssignmentVersion,
    required AssignmentStatus status, String? resolutionNotes}) {
    if (status != AssignmentStatus.inProgress && status != AssignmentStatus.completed) {
      throw ArgumentError('Invalid assignment transition');
    }
    if (status == AssignmentStatus.completed) _required(resolutionNotes ?? '', 4000);
    return CorrespondenceRequest._('update_correspondence_assignment', {
      ..._assignment(id, expectedVersion, assignmentId, expectedAssignmentVersion),
      'p_status': rpcEnumValue(status), 'p_resolution_notes': resolutionNotes,
    });
  }
  factory CorrespondenceRequest.complete({required String id, required int expectedVersion,
    required String instruction}) => CorrespondenceRequest._('complete_correspondence', {
      ..._version(id, expectedVersion), 'p_instruction': _required(instruction, 4000),
    });
  // Module 3.5D-2B-1. Extended outgoing workflow and history.
  factory CorrespondenceRequest.sign({required String id,
    required int expectedVersion, required String instruction}) =>
      CorrespondenceRequest._('sign_correspondence', {
        ..._version(id, expectedVersion),
        'p_instruction': _workflowText(instruction, 4000,
          requiredValue: true, allowControls: true),
      });

  factory CorrespondenceRequest.registerSigned({required String id,
    required int expectedVersion, required String registrationNumber}) =>
      CorrespondenceRequest._('register_signed_correspondence', {
        ..._version(id, expectedVersion),
        'p_registration_number': _workflowText(registrationNumber, 200,
          requiredValue: true),
      });

  factory CorrespondenceRequest.dispatch({required String id,
    required int expectedVersion, required String method,
    required String destination, required String dispatchedAt,
    String? trackingReference, String? proofDocumentId, String? notes}) {
    const methods = {'hand_delivery', 'post', 'courier', 'email', 'other'};
    if (!methods.contains(method)) {
      throw ArgumentError('Invalid dispatch method');
    }
    return CorrespondenceRequest._('dispatch_correspondence', {
      ..._version(id, expectedVersion),
      'p_method': method,
      'p_destination': _workflowText(destination, 500, requiredValue: true),
      'p_dispatched_at': RpcJson.timestamp(dispatchedAt),
      'p_tracking_reference': _workflowText(trackingReference, 200),
      'p_proof_document_id': _id(proofDocumentId),
      'p_notes': _workflowText(notes, 4000, allowControls: true),
    });
  }

  static String? _workflowText(String? value, int max, {
    bool requiredValue = false, bool allowControls = false,
  }) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      if (requiredValue) {
        throw ArgumentError('Invalid required text');
      }
      return null;
    }
    if (trimmed.runes.length > max ||
        (!allowControls && trimmed.runes.any((c) => c < 32 ||
          (c >= 127 && c <= 159))) || trimmed.runes.contains(0)) {
      throw ArgumentError('Invalid workflow text');
    }
    return trimmed;
  }

  factory CorrespondenceRequest.statusHistory({required String id,
    int limit = 20, CorrespondenceCursor? cursor}) =>
      CorrespondenceRequest._('list_correspondence_status_history', {
        'p_id': RpcJson.uuid(id), ..._page(limit, cursor),
      });

  factory CorrespondenceRequest.auditHistory({required String id,
    int limit = 20, CorrespondenceCursor? cursor}) =>
      CorrespondenceRequest._('list_correspondence_audit_history', {
        'p_id': RpcJson.uuid(id), ..._page(limit, cursor),
      });
}
