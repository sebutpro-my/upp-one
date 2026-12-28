import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/models/registration_draft.dart';

void main() {
  test('request identity and outcome are scoped to a single draft', () {
    final first = RegistrationDraft()
      ..requestId = 'test-request'
      ..invitationAttempted = true
      ..invitationCompleted = true;
    final second = RegistrationDraft();
    expect(second.requestId, isNull);
    expect(second.invitationAttempted, isFalse);
    expect(second.invitationCompleted, isFalse);
    expect(first.requestId, 'test-request');
  });

  test('clearing managed-session draft erases invitation state', () {
    final draft = RegistrationDraft()
      ..isOpen = true
      ..requestId = 'test-request'
      ..invitationAttempted = true
      ..invitationCompleted = true
      ..position = 'pj'
      ..role = 'technical_officer'
      ..serverRevision = 'revision';
    draft.fields['full_name'] = 'Test PIC';
    draft.clear();
    expect(draft.requestId, isNull);
    expect(draft.invitationAttempted, isFalse);
    expect(draft.invitationCompleted, isFalse);
    expect(draft.hasChanges, isFalse);
    expect(draft.isOpen, isFalse);
    expect(draft.serverRevision, isNull);
  });
}
