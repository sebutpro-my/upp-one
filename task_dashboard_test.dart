// Fasa 4 Tugasan. Dashboard counts with an offline RPC double.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upp_one/modules/tasks/models/task_models.dart';
import 'package:upp_one/modules/tasks/pages/tasks_module_page.dart';
import 'package:upp_one/modules/tasks/repositories/tasks_repository.dart';
import 'package:upp_one/modules/tasks/widgets/task_dashboard_section.dart';
import 'package:upp_one/pages/administration_dashboard_page.dart';
import 'package:upp_one/pages/finance_dashboard_page.dart';
import 'package:upp_one/pages/operational_support_dashboard_page.dart';
import 'package:upp_one/pages/technical_dashboard_page.dart';
import 'package:upp_one/pages/unit_head_dashboard_page.dart';

import 'task_fixtures.dart';

const _summary = {
  'open': 7, 'mine_open': 2, 'overdue': 3, 'submitted': 4, 'completed': 12,
};
const _permissions = {
  'dashboard.view', 'tasks.view', 'accounts.view', 'correspondence.view',
};

void main() {
  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  Widget section(TaskRpcRunner run, {
    ValueChanged<TaskFilter>? onOpen, bool allowed = true,
  }) => TaskDashboardSection(
    title: 'Tugasan Saya',
    repository: fakeRepository(run),
    allowsAccess: () => allowed,
    onOpen: onOpen ?? (_) {},
  );

  testWidgets('Angka pelayan dipaparkan dan kad membuka penapis betul',
      (tester) async {
    final opened = <TaskFilter>[];
    await show(tester, SingleChildScrollView(child: section(
        (name, params) async => _summary, onOpen: opened.add)));
    for (final value in ['7', '3', '4', '12']) {
      expect(find.text(value), findsOneWidget);
    }
    await tester.tap(find.text('Tugasan Lewat'));
    await tester.tap(find.text('Menunggu Pengesahan'));
    expect(opened, [TaskFilter.overdue, TaskFilter.submitted]);
  });

  testWidgets('Kegagalan tidak dipaparkan sebagai sifar dan boleh dicuba semula',
      (tester) async {
    var fail = true;
    await show(tester, SingleChildScrollView(child: section(
        (name, params) async {
      if (fail) throw TimeoutException('offline');
      return _summary;
    })));
    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('0'), findsNothing);
    fail = false;
    await tester.tap(find.byKey(const Key('dashboard_task_refresh')));
    await tester.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
    expect(find.text('—'), findsNothing);
  });

  testWidgets('Tanpa akses tiada permintaan dihantar', (tester) async {
    final calls = <String>[];
    await show(tester, section((name, params) async {
      calls.add(name);
      return _summary;
    }, allowed: false));
    expect(calls, isEmpty);
    expect(find.text('Tugasan Saya'), findsNothing);
  });

  final dashboards = <String, Widget Function(Widget?)>{
    'Ketua Unit': (child) => UnitHeadDashboardPage(
        permissions: _permissions, taskSection: child),
    'Teknikal': (child) => TechnicalDashboardPage(
        permissions: _permissions, taskSection: child),
    'Pentadbiran': (child) => AdministrationDashboardPage(
        permissions: _permissions, taskSection: child),
    'Sokongan': (child) => OperationalSupportDashboardPage(
        permissions: _permissions, taskSection: child),
    'Kewangan': (child) => FinanceDashboardPage(
        permissions: _permissions, taskSection: child),
  };
  for (final entry in dashboards.entries) {
    testWidgets('Dashboard ${entry.key}: satu sumber angka tugasan sahaja',
        (tester) async {
      await show(tester, entry.value(const Text('ANGKA SEBENAR')));
      expect(find.text('ANGKA SEBENAR'), findsOneWidget);
      expect(find.text('Tugasan Aktif'), findsNothing);
      expect(find.text('Tugasan Tertunggak'), findsNothing);
      await show(tester, entry.value(null));
      expect(find.text('ANGKA SEBENAR'), findsNothing);
      expect(find.text('Tugasan Aktif'),
          entry.key == 'Kewangan' ? findsNothing : findsWidgets);
    });
  }

  testWidgets('Modul bermula dengan penapis yang dipilih pada dashboard',
      (tester) async {
    Object? sent;
    await show(tester, TasksModulePage(
      repository: fakeRepository((name, params) async {
        if (name == 'get_task_summary') return _summary;
        sent = params['p_overdue_only'];
        return {'items': <Object?>[], 'has_more': false, 'next_cursor': null};
      }),
      navigation: TaskModuleNavigation()..filter = TaskFilter.overdue,
      allowsAccess: () => true,
      canCreate: false,
    ));
    expect(sent, isTrue);
  });
}
