// Fasa 4 Tugasan. Offline tests; no Supabase connection.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/config/tasks_release_config.dart';
import 'package:upp_one/core/models/app_navigation_item.dart';
import 'package:upp_one/modules/tasks/models/task_models.dart';
import 'package:upp_one/modules/tasks/repositories/tasks_repository.dart';

import 'task_fixtures.dart';

Matcher _fails(TaskError error) => throwsA(
    isA<TaskException>().having((item) => item.error, 'error', error));

void main() {
  test('Menu Tugasan mengikut suis pelepasan dan kebenaran', () {
    const released = bool.fromEnvironment('UPP_ONE_TASKS_RELEASE');
    expect(tasksReleaseEnabled, released);
    final item = AppNavigationItem.visibleItems(
        (code) => code == 'tasks.view').single;
    expect(item.destination, AppDestination.tasks);
    expect(item.available, released);
    expect(AppNavigationItem.visibleItems((_) => false), isEmpty);
  });

  test('Butiran tugasan dibaca dan tindakan tidak dikenali diabaikan', () {
    final detail = TaskDetail.fromJson(
        taskDetailJson(actions: ['progress', 'submit', 'future_action']));
    expect(detail.record.status, TaskStatus.inProgress);
    expect(detail.actions, {TaskAction.progress, TaskAction.submit});
    expect(detail.events.single.label, 'Tugasan dicipta');
  });

  test('Data tidak sah ditolak', () {
    for (final bad in [
      {'status': 'unknown'},
      {'progress': 101},
      {'due_date': '2027-02-30'},
      {'id': 'x'},
      {'version': 0},
    ]) {
      expect(() => TaskRecord.fromJson({...taskJson(), ...bad}),
          throwsFormatException);
    }
  });

  test('Penapis menghasilkan parameter pelayan yang betul', () {
    expect(const TaskQuery().toParams(), {
      'p_search': null, 'p_scope': 'open', 'p_status': null,
      'p_priority': null, 'p_overdue_only': false, 'p_limit': 20,
      'p_before_created_at': null, 'p_before_id': null,
    });
    final completed = const TaskQuery(
        search: ' paip ', filter: TaskFilter.completed).toParams();
    expect(completed['p_scope'], 'all');
    expect(completed['p_status'], 'completed');
    expect(completed['p_search'], 'paip');
    expect(const TaskQuery(filter: TaskFilter.overdue)
        .toParams()['p_overdue_only'], isTrue);
  });

  test('Tarikh dan masa menggunakan waktu Malaysia', () {
    expect(taskToday(DateTime.utc(2026, 12, 31, 16)), '2027-01-01');
    expect(taskTimeLabel('2026-12-31T16:05:00+00:00'), '01/01/2027 00:05');
  });

  test('Sesi berubah semasa menunggu: data tidak didedahkan', () async {
    var current = true;
    final repository = TasksRepository.withDependencies(
      identity: identity,
      currentIdentity: () => current ? identity : null,
      isAvailable: () => true,
      runRpc: (name, params) async {
        current = false;
        return taskDetailJson();
      },
    );
    await expectLater(repository.get(taskId), _fails(TaskError.sessionChanged));
  });

  test('Tiada sesi: tiada permintaan dihantar', () async {
    final calls = <String>[];
    final repository = TasksRepository.withDependencies(
      identity: identity,
      currentIdentity: () => null,
      isAvailable: () => true,
      runRpc: (name, params) async {
        calls.add(name);
        return null;
      },
    );
    await expectLater(repository.summary(), _fails(TaskError.sessionChanged));
    expect(calls, isEmpty);
  });

  test('Ralat pelayan dipetakan; simpanan tergantung tidak dianggap gagal',
      () async {
    TasksRepository failing(Object error) => fakeRepository(
        (name, params) async => throw error);
    final task = TaskRecord.fromJson(taskJson());
    await expectLater(
        failing(const PostgrestException(message: 'x', code: '42501'))
            .submit(task, 'Siap'),
        _fails(TaskError.accessDenied));
    await expectLater(
        failing(TimeoutException('x')).submit(task, 'Siap'),
        _fails(TaskError.outcomeUnknown));
    await expectLater(
        failing(TimeoutException('x')).get(taskId),
        _fails(TaskError.requestFailed));
  });

  test('Jawapan untuk rekod lain ditolak', () async {
    const other = '10000000-0000-4000-8000-0000000000ff';
    final repository = fakeRepository((name, params) async =>
        {'status': 'updated', 'id': other, 'version': 3});
    await expectLater(
        repository.cancel(TaskRecord.fromJson(taskJson()), 'Sebab'),
        _fails(TaskError.outcomeUnknown));
  });

  test('Ulangan cipta menghantar kunci dan data yang sama', () async {
    final sent = <Object?>[];
    final repository = fakeRepository((name, params) async {
      sent.add(params);
      return {'status': 'created', 'id': taskId, 'version': 1};
    });
    final draft = TaskDraft(requestId)
      ..title = ' Tajuk '
      ..assigneeUserId = identity.userId
      ..dueDate = '2099-01-01';
    await repository.create(draft);
    await repository.create(draft);
    expect(sent.first, sent.last);
    expect((sent.first! as Map)['p_data'], {
      'title': 'Tajuk', 'description': null,
      'assignee_user_id': identity.userId,
      'priority': 'normal', 'due_date': '2099-01-01',
    });
  });
}
