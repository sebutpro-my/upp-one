// UPP ONE — 3.5C-3C-2. Session-owned draft and navigation, offline only.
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
const LiveOutgoingEditorDraft _draft = (
  selectedFile: null,
  fileQuery: 'UJIAN',
  volume: '2',
  sequence: '15',
  pickerOpen: true,
  referenceNumber: 'REF/01',
  subject: 'Surat rekaan',
  sender: 'Pengirim',
  recipient: 'Penerima',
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
        'create_outgoing_correspondence',
        'create_file_reference',
      }.contains(name),
    );
  });
  tearDown(() => recovery.dispose());

  test('ODR01 — draft and navigation survive temporary access recheck', () {
    recovery.openOutgoingPage(_identity);
    recovery.saveOutgoingDraft(_identity, _draft);
    allowed = false;
    expect(recovery.outgoingPageOpen(_identity), isFalse);
    expect(recovery.outgoingDraft(_identity), isNull);
    allowed = true;
    expect(recovery.outgoingPageOpen(_identity), isTrue);
    expect(recovery.outgoingDraft(_identity), _draft);
  });

  test('ODR02 — cross-session read and save denied', () {
    recovery.openOutgoingPage(_identity);
    recovery.saveOutgoingDraft(_identity, _draft);
    expect(recovery.outgoingPageOpen(_other), isFalse);
    expect(recovery.outgoingDraft(_other), isNull);
    recovery.saveOutgoingDraft(_other, _draft);
    expect(recovery.outgoingDraft(_identity), _draft);
    sameSession = false;
    expect(recovery.outgoingDraft(_identity), isNull);
    recovery.dispose();
    sameSession = true;
    expect(recovery.outgoingPageOpen(_identity), isFalse);
  });

  test('ODR03 — reset and explicit exit discard draft', () {
    recovery.openOutgoingPage(_identity);
    recovery.saveOutgoingDraft(_identity, _draft);
    recovery.clearOutgoingDraft();
    expect(recovery.outgoingPageOpen(_identity), isTrue);
    expect(recovery.outgoingDraft(_identity), isNull);
    recovery.saveOutgoingDraft(_identity, _draft);
    recovery.clearOutgoingPage();
    expect(recovery.outgoingPageOpen(_identity), isFalse);
    recovery.openOutgoingPage(_identity);
    expect(recovery.outgoingDraft(_identity), isNull);
  });

  test('ODR04 — live file and outgoing drafts are isolated', () {
    recovery.openOutgoingPage(_identity);
    recovery.saveOutgoingDraft(_identity, _draft);
    recovery.openFilePage(_identity);
    expect(recovery.outgoingPageOpen(_identity), isFalse);
    expect(recovery.outgoingDraft(_identity), isNull);
    recovery.saveFileDraft(_identity, (
      original: null, number: 'F01', title: 'Fail rekaan', active: true,
    ));
    recovery.openOutgoingPage(_identity);
    expect(recovery.filePageOpen(_identity), isFalse);
    expect(recovery.fileDraft(_identity), isNull);
    expect(recovery.outgoingDraft(_identity), isNull);
  });

  test('ODR05 — dispatch clears draft but navigation exit retains transaction', () {
    recovery.openOutgoingPage(_identity);
    recovery.saveOutgoingDraft(_identity, _draft);
    final ticket = recovery.begin(
      _identity,
      CorrespondenceRequest.createOutgoing(
        requestId: '00000000-0000-4000-8000-000000000004',
        subject: _draft.subject,
        sender: _draft.sender,
        recipient: _draft.recipient,
      ),
    );
    expect(ticket, isNotNull);
    expect(recovery.outgoingDraft(_identity), isNull);
    recovery.clearOutgoingPage();
    expect(recovery.phase(_identity), CorrespondenceTransactionPhase.dispatched);
  });
}
