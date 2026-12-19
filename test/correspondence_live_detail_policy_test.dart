// UPP ONE — 3.5D-2C/D/E. Focused offline policy regression.
import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/pages/correspondence_live_detail_page.dart';

const _id = '00000000-0000-4000-8000-000000000001';
const _actor = '00000000-0000-4000-8000-000000000002';
const _other = '00000000-0000-4000-8000-000000000003';
const _stamp = '2026-12-01T00:00:00Z';

List<String> _actions({
  String direction = 'incoming',
  required String status,
  String? creator = _actor,
  String? registration = 'UJIAN/001',
  bool archived = false,
  int workflowVersion = 1,
  String workflowId = _id,
  String? workflowStatus,
  List<JsonMap> assignments = const [],
  Set<String>? allowed,
}) {
  final record = CorrespondenceRecord.fromJson({
    'id': _id, 'direction': direction, 'status': status,
    'registration_number': registration,
    'subject': 'Rekod ujian', 'priority': 'normal', 'visibility': 'restricted',
    'created_by': creator, 'created_at': _stamp, 'updated_at': _stamp,
    'version': 1, 'archived_at': archived ? _stamp : null,
  });
  final workflow = CorrespondenceWorkflow.fromJson({
    'id': workflowId, 'version': workflowVersion,
    'status': workflowStatus ?? status, 'minutes': [], 'assignments': assignments,
  });
  return eligibleLiveWorkflowActions(
    record: record, workflow: workflow, userId: _actor,
    allowsAction: (action) => allowed == null || allowed.contains(action),
  );
}

JsonMap _assignment(String userId, String status, {String id = _id}) => {
  'id': id, 'assignee_user_id': userId, 'instruction': 'Arahan ujian',
  'status': status, 'version': 1,
};

void main() {
  test('LP01: owner-only registration and draft actions; missing ownership fails closed', () {
    expect(_actions(status: 'registered'), ['updateIncoming', 'submitIncoming']);
    expect(_actions(status: 'registered', creator: _other), isEmpty);
    expect(_actions(direction: 'outgoing', status: 'draft', registration: null),
        ['updateOutgoing', 'submitOutgoing']);
    expect(_actions(direction: 'outgoing', status: 'returned', creator: null),
        isEmpty);
    expect(_actions(status: 'registered', allowed: {}), isEmpty);
  });

  test('LP02: assignment, own PIC transitions and completion prerequisites', () {
    expect(_actions(status: 'awaiting_minutes'), ['assign']);
    expect(_actions(status: 'awaiting_action', assignments: [
      _assignment(_actor, 'pending'),
    ]), ['assign', 'revoke', 'start']);
    expect(_actions(status: 'in_progress', assignments: [
      _assignment(_other, 'in_progress'),
    ]), ['assign', 'revoke']);
    expect(_actions(status: 'in_progress', assignments: [
      _assignment(_actor, 'in_progress'),
    ]), ['assign', 'revoke', 'finish']);
    expect(_actions(status: 'in_progress', assignments: [
      _assignment(_actor, 'completed'), _assignment(_other, 'pending', id: _other),
    ]), ['assign', 'revoke']);
    expect(_actions(status: 'in_progress', assignments: [
      _assignment(_actor, 'completed'),
    ]), ['assign', 'close']);
    expect(_actions(status: 'in_progress', assignments: [
      _assignment(_actor, 'revoked'),
    ]), ['assign']);
  });

  test('LP03: no self-review; outgoing signing, registration and dispatch are distinct', () {
    expect(_actions(direction: 'outgoing', status: 'under_review'), isEmpty);
    expect(_actions(direction: 'outgoing', status: 'under_review', creator: _other,
        allowed: {'return'}), ['return']);
    expect(_actions(direction: 'outgoing', status: 'under_review', creator: _other),
        ['return', 'approve']);
    expect(_actions(direction: 'outgoing', status: 'under_review', creator: null),
        isEmpty);
    expect(_actions(direction: 'outgoing', status: 'awaiting_signature'), ['sign']);
    expect(_actions(direction: 'outgoing', status: 'signed', registration: null),
        ['registerSigned']);
    expect(_actions(direction: 'outgoing', status: 'signed'), isEmpty);
    expect(_actions(direction: 'outgoing', status: 'registered'), ['dispatch']);
    expect(_actions(direction: 'outgoing', status: 'registered', registration: null),
        isEmpty);
  });

  test('LP04: archived, closed and inconsistent snapshots reject all actions', () {
    expect(_actions(status: 'registered', archived: true), isEmpty);
    for (final status in ['completed', 'cancelled']) {
      expect(_actions(status: status), isEmpty);
    }
    expect(_actions(direction: 'outgoing', status: 'sent'), isEmpty);
    expect(_actions(status: 'registered', workflowVersion: 2), isEmpty);
    expect(_actions(status: 'registered', workflowId: _other), isEmpty);
    expect(_actions(status: 'registered', workflowStatus: 'awaiting_minutes'), isEmpty);
  });
}
