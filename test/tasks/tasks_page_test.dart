// Fasa 4 Tugasan. Widget tests with an offline RPC double.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upp_one/modules/tasks/models/task_models.dart';
import 'package:upp_one/modules/tasks/pages/task_form_page.dart';
import 'package:upp_one/modules/tasks/pages/tasks_module_page.dart';
import 'package:upp_one/modules/tasks/repositories/tasks_repository.dart';

import 'task_fixtures.dart';

const _summary = {
  'open': 1, 'mine_open': 1, 'overdue': 0, 'submitted': 0, 'completed': 0,
};

void main() {
  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  Widget module(TaskRpcRunner run, {
    bool canCreate = false, bool allowed = true, TaskModuleNavigation? navigation,
  }) => TasksModulePage(
    repository: fakeRepository(run),
    navigation: navigation ?? TaskModuleNavigation(),
    allowsAccess: () => allowed,
    canCreate: canCreate,
  );

  testWidgets('Tanpa akses: tiada data dan tiada permintaan', (tester) async {
    final calls = <String>[];
    await show(tester, module((name, params) async {
      calls.add(name);
      return null;
    }, allowed: false));
    expect(find.text('Akses tugasan tidak tersedia.'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('PIC membuka tugasan dan menghantar untuk pengesahan',
      (tester) async {
    var status = 'in_progress';
    final submitted = <Object?>[];
    await show(tester, module((name, params) async {
      switch (name) {
        case 'list_tasks':
          return {'items': [taskJson(status: status)], 'has_more': false,
            'next_cursor': null};
        case 'get_task_summary':
          return _summary;
        case 'get_task':
          return taskDetailJson(status: status, actions: status == 'submitted'
              ? ['note'] : ['progress', 'submit', 'note']);
        case 'submit_task':
          submitted.add(params);
          status = 'submitted';
          return {'status': 'updated', 'id': taskId, 'version': 3};
      }
      throw StateError(name);
    }));
    expect(find.byKey(const Key('task_create')), findsNothing);
    await tester.tap(find.text('Periksa paip bocor'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('task_action_approve')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('task_action_submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task_action_confirm')));
    await tester.pumpAndSettle();
    expect(submitted, isEmpty, reason: 'Catatan wajib');
    await tester.enterText(find.descendant(
      of: find.byKey(const Key('task_note')),
      matching: find.byType(TextFormField)), 'Paip telah ditukar');
    await tester.tap(find.byKey(const Key('task_action_confirm')));
    await tester.pumpAndSettle();
    expect(submitted, [
      {'p_id': taskId, 'p_expected_version': 2, 'p_note': 'Paip telah ditukar'},
    ]);
    expect(find.text('Tugasan telah dikemas kini.'), findsOneWidget);
    expect(find.byKey(const ValueKey('task_action_submit')), findsNothing);
  });

  testWidgets('Konflik versi dimaklumkan dan butiran dimuat semula',
      (tester) async {
    var loads = 0;
    await show(tester, module((name, params) async {
      if (name == 'get_task') {
        loads++;
        return taskDetailJson();
      }
      return {'status': 'conflict', 'id': taskId, 'version': 9};
    }, navigation: TaskModuleNavigation()..openTaskId = taskId));
    await tester.tap(find.byKey(const ValueKey('task_action_progress')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task_action_confirm')));
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(find.textContaining('baru diubah oleh pengguna lain'), findsOneWidget);
  });

  testWidgets('Telefon: kad membawa pengguna terus ke senarai ditapis',
      (tester) async {
    final statuses = <Object?>[];
    tester.view.physicalSize = const Size(390, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: module(
        (name, params) async {
      if (name == 'get_task_summary') return _summary;
      statuses.add(params['p_status']);
      return {
        'items': [
          for (var i = 0; i < 6; i++)
            {...taskJson(), 'id': '10000000-0000-4000-8000-00000000000$i'},
        ],
        'has_more': false, 'next_cursor': null,
      };
    }))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Menunggu pengesahan').first);
    await tester.pumpAndSettle();
    expect(statuses, [null, 'submitted']);
    final heading = find.text('Senarai: Menunggu pengesahan');
    expect(tester.getTopLeft(heading).dy, inInclusiveRange(0, 200));
    expect(find.text('Periksa paip bocor').hitTestable(), findsWidgets);
  });

  testWidgets('Ralat senarai boleh dicuba semula', (tester) async {
    var fail = true;
    await show(tester, module((name, params) async {
      if (fail) throw TimeoutException('offline');
      return name == 'list_tasks'
          ? {'items': <Object?>[], 'has_more': false, 'next_cursor': null}
          : _summary;
    }));
    expect(find.text(TaskError.requestFailed.message), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Cuba Semula'));
    await tester.pumpAndSettle();
    expect(find.text('Tiada tugasan aktif'), findsOneWidget);
  });

  testWidgets('Simpanan tidak pasti mengunci borang dan mengulang data sama',
      (tester) async {
    final sent = <Object?>[];
    String? savedId;
    final draft = TaskDraft(requestId)
      ..title = 'Tugasan rekaan'
      ..assigneeUserId = identity.userId
      ..dueDate = '2099-01-01';
    await show(tester, TaskFormPage(
      repository: fakeRepository((name, params) async {
        if (name == 'list_task_assignees') {
          return [
            {'user_id': identity.userId, 'full_name': 'Kakitangan Rekaan',
              'position_label': 'Penolong Jurutera'},
          ];
        }
        sent.add(params);
        if (sent.length == 1) throw TimeoutException('offline');
        return {'status': 'unchanged', 'id': taskId, 'version': 1};
      }),
      draft: draft,
      allowsAccess: () => true,
      onSaved: (id) => savedId = id,
      onCancel: () {},
    ));
    await tester.tap(find.byKey(const Key('task_save')));
    await tester.pumpAndSettle();
    expect(draft.outcomeUnknown, isTrue);
    expect(savedId, isNull);
    await tester.tap(find.text('Sahkan simpanan'));
    await tester.pump();
    await tester.pump();
    expect(savedId, taskId);
    expect(sent, hasLength(2));
    expect(sent.first, sent.last);
  });

  testWidgets('Borang kosong tidak dihantar', (tester) async {
    final calls = <String>[];
    await show(tester, TaskFormPage(
      repository: fakeRepository((name, params) async {
        calls.add(name);
        return <Object?>[];
      }),
      draft: TaskDraft(requestId),
      allowsAccess: () => true,
      onSaved: (_) {},
      onCancel: () {},
    ));
    await tester.tap(find.byKey(const Key('task_save')));
    await tester.pumpAndSettle();
    expect(calls, ['list_task_assignees']);
    expect(find.text('Tajuk wajib diisi.'), findsOneWidget);
    expect(find.text('Tarikh akhir wajib dipilih.'), findsOneWidget);
  });
}
