// UPP ONE — 3.5C-2D-2-FIX. UI draft recovery, no RPC or browser storage.
import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_transaction_recovery.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';

const _identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const _otherSession = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000003',
);
const LiveFileEditorDraft _draft = (
  original: null,
  number: 'UJIAN/001',
  title: 'Fail rekaan',
  active: true,
);

void main() {
  late bool allowed;
  late bool sameSession;
  late CorrespondenceTransactionRecovery recovery;

  setUp(() {
    allowed = true;
    sameSession = true;
    recovery = CorrespondenceTransactionRecovery(
      identity: _identity,
      isSameSession: () => sameSession,
      allowsOperation: (name) => allowed && name == 'create_file_reference',
    );
  });

  tearDown(() => recovery.dispose());

  test('FR01 - authorized draft survives temporary access recheck', () {
    recovery.openFilePage(_identity);
    recovery.saveFileDraft(_identity, _draft);
    allowed = false;
    expect(recovery.filePageOpen(_identity), isFalse);
    expect(recovery.fileDraft(_identity), isNull);
    allowed = true;
    expect(recovery.filePageOpen(_identity), isTrue);
    expect(recovery.fileDraft(_identity), _draft);
  });

  test('FR02 - another session cannot read or change the draft', () {
    recovery.openFilePage(_identity);
    recovery.saveFileDraft(_identity, _draft);
    expect(recovery.filePageOpen(_otherSession), isFalse);
    expect(recovery.fileDraft(_otherSession), isNull);
    recovery.saveFileDraft(_otherSession, (
      original: null, number: 'OTHER', title: 'Other', active: true,
    ));
    expect(recovery.fileDraft(_identity), _draft);
    sameSession = false;
    expect(recovery.fileDraft(_identity), isNull);
    recovery.dispose();
    expect(recovery.filePageOpen(_identity), isFalse);
  });

  test('FR03 - cancel clears draft; leaving clears destination', () {
    recovery.openFilePage(_identity);
    recovery.saveFileDraft(_identity, _draft);
    recovery.clearFileDraft();
    expect(recovery.fileDraft(_identity), isNull);
    expect(recovery.filePageOpen(_identity), isTrue);
    recovery.saveFileDraft(_identity, _draft);
    recovery.clearFilePage();
    expect(recovery.fileDraft(_identity), isNull);
    expect(recovery.filePageOpen(_identity), isFalse);
    recovery.openFilePage(_identity);
    expect(recovery.fileDraft(_identity), isNull);
  });

  test('FR04 - transaction slot is separate from preview draft', () {
    recovery.openFilePage(_identity);
    recovery.saveFileDraft(_identity, _draft);
    final ticket = recovery.begin(_identity, CorrespondenceRequest.createFile(
      requestId: '00000000-0000-4000-8000-000000000004',
      fileNumber: _draft.number, title: _draft.title,
    ));
    expect(ticket, isNotNull);
    expect(recovery.fileDraft(_identity), isNull);
    recovery.clearFilePage();
    expect(recovery.phase(_identity), CorrespondenceTransactionPhase.dispatched);
  });
}
