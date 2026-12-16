
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_models.dart';
import 'package:upp_one/modules/correspondence/pages/correspondence_detail_page.dart';
import 'package:upp_one/modules/correspondence/repositories/correspondence_simulated_list.dart';

void main() {
  testWidgets(
    'H3-05 updated status version and assignment history are displayed',
    (tester) async {
      const identity = AccessSessionIdentity(
        userId: 'h3-history-user',
        sessionId: 'h3-history-session',
      );

      const recordId =
          '00000000-0000-4000-8000-000000000028';

      final original = findSimulatedCorrespondence(
        recordId,
        const [],
      )!;

      expect(
        original.status,
        LetterStatus.awaitingMinutes,
      );

      const instruction =
          'Sila sediakan laporan tindakan tapak.';

      const timestamp = '2026-12-16T08:00:00Z';

      const pics = [
        'Pegawai Simulasi A',
        'Pegawai Simulasi B',
      ];

      final updated = findSimulatedCorrespondence(
        recordId,
        [
          <String, Object?>{
            'id': original.id,
            'direction': rpcEnumValue(original.direction),
            'registration_number': original.registrationNumber,
            'reference_number': original.referenceNumber,
            'file_reference_id': original.fileReferenceId,
            'subject': original.subject,
            'letter_date': original.letterDate,
            'received_date': original.receivedDate,
            'outgoing_date': original.outgoingDate,
            'category': original.category,
            'priority': rpcEnumValue(original.priority),
            'visibility': rpcEnumValue(original.visibility),
            'status': 'awaiting_action',
            'created_at': original.createdAt,
            'updated_at': timestamp,
            'version': original.version + 1,
            'archived_at': original.archivedAt,
            'sender': original.sender,
            'recipient': original.recipient,
            'notes': original.notes,
            'created_by': original.createdBy,
            'simulation_assigned_to_me': true,
          },
        ],
      )!;

      expect(
        updated.status,
        LetterStatus.awaitingAction,
      );

      expect(
        updated.version,
        original.version + 1,
      );

      await tester.binding.setSurfaceSize(
        const Size(1200, 4000),
      );

      addTearDown(() async {
        await tester.pumpWidget(
          const SizedBox.shrink(),
        );

        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CorrespondenceDetailPage(
              record: updated,
              identity: identity,
              allowsAccess: () => true,
              allowsAssignment: () => true,
              onBack: () {},
              onAssign: (_, _, _, _) => null,
              minutes: [
                <String, Object?>{
                  'record_id': recordId,
                  'instruction': instruction,
                  'pics': pics,
                  'due': '2026-12-31',
                  'created_at': timestamp,
                },
              ],
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text('Menunggu tindakan'),
        findsOneWidget,
      );

      expect(
        find.text(instruction),
        findsOneWidget,
      );

      expect(
        find.text(
          'Pegawai Simulasi A, Pegawai Simulasi B',
        ),
        findsOneWidget,
      );

      expect(
        find.text('2026-12-31'),
        findsOneWidget,
      );

      expect(
        find.text('Sejarah rekod'),
        findsOneWidget,
      );

      expect(
        find.text('Versi rekod'),
        findsOneWidget,
      );

      expect(
        find.text(updated.version.toString()),
        findsOneWidget,
      );

      for (final name in pics) {
        final tile = find.widgetWithText(
          CheckboxListTile,
          '$name (sudah ditetapkan)',
        );

        expect(tile, findsOneWidget);

        expect(
          tester.widget<CheckboxListTile>(tile).onChanged,
          isNull,
        );
      }

      final remainingPic = find.widgetWithText(
        CheckboxListTile,
        'Pegawai Simulasi C',
      );

      expect(remainingPic, findsOneWidget);

      expect(
        tester
            .widget<CheckboxListTile>(remainingPic)
            .onChanged,
        isNotNull,
      );
    },
  );
}
