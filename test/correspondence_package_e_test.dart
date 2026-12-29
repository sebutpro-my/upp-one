import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:upp_one/core/models/app_navigation_item.dart';
import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/controllers/correspondence_transaction_recovery.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_request_models.dart';
import 'package:upp_one/modules/correspondence/repositories/supabase_correspondence_repository.dart';
import 'package:upp_one/modules/correspondence/widgets/correspondence_calendar_field.dart';

const id = '10000000-0000-4000-8000-000000000001';
const identity = AccessSessionIdentity(
  userId: id, sessionId: '10000000-0000-4000-8000-000000000002',
);
const timestamp = '2026-12-28T15:07:17Z';
JsonMap receipt() => {
  'assignment_id': id, 'assigned_at': timestamp, 'completed_at': timestamp,
  'due_date': '2026-12-29', 'resolution_notes': 'Ujian selesai',
};

void main() {
  test('E2 calendar display preserves canonical date', () {
    expect(correspondenceDateDisplay('2026-12-29'), '29/12/2026');
    expect(correspondenceDateDisplay('2028-02-29'), '29/02/2028');
    expect(correspondenceDateDisplay('2026-02-29'), 'Tarikh tidak sah');
    expect(correspondenceDateDisplay(''), '');
  });

  testWidgets('E2 calendar side button opens calendar-only dialog', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
      CorrespondenceCalendarField(value: '2026-12-29', label: 'Tarikh surat',
        canEdit: () => true, onChanged: (_) {}),
    )));
    expect(find.text('29/12/2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Buka kalendar'));
    await tester.pumpAndSettle();
    final dialog = tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(dialog.initialEntryMode, DatePickerEntryMode.calendarOnly);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('E2 optional date clears and blocked date cannot open', (tester) async {
    var edited = '2026-12-29';
    Widget field(bool enabled) => MaterialApp(home: Scaffold(body:
      CorrespondenceCalendarField(value: '2026-12-29', label: 'Tarikh',
        canEdit: () => enabled, onChanged: (v) => edited = v),
    ));
    await tester.pumpWidget(field(true));
    await tester.tap(find.byTooltip('Kosongkan tarikh'));
    expect(edited, '');
    await tester.pumpWidget(field(false));
    final calendarButton = find.widgetWithIcon(
      IconButton,
      Icons.calendar_today,
    );

    expect(calendarButton, findsOneWidget);
    expect(
      tester.widget<IconButton>(calendarButton).onPressed,
      isNull,
    );
  });

  test('E2 directory label is permission-derived, no permission change', () {
    final read = AppNavigationItem.visibleItems((code) => code == 'accounts.view');
    expect(read.single.label, 'Direktori Kakitangan');
    expect(read.single.permissionCode, 'accounts.view');
    final admin = AppNavigationItem.visibleItems(
      (code) => const {'accounts.view', 'accounts.manage'}.contains(code));
    expect(admin.single.label, 'Pengurusan Kakitangan');
  });

  test('E2 history payload accepts no caller or parent selector', () {
    final request = CorrespondenceRequest.listOwnCompletedAssignments();
    expect(request.rpcName, 'list_my_completed_correspondence_assignments');
    expect(request.params, {
      'p_limit': 20, 'p_before_created_at': null, 'p_before_id': null,
    });
    expect(() => OwnCompletedAssignment.fromJson({...receipt(), 'subject': 'secret'}),
        throwsFormatException);
    expect(() => OwnCompletedAssignment.fromJson({...receipt(), 'correspondence_id': id}),
        throwsFormatException);
    expect(OwnCompletedAssignment.fromJson(receipt()).assignmentId, id);
  });

  test('E2 history transport rejects changed session before exposing rows', () async {
    var current = true;
    final repository = SupabaseCorrespondenceRepository.withDependencies(
      isServiceReady: () => true, isRecoveryRestricted: () => false,
      identityProvider: () => current ? identity : null,
      runRpc: (name, params) async {
        current = false;
        return {'items': [receipt()], 'has_more': false, 'next_cursor': null};
      },
    );
    await expectLater(repository.listOwnCompletedAssignments(
      CorrespondenceRequest.listOwnCompletedAssignments(), expectedIdentity: identity),
      throwsA(isA<Exception>()));
  });

  test('E2 receipt recognises completion, not start or dispatch', () {
    CorrespondenceTransactionSnapshot snapshot(AssignmentStatus status) => (
      generation: 1,
      request: CorrespondenceRequest.updateAssignment(
        id: id, expectedVersion: 1, assignmentId: id,
        expectedAssignmentVersion: 1, status: status, resolutionNotes: 'done'),
      phase: CorrespondenceTransactionPhase.confirmed,
      result: null,
    );
    expect(isPicCompletion(snapshot(AssignmentStatus.completed)), isTrue);
    expect(isPicCompletion(snapshot(AssignmentStatus.inProgress)), isFalse);
  });
}
