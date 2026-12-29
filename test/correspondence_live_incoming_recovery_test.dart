// UPP ONE — 3.5C-3B-2. Session-owned draft and navigation, offline only.
import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_transaction_recovery.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';

const _identity = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000002',
);
const _other = AccessSessionIdentity(
  userId: '00000000-0000-4000-8000-000000000001',
  sessionId: '00000000-0000-4000-8000-000000000003',
);
const LiveIncomingEditorDraft _draft = (
  selectedFile: null,
  registrationNumber: 'UJIAN/001',
  referenceNumber: 'REF/01',
  subject: 'Surat rekaan',
  sender: 'Pengirim',
  recipient: 'Penerima',
  receivedDate: '2026-12-01',
  letterDate: '2026-11-30',
  category: 'Ujian',
  notes: 'Catatan rekaan',
  priority: LetterPriority.urgent,
  visibility: LetterVisibility.restricted,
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
      allowsOperation: (name) => allowed && const {
        'register_incoming_correspondence',
        'create_file_reference',
      }.contains(name),
    );
  });
  tearDown(() => recovery.dispose());

  test('IDR01 — draft and navigation survive temporary access recheck', () {
    recovery.openIncomingPage(_identity);
    recovery.saveIncomingDraft(_identity, _draft);
    allowed = false;
    expect(recovery.incomingPageOpen(_identity), isFalse);
    expect(recovery.incomingDraft(_identity), isNull);
    allowed = true;
    expect(recovery.incomingPageOpen(_identity), isTrue);
    expect(recovery.incomingDraft(_identity), _draft);
  });

  test('IDR02 — cross-session read and save denied', () {
    recovery.openIncomingPage(_identity);
    recovery.saveIncomingDraft(_identity, _draft);
    expect(recovery.incomingPageOpen(_other), isFalse);
    expect(recovery.incomingDraft(_other), isNull);
    recovery.saveIncomingDraft(_other, _draft);
    expect(recovery.incomingDraft(_identity), _draft);
    sameSession = false;
    expect(recovery.incomingDraft(_identity), isNull);
    recovery.dispose();
    sameSession = true;
    expect(recovery.incomingPageOpen(_identity), isFalse);
  });

  test('IDR03 — reset and explicit exit discard draft', () {
    recovery.openIncomingPage(_identity);
    recovery.saveIncomingDraft(_identity, _draft);
    recovery.clearIncomingDraft();
    expect(recovery.incomingPageOpen(_identity), isTrue);
    expect(recovery.incomingDraft(_identity), isNull);
    recovery.saveIncomingDraft(_identity, _draft);
    recovery.clearIncomingPage();
    expect(recovery.incomingPageOpen(_identity), isFalse);
    recovery.openIncomingPage(_identity);
    expect(recovery.incomingDraft(_identity), isNull);
  });

  test('IDR04 — live file and incoming drafts are isolated', () {
    recovery.openIncomingPage(_identity);
    recovery.saveIncomingDraft(_identity, _draft);
    recovery.openFilePage(_identity);
    expect(recovery.incomingPageOpen(_identity), isFalse);
    expect(recovery.incomingDraft(_identity), isNull);
    recovery.saveFileDraft(_identity, (
      original: null, number: 'F01', title: 'Fail rekaan', active: true,
    ));
    recovery.openIncomingPage(_identity);
    expect(recovery.filePageOpen(_identity), isFalse);
    expect(recovery.fileDraft(_identity), isNull);
    expect(recovery.incomingDraft(_identity), isNull);
  });

  test('IDR05 — dispatch clears draft but navigation exit retains transaction', () {
    recovery.openIncomingPage(_identity);
    recovery.saveIncomingDraft(_identity, _draft);
    final ticket = recovery.begin(
      _identity,
      CorrespondenceRequest.registerIncoming(
        requestId: '00000000-0000-4000-8000-000000000004',
        registrationNumber: _draft.registrationNumber,
        receivedDate: _draft.receivedDate,
        subject: _draft.subject,
        sender: _draft.sender,
        recipient: _draft.recipient,
      ),
    );
    expect(ticket, isNotNull);
    expect(recovery.incomingDraft(_identity), isNull);
    recovery.clearIncomingPage();
    expect(recovery.phase(_identity), CorrespondenceTransactionPhase.dispatched);
  });
}
