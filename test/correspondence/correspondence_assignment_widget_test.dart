
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/core/services/supabase_access_profile_service.dart';
import 'package:upp_one/modules/correspondence/pages/correspondence_detail_page.dart';
import 'package:upp_one/modules/correspondence/repositories/correspondence_simulated_list.dart';

void main() {
  const identity = AccessSessionIdentity(
    userId: 'h3-test-user',
    sessionId: 'h3-test-session',
  );

  const recordId =
      '00000000-0000-4000-8000-000000000028';

  final record = findSimulatedCorrespondence(
    recordId,
    const [],
  )!;

  final reviewButton = find.text('Semak borang');

  final saveButton =
      find.text('Simpan minit & PIC (simulasi)');

  Future<void> openPage(
    WidgetTester tester, {
    bool allowed = true,
    String? Function(
      int,
      String,
      List<String>,
      String,
    )? onAssign,
  }) async {
    await tester.binding.setSurfaceSize(
      const Size(1200, 2400),
    );

    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CorrespondenceDetailPage(
            record: record,
            identity: identity,
            allowsAccess: () => true,
            allowsAssignment: () => allowed,
            onBack: () {},
            onAssign: onAssign,
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.drag(
      find.byType(ListView),
      const Offset(0, -700),
    );

    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(
    WidgetTester tester,
    Finder finder,
  ) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('Module 2.4H-3A assignment UI', () {
    testWidgets(
      'H3-01 authorized assignment form is available',
      (tester) async {
        await openPage(
          tester,
          onAssign: (_, _, _, _) => null,
        );

        expect(
          find.text(
            'Borang minit simulasi — gunakan data rekaan sahaja.',
          ),
          findsOneWidget,
        );

        expect(
          find.byType(TextField),
          findsNWidgets(2),
        );

        expect(
          find.byType(CheckboxListTile),
          findsNWidgets(3),
        );

        expect(saveButton, findsOneWidget);
      },
    );

    testWidgets(
      'H3-02 empty instruction and PIC are rejected',
      (tester) async {
        await openPage(tester);

        await tapVisible(tester, reviewButton);

        expect(
          find.text(
            'Masukkan arahan minit (maksimum 4000 aksara).',
          ),
          findsOneWidget,
        );

        await tester.enterText(
          find.byType(TextField).first,
          'Sila semak surat simulasi.',
        );

        await tapVisible(tester, reviewButton);

        expect(
          find.text(
            'Pilih sekurang-kurangnya seorang PIC.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'H3-03 multiple PIC and target date validation',
      (tester) async {
        await openPage(tester);

        await tester.enterText(
          find.byType(TextField).first,
          'Sila ambil tindakan.',
        );

        await tapVisible(
          tester,
          find.text('Pegawai Simulasi A'),
        );

        await tapVisible(
          tester,
          find.text('Pegawai Simulasi B'),
        );

        await tester.enterText(
          find.byType(TextField).last,
          '2026-02-30',
        );

        await tapVisible(tester, reviewButton);

        expect(
          find.text(
            'Tarikh sasaran tidak sah. Gunakan YYYY-MM-DD.',
          ),
          findsOneWidget,
        );

        await tester.enterText(
          find.byType(TextField).last,
          '2026-12-31',
        );

        await tapVisible(tester, reviewButton);

        expect(
          find.text(
            'Borang sah. Sedia untuk disimpan.',
          ),
          findsOneWidget,
        );

        final selected = tester
            .widgetList<CheckboxListTile>(
              find.byType(CheckboxListTile),
            )
            .where((item) => item.value == true);

        expect(selected.length, 2);
      },
    );

    testWidgets(
      'H3-04 valid assignment is submitted once',
      (tester) async {
        var calls = 0;
        int? submittedVersion;
        String? submittedInstruction;
        List<String>? submittedPics;
        String? submittedDue;

        await openPage(
          tester,
          onAssign: (
            version,
            instruction,
            pics,
            due,
          ) {
            calls++;
            submittedVersion = version;
            submittedInstruction = instruction;
            submittedPics = List<String>.of(pics);
            submittedDue = due;
            return null;
          },
        );

        await tester.enterText(
          find.byType(TextField).first,
          'Sediakan laporan tindakan.',
        );

        await tapVisible(
          tester,
          find.text('Pegawai Simulasi A'),
        );

        await tapVisible(
          tester,
          find.text('Pegawai Simulasi B'),
        );

        await tester.enterText(
          find.byType(TextField).last,
          '2026-12-31',
        );

        await tapVisible(tester, saveButton);

        expect(calls, 1);
        expect(submittedVersion, record.version);

        expect(
          submittedInstruction,
          'Sediakan laporan tindakan.',
        );

        expect(
          submittedPics,
          unorderedEquals([
            'Pegawai Simulasi A',
            'Pegawai Simulasi B',
          ]),
        );

        expect(submittedDue, '2026-12-31');

        expect(
          find.text(
            'Minit dan PIC simulasi berjaya disimpan.',
          ),
          findsOneWidget,
        );

        await tapVisible(tester, saveButton);

        expect(calls, 1);
      },
    );

    testWidgets(
      'H3-06 unauthorized assignment form is unavailable',
      (tester) async {
        await openPage(tester, allowed: false);

        expect(
          find.text(
            'Penetapan PIC tidak tersedia untuk peranan atau status surat ini.',
          ),
          findsOneWidget,
        );

        expect(find.byType(TextField), findsNothing);

        expect(
          find.byType(CheckboxListTile),
          findsNothing,
        );

        expect(saveButton, findsNothing);
      },
    );
  });
}
