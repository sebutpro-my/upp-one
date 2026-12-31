// Fasa 5 Projek. Widget tests with an offline RPC double.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upp_one/core/services/guarded_rpc_client.dart';
import 'package:upp_one/modules/projects/models/project_models.dart';
import 'package:upp_one/modules/projects/pages/project_form_page.dart';
import 'package:upp_one/modules/projects/pages/projects_module_page.dart';

import 'project_fixtures.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1100, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  Widget module(RpcRunner run, {ProjectModuleNavigation? navigation}) =>
      ProjectsModulePage(
        repository: fakeRepository(run),
        navigation: navigation ?? ProjectModuleNavigation(),
        allowsAccess: () => true,
      );

  Finder input(Key key) => find.descendant(
      of: find.byKey(key), matching: find.byType(TextFormField));

  testWidgets('Senarai, penapis kad dan butang daftar', (tester) async {
    final views = <Object?>[];
    await show(tester, module((name, params) async {
      if (name == 'get_project_summary') return summaryJson;
      views.add(params['p_view']);
      return {'items': [projectJson()], 'has_more': false, 'next_cursor': null};
    }));
    expect(find.text('Menaik taraf bumbung sekolah rekaan'), findsOneWidget);
    expect(find.textContaining('RM 1,250,000.50'), findsOneWidget);
    expect(find.byKey(const Key('project_create')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.hourglass_empty));
    await tester.pumpAndSettle();
    expect(views, ['active', 'pending']);
  });

  testWidgets('Telefon: kad membawa pengguna ke senarai dan label lewat',
      (tester) async {
    tester.view.physicalSize = const Size(390, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: module(
        (name, params) async => name == 'get_project_summary' ? summaryJson : {
          'items': [
            for (var i = 0; i < 6; i++)
              {...projectJson(), 'is_late': true,
                'id': '10000000-0000-4000-8000-00000000000$i'},
          ],
          'has_more': false, 'next_cursor': null,
        }))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Lewat jadual').first);
    await tester.pumpAndSettle();
    final heading = find.text('Senarai: Lewat jadual');
    expect(tester.getTopLeft(heading).dy, inInclusiveRange(0, 200));
    expect(find.text('Lewat jadual').hitTestable(), findsWidgets);
  });

  testWidgets('Peranan lihat sahaja tidak melihat butang tindakan',
      (tester) async {
    await show(tester, module((name, params) async => name == 'get_project_monitoring'
        ? monitoringJson() : name == 'get_project'
        ? projectDetailJson(actions: const [], phases: const [])
        : {...summaryJson, 'can_create': false},
        navigation: ProjectModuleNavigation()..openProjectId = projectId));
    expect(find.text('RM 1,000,000.25'), findsOneWidget);
    for (final action in ProjectAction.values) {
      expect(find.byKey(ValueKey('project_action_${action.name}')),
          findsNothing);
    }
  });

  testWidgets('Kemajuan dihantar dengan versi semasa', (tester) async {
    final sent = <Object?>[];
    await show(tester, module((name, params) async {
      if (name == 'get_project') return projectDetailJson();
      if (name == 'get_project_monitoring') return monitoringJson();
      sent.add([name, params]);
      return {'status': 'updated', 'id': projectId, 'version': 6};
    }, navigation: ProjectModuleNavigation()..openProjectId = projectId));
    await tester.tap(find.byKey(const ValueKey('project_action_progress')));
    await tester.pumpAndSettle();
    await tester.enterText(input(const Key('project_note')), 'Siap bumbung');
    await tester.tap(find.byKey(const Key('project_action_confirm')));
    await tester.pumpAndSettle();
    expect(sent, [
      ['update_project_progress', {
        'p_id': projectId, 'p_expected_version': 5,
        'p_progress': 40, 'p_note': 'Siap bumbung',
      }],
    ]);
    expect(find.text('Projek telah dikemas kini.'), findsOneWidget);
  });

  testWidgets('Status ditangguh memerlukan catatan', (tester) async {
    final sent = <String>[];
    await show(tester, module((name, params) async {
      if (name == 'get_project') return projectDetailJson();
      if (name == 'get_project_monitoring') return monitoringJson();
      sent.add(name);
      return {'status': 'updated', 'id': projectId, 'version': 6};
    }, navigation: ProjectModuleNavigation()..openProjectId = projectId));
    await tester.tap(find.byKey(const ValueKey('project_action_phase')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ditangguh').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project_action_confirm')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.text('Catatan wajib diisi.'), findsOneWidget);
  });

  testWidgets('Borang kosong dan sumber berulang tidak dihantar',
      (tester) async {
    final sent = <String>[];
    final draft = ProjectDraft(requestId, 2026);
    Widget form(Key key) => ProjectFormPage(
      key: key,
      repository: fakeRepository((name, params) async {
        sent.add(name);
        return {'status': 'created', 'id': projectId, 'version': 1};
      }),
      draft: draft,
      allowsAccess: () => true,
      onSaved: (_) {},
      onCancel: () {},
    );
    await show(tester, form(const Key('first')));
    await tester.tap(find.byKey(const Key('project_save')));
    await tester.pumpAndSettle();
    expect(find.text('Nama projek wajib diisi.'), findsOneWidget);
    expect(find.text('Daerah wajib dipilih.'), findsOneWidget);
    expect(find.text('Sumber wajib dipilih.'), findsOneWidget);
    draft
      ..title = 'Projek rekaan'
      ..district = 'Muar'
      ..ceilingCost = '1000'
      ..fundings = [
        FundingDraft(year: 2026, source: FundingSource.p73, amount: '700'),
        FundingDraft(year: 2026, source: FundingSource.p73, amount: '500'),
      ];
    await show(tester, form(const Key('second')));
    expect(find.textContaining('melebihi siling'), findsOneWidget);
    await tester.tap(find.byKey(const Key('project_save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('dimasukkan dua kali'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('Simpanan tidak pasti diulang dengan data yang sama',
      (tester) async {
    final sent = <Object?>[];
    String? saved;
    final draft = ProjectDraft(requestId, 2026)
      ..title = 'Projek rekaan'
      ..district = 'Muar'
      ..ceilingCost = '1000'
      ..fundings = [
        FundingDraft(year: 2026, source: FundingSource.mainj, amount: '700'),
      ];
    await show(tester, ProjectFormPage(
      repository: fakeRepository((name, params) async {
        sent.add(params);
        if (sent.length == 1) throw TimeoutException('offline');
        return {'status': 'unchanged', 'id': projectId, 'version': 1};
      }),
      draft: draft,
      allowsAccess: () => true,
      onSaved: (id) => saved = id,
      onCancel: () {},
    ));
    await tester.tap(find.byKey(const Key('project_save')));
    await tester.pumpAndSettle();
    expect(draft.outcomeUnknown, isTrue);
    await tester.tap(find.text('Sahkan simpanan'));
    await tester.pump();
    await tester.pump();
    expect(saved, projectId);
    expect(sent.first, sent.last);
  });

  testWidgets('Borang kontrak menolak tarikh siap sebelum mula',
      (tester) async {
    final sent = <String>[];
    final detail = projectDetailJson()..['start_date'] = '2027-04-01';
    await show(tester, module((name, params) async {
      if (name == 'get_project') return detail;
      if (name == 'get_project_monitoring') return monitoringJson();
      sent.add(name);
      return {'status': 'updated', 'id': projectId, 'version': 6};
    }, navigation: ProjectModuleNavigation()..openProjectId = projectId));
    await tester.tap(find.byKey(const ValueKey('project_action_contract')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('project_contract_save')));
    await tester.pumpAndSettle();
    expect(find.text('Tarikh siap mesti selepas tarikh mula.'), findsOneWidget);
    expect(sent, isEmpty);
  });
}
