// Fasa 6A Kewangan. Offline tests with an RPC double.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:upp_one/core/config/finance_release_config.dart';
import 'package:upp_one/core/models/app_navigation_item.dart';
import 'package:upp_one/core/services/guarded_rpc_client.dart';
import 'package:upp_one/modules/finance/models/finance_models.dart';
import 'package:upp_one/modules/finance/pages/finance_module_page.dart';
import 'package:upp_one/modules/finance/pages/project_finance_section.dart';
import 'package:upp_one/modules/finance/repositories/finance_repository.dart';
import 'package:upp_one/pages/finance_dashboard_page.dart';
import 'package:upp_one/widgets/test_site_banner.dart';

import '../projects/project_fixtures.dart' show identity, projectId, requestId;

const _claimId = '60000000-0000-4000-8000-000000000001';
const _allocationId = '70000000-0000-4000-8000-000000000001';
const _votes = [
  {'code': '73002', 'name': 'Sekolah Agama'},
  {'code': '73008', 'name': 'Masjid-Masjid Johor'},
];

Map<String, Object?> _overview({bool canManage = true}) => {
  'year': 2027, 'can_manage': canManage, 'votes': _votes,
  'rows': [
    {
      'allocation_id': _allocationId, 'source': 'P73', 'vote_code': '73002',
      'vote_name': 'Sekolah Agama', 'original': '12000000.00', 'addition': '0',
      'reduction': '0', 'transfer': '0', 'allocation': '12000000.00',
      'committed': '9000000.00', 'paid': '7000000.00',
      'uncommitted': '3000000.00',
    },
    {
      'allocation_id': null, 'source': 'P73', 'vote_code': null,
      'vote_name': null, 'original': '0', 'addition': '0', 'reduction': '0',
      'transfer': '0', 'allocation': '0', 'committed': '250000.00',
      'paid': '0', 'uncommitted': '-250000.00',
    },
  ],
  'total': {
    'allocation': '12000000.00', 'committed': '9250000.00',
    'paid': '7000000.00', 'uncommitted': '2750000.00',
  },
  'attention': {
    'checking': 5, 'certifying': 1, 'processing': 8, 'queried': 3,
    'no_claim': 12,
  },
};

Map<String, Object?> _claim({
  String status = 'submitted', String? certified = '75000.00',
  List<String> actions = const ['pay', 'documents'],
}) => {
  'id': _claimId, 'project_id': projectId, 'project_no': 'JAINJ/SH/01',
  'project_title': 'Projek rekaan', 'contractor_name': 'Syarikat Rekaan',
  'claim_no': 'IP1', 'kind': 'interim', 'received_date': '2026-12-01',
  'amount_claimed': '80000.00', 'amount_certified': certified,
  'certified_by_name': certified == null ? null : 'PIC Rekaan', 'paid': '0',
  'order_no': null, 'status': status, 'query_reason': null, 'documents': ['award'],
  'actions': actions, 'version': 7,
};

Map<String, Object?> _saving({
  bool canShare = false, String balance = '18000.00',
  List<Object?> transfers = const [],
}) => {
  'original': '30000.00', 'variation': '12000.00', 'received': '0',
  'given': '0', 'balance': balance, 'can_share': canShare,
  'can_void': canShare,
  'votes': [{'source': 'P73', 'vote_code': '73002', 'amount': balance}],
  'transfers': transfers,
};

Map<String, Object?> _project({
  List<Object?>? claims, bool pic = false, bool clerk = false,
  Map<String, Object?>? saving,
}) => {
  'id': projectId, 'title': 'Projek rekaan', 'project_no': 'JAINJ/SH/01',
  'kind': 'continuing', 'contractor_name': 'Syarikat Rekaan', 'progress': 85,
  'is_awarded': true, 'ceiling_cost': '1000000.00',
  'contract_price': '250000.00', 'contract_value': '265000.00',
  'settled': '195000.00', 'balance': '70000.00', 'retention': '0',
  'indent_no': 'IK-01', 'indent_print_no': null,
  'saving': saving ?? _saving(canShare: clerk),
  'plan_version': 2, 'can_project': pic, 'can_vary': pic,
  'can_vote': pic || clerk, 'can_claim': clerk, 'can_void': clerk,
  'votes': _votes, 'default_vote': '73002', 'sources': ['P73'],
  'years': [
    {
      'year': 2026, 'projection': '300000.00', 'funding': '300000.00',
      'p73': '300000.00', 'paid': '195000.00', 'votes': <Object?>[],
    },
    {
      'year': 2027, 'projection': '500000.00', 'funding': null, 'p73': null,
      'paid': '0', 'votes': <Object?>[],
    },
  ],
  'variations': [
    {
      'id': '80000000-0000-4000-8000-000000000001', 'reference': 'APK1',
      'amount': '15000.00', 'approved_date': '2026-11-01', 'note': null, 'indent_no': null,
      'is_void': false,
    },
  ],
  'claims': claims ?? [_claim()],
  'payments': <Object?>[], 'events': <Object?>[],
};

const _saved = {'status': 'created', 'id': projectId, 'version': 1};

FinanceRepository _repository(RpcRunner run) => FinanceRepository(
    GuardedRpcClient.withDependencies(identity: identity,
        currentIdentity: () => identity, isAvailable: () => true, run: run));

Future<void> _show(WidgetTester tester, Widget child,
    {double width = 390}) async {
  tester.view.physicalSize = Size(width, 6000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Widget _section(RpcRunner run, FinanceForms forms) => SingleChildScrollView(
  child: ProjectFinanceSection(projectId: projectId,
      repository: _repository(run), forms: forms, allowsAccess: () => true),
);

Finder _input(String name) => find.descendant(
    of: find.byKey(ValueKey('finance_$name')),
    matching: find.byType(TextFormField));

void main() {
  test('Menu Kewangan mengikut suis pelepasan', () {
    const released = bool.fromEnvironment('UPP_ONE_FINANCE_RELEASE');
    expect(financeReleaseEnabled, released);
    expect(AppNavigationItem.visibleItems(
        (code) => code == 'finance.view').single.available, released);
  });

  test('Amaun negatif dan peratus', () {
    expect(FinanceMoney.display(FinanceMoney.sen('-250000.5')),
        '-RM 250,000.50');
    expect(FinanceMoney.plain(FinanceMoney.sen('75000')), '75000.00');
    expect(FinanceMoney.percent(
        FinanceMoney.sen('195000'), FinanceMoney.sen('265000')), '73.58%');
    expect(FinanceMoney.ratio(BigInt.one, BigInt.zero), 0);
  });

  test('Data kewangan tidak sah ditolak', () {
    expect(ProjectFinance.fromJson(_project()).balance,
        FinanceMoney.sen('70000'));
    expect(() => FinanceClaim.fromJson({..._claim(), 'status': 'x'}),
        throwsFormatException);
    expect(() => FinanceOverview.fromJson({..._overview(), 'total': null}),
        throwsFormatException);
  });

  testWidgets('Ringkasan, amaran vot dan pautan perhatian', (tester) async {
    final calls = <String>[];
    await _show(tester, FinanceModulePage(
      repository: _repository((name, params) async {
        calls.add('$name ${params['p_view'] ?? ''}'.trim());
        return name == 'get_finance_overview' ? _overview()
            : {'items': [_claim()], 'has_more': false};
      }),
      navigation: FinanceModuleNavigation(),
      allowsAccess: () => true,
    ));
    expect(find.text('RM 12,000,000.00'), findsWidgets);
    expect(find.text('Komitmen melebihi peruntukan'), findsOneWidget);
    expect(find.textContaining('lebih RM 250,000.00'), findsOneWidget);
    await tester.tap(find.text('Tuntutan dikuiri'));
    await tester.pumpAndSettle();
    expect(calls, ['get_finance_overview', 'list_finance_claims queried']);
    expect(find.text('Projek rekaan'), findsOneWidget);
  });

  testWidgets('Rekod peruntukan menghantar vot dan amaun tepat',
      (tester) async {
    Object? sent;
    await _show(tester, FinanceModulePage(
      repository: _repository((name, params) async {
        if (name == 'get_finance_overview') return _overview();
        sent = params['p_data'];
        return _saved;
      }),
      navigation: FinanceModuleNavigation()
        ..tab = FinanceTab.allocation
        ..year = 2027,
      allowsAccess: () => true,
    ));
    await tester.tap(find.byKey(const Key('finance_allocation')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('finance_vote_code')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('73008 — Masjid-Masjid Johor').last);
    await tester.pumpAndSettle();
    await tester.enterText(_input('amount'), '8,000,000.50');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent, isA<Map<String, Object?>>()
        .having((item) => item['vote_code'], 'vote', '73008')
        .having((item) => item['amount'], 'amount', '8000000.50')
        .having((item) => item['year'], 'year', 2027)
        .having((item) => item['to_source'], 'to', isNull));
    expect(find.text('Peruntukan disimpan.'), findsOneWidget);
  });

  testWidgets('Ketua Unit melihat tanpa butang rekod', (tester) async {
    await _show(tester, FinanceModulePage(
      repository: _repository((name, params) async =>
          _overview(canManage: false)),
      navigation: FinanceModuleNavigation()..tab = FinanceTab.allocation,
      allowsAccess: () => true,
    ));
    expect(find.byKey(const Key('finance_allocation')), findsNothing);
    expect(find.text('Peruntukan semasa'), findsWidgets);
  });

  testWidgets('Projek sambungan: siling, unjuran tahunan dan amaran beza',
      (tester) async {
    await _show(tester, _section(
        (name, params) async => _project(claims: const []), FinanceForms()));
    expect(find.textContaining('siling: RM 1,000,000.00'), findsOneWidget);
    expect(find.text('Siling peruntukan'), findsOneWidget);
    expect(find.text('500,000.00'), findsOneWidget);
    expect(find.text('800,000.00'), findsOneWidget);
    expect(find.text('Beza: RM 200,000.00.'), findsOneWidget);
    expect(find.text('73.58%'), findsOneWidget);
    for (final key in ['finance_projection', 'finance_variation',
        'finance_claim']) {
      expect(find.byKey(Key(key)), findsNothing);
    }
  });

  testWidgets('PIC mengisi unjuran; tahun kosong tidak dihantar',
      (tester) async {
    Map<String, Object?>? sent;
    await _show(tester, _section((name, params) async {
      if (name == 'get_project_finance') return _project(pic: true);
      sent = params;
      return _saved;
    }, FinanceForms()));
    await tester.tap(find.byKey(const Key('finance_projection')));
    await tester.pumpAndSettle();
    await tester.enterText(_input('y2027'), '700000');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent?['p_expected_version'], 2);
    expect(sent?['p_items'], [
      {'year': 2026, 'amount': '300000.00'},
      {'year': 2027, 'amount': '700000'},
    ]);
  });

  testWidgets('Pecahan vot mesti sama dengan peruntukan P73', (tester) async {
    final sent = <Object?>[];
    await _show(tester, _section((name, params) async {
      if (name == 'get_project_finance') return _project(clerk: true);
      sent.add(params['p_items']);
      return _saved;
    }, FinanceForms()));
    await tester.tap(find.byKey(const ValueKey('finance_votes_2026')));
    await tester.pumpAndSettle();
    await tester.enterText(_input('amount_1'), '299999');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.textContaining('Jumlah pecahan ialah'), findsOneWidget);
    await tester.enterText(_input('amount_1'), '300000');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent, [
      [{'vote_code': '73002', 'amount': '300000'}],
    ]);
  });

  testWidgets('Bayaran: borang kekal selepas skrin dibina semula dan '
      'simpanan tidak pasti diulang dengan kunci sama', (tester) async {
    final keys = <Object?>[];
    final forms = FinanceForms();
    Future<Object?> run(String name, Map<String, Object?> params) async {
      if (name == 'get_project_finance') return _project(clerk: true);
      keys.add([name, params['p_request_id'],
        (params['p_data']! as Map)['gross']]);
      if (keys.length == 1) throw StateError('offline');
      return _saved;
    }

    await _show(tester, _section(run, forms));
    await tester.tap(find.byKey(const ValueKey('finance_pay_$_claimId')));
    await tester.pumpAndSettle();
    await tester.enterText(_input('voucher_no'), 'BV-001');
    // Switching to the official payment system removes the screen.
    await tester.pumpWidget(const SizedBox.shrink());
    await _show(tester, _section(run, forms));
    expect(find.text('BV-001'), findsOneWidget);
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('tidak akan disimpan dua kali'), findsOneWidget);
    await tester.tap(find.text('Sahkan simpanan'));
    await tester.pumpAndSettle();
    expect(keys, hasLength(2));
    expect(keys[0], keys[1]);
    expect((keys[0]! as List)[2], '75000.00');
    expect(forms.current, isNull);
  });

  testWidgets('Potongan melebihi bayaran ditahan; penolakan diterangkan',
      (tester) async {
    var calls = 0;
    await _show(tester, _section((name, params) async {
      if (name == 'get_project_finance') return _project(clerk: true);
      calls++;
      throw const PostgrestException(message: 'x', code: '22023');
    }, FinanceForms()));
    await tester.tap(find.byKey(const ValueKey('finance_pay_$_claimId')));
    await tester.pumpAndSettle();
    await tester.enterText(_input('voucher_no'), 'BV-001');
    await tester.enterText(_input('retention'), '75000.01');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.enterText(_input('retention'), '7500');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.textContaining('tidak melebihi amaun'), findsOneWidget);
  });

  testWidgets('Semakan dokumen menerangkan apa yang belum lengkap',
      (tester) async {
    final sent = <Object?>[];
    await _show(tester, _section((name, params) async {
      if (name == 'get_project_finance') {
        return _project(clerk: true, claims: [
          _claim(status: 'checking', certified: null,
              actions: ['request', 'query', 'documents', 'cancel']),
        ]);
      }
      sent.add([name, params['p_code'] ?? params['p_action']]);
      return _saved;
    }, FinanceForms()));
    expect(find.textContaining('PIC perlu memperakukan amaun dan tanda semua'),
        findsOneWidget);
    await tester.tap(find.text('Semakan dokumen: 1 daripada 8'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invois kontraktor *'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('finance_request_$_claimId')));
    await tester.pumpAndSettle();
    expect(sent, [
      ['set_finance_claim_document', 'invoice'],
      ['advance_finance_claim', 'request'],
    ]);
  });

  testWidgets('Dashboard: data sebenar menggantikan ruang kosong',
      (tester) async {
    const permissions = {'dashboard.view', 'finance.view', 'projects.view',
      'documents.view'};
    await _show(tester, const FinanceDashboardPage(permissions: permissions));
    expect(find.text('Pengurusan Bayaran & EFT'), findsOneWidget);
    await _show(tester, const FinanceDashboardPage(permissions: permissions,
        financeSection: Text('Ringkasan sebenar')));
    expect(find.text('Ringkasan sebenar'), findsOneWidget);
    expect(find.text('Pengurusan Bayaran & EFT'), findsNothing);
  });

  test('Navigasi dikosongkan apabila keluar modul', () {
    final navigation = FinanceModuleNavigation()
      ..openProjectId = projectId
      ..forms.current = FinanceForm(FinanceFormKind.claim, requestId)
      ..clear();
    expect(navigation.openProjectId, isNull);
    expect(navigation.forms.current, isNull);
  });

  testWidgets('Rekod peruntukan dibatalkan dengan sebab; sejarah kekal',
      (tester) async {
    Map<String, Object?>? sent;
    const entryId = '90000000-0000-4000-8000-000000000001';
    Map<String, Object?> entry(String id, bool isVoid) => {
      'id': id, 'kind': 'original', 'amount': '500000.00',
      'entry_date': '2027-01-01', 'reference': null, 'note': null,
      'created_by_name': 'Kewangan Rekaan', 'is_void': isVoid,
      'void_reason': isVoid ? 'Silap amaun' : null,
    };
    await _show(tester, FinanceModulePage(
      repository: _repository((name, params) async {
        if (name == 'get_finance_overview') return _overview();
        if (name == 'get_finance_allocation') {
          return {'entries': [entry(entryId, false),
            entry('90000000-0000-4000-8000-000000000002', true)]};
        }
        sent = {'name': name, ...params};
        return _saved;
      }),
      navigation: FinanceModuleNavigation()..tab = FinanceTab.allocation,
      allowsAccess: () => true,
    ));
    await tester.tap(find.text('Sejarah pindaan').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('DIBATALKAN'), findsOneWidget);
    expect(find.textContaining('Sebab: Silap amaun'), findsOneWidget);
    expect(find.text('Batalkan rekod'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('finance_void_entry_$entryId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent, isNull);
    await tester.enterText(_input('note'), 'Salah vot');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent, {'name': 'void_finance_allocation', 'p_entry_id': entryId,
      'p_note': 'Salah vot'});
    expect(find.text('Rekod peruntukan dibatalkan.'), findsOneWidget);
  });

  test('Hanya alamat staging dianggap laman ujian', () {
    expect(isTestSite(Uri.parse('https://upp-one-staging.pages.dev/')), isTrue);
    expect(isTestSite(Uri.parse('https://a1.upp-one-staging.pages.dev/x')),
        isTrue);
    expect(isTestSite(Uri.parse('https://sebutpro-my.github.io/upp-one/')),
        isFalse);
    expect(isTestSite(Uri.parse('https://sebutpro-my.github.io/?x=staging')),
        isFalse);
  });

  testWidgets('Jalur laman ujian tidak mengubah laman sebenar',
      (tester) async {
    await _show(tester, const TestSiteBanner(
        isVisible: false, child: Text('Kandungan')));
    expect(find.textContaining('LAMAN UJIAN'), findsNothing);
    await _show(tester, const TestSiteBanner(
        isVisible: true, child: Text('Kandungan')), width: 320);
    expect(find.textContaining('LAMAN UJIAN'), findsOneWidget);
    expect(find.text('Kandungan'), findsOneWidget);
  });

  testWidgets('Penjimatan projek dan amaran APK/VO melebihi baki',
      (tester) async {
    await _show(tester, _section(
        (name, params) async => _project(), FinanceForms()));
    expect(find.text('RM 30,000.00'), findsOneWidget);
    expect(find.text('RM 12,000.00'), findsOneWidget);
    expect(find.text('RM 18,000.00'), findsOneWidget);
    expect(find.text('Melebihi siling projek'), findsNothing);
    expect(find.byKey(const Key('finance_saving')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await _show(tester, _section((name, params) async =>
        _project(saving: _saving(balance: '-4000.00')), FinanceForms()));
    expect(find.text('-RM 4,000.00'), findsOneWidget);
    expect(find.text('Melebihi siling projek'), findsOneWidget);
  });

  testWidgets('Guna penjimatan menghantar projek dan vot yang dipilih',
      (tester) async {
    Object? sent;
    const other = '50000000-0000-4000-8000-00000000000b';
    final forms = FinanceForms();
    Future<Object?> run(String name, Map<String, Object?> params) async {
      if (name == 'get_project_finance') return _project(clerk: true);
      if (name == 'list_saving_targets') {
        return [{'project_id': other, 'source': 'P73', 'vote_code': '73002',
          'project_no': 'JAINJ/02', 'title': 'Projek B'}];
      }
      sent = params['p_data'];
      return _saved;
    }

    await _show(tester, _section(run, forms));
    await tester.tap(find.byKey(const Key('finance_saving')));
    await tester.pumpAndSettle();
    await tester.enterText(_input('reference'), 'K1');
    // The form and its project list survive a rebuilt screen.
    await tester.pumpWidget(const SizedBox.shrink());
    await _show(tester, _section(run, forms));
    expect(find.text('K1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('finance_target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('73002 · JAINJ/02 · Projek B').last);
    await tester.pumpAndSettle();
    await tester.enterText(_input('amount'), '10000');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent, isA<Map<String, Object?>>()
        .having((item) => item['to_project_id'], 'project', other)
        .having((item) => item['vote_code'], 'vote', '73002')
        .having((item) => item['amount'], 'amount', '10000')
        .having((item) => item['reference'], 'reference', 'K1'));
  });

  testWidgets('Tab Penjimatan memaparkan jumlah dan setiap projek',
      (tester) async {
    await _show(tester, FinanceModulePage(
      repository: _repository((name, params) async => {
        'has_more': false,
        'total': {'ceiling': '600000.00', 'price': '575000.00',
          'variation': '12000.00', 'balance': '13000.00'},
        'votes': [
          {'source': 'P73', 'vote_code': '73002', 'amount': '13000.00'},
        ],
        'items': [
          {'id': projectId, 'project_no': 'JAINJ/01', 'title': 'Projek A',
            'contractor_name': null, 'ceiling': '300000.00',
            'price': '270000.00', 'original': '30000.00',
            'variation': '12000.00', 'received': '0', 'given': '10000.00',
            'balance': '8000.00', 'votes': ['73002']},
        ],
      }),
      navigation: FinanceModuleNavigation()..tab = FinanceTab.saving,
      allowsAccess: () => true,
    ));
    expect(find.text('RM 25,000.00'), findsOneWidget);
    expect(find.text('Baki di bawah 73002'), findsOneWidget);
    expect(find.text('Projek A'), findsOneWidget);
    expect(find.text('-RM 10,000.00'), findsOneWidget);
    expect(find.text('RM 8,000.00'), findsOneWidget);
  });

  testWidgets('Peruntukan asal berulang diterangkan', (tester) async {
    await _show(tester, FinanceModulePage(
      repository: _repository((name, params) async {
        if (name == 'get_finance_overview') return _overview();
        throw const PostgrestException(message: 'x', code: '23505');
      }),
      navigation: FinanceModuleNavigation()
        ..tab = FinanceTab.allocation
        ..year = 2027
        ..forms.current = FinanceForm(FinanceFormKind.allocation, requestId,
            year: 2027, values: {
              'kind': 'original', 'source': 'P73', 'vote_code': '73002',
              'amount': '500000', 'entry_date': '2026-01-01',
            }),
      allowsAccess: () => true,
    ));
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('sudah ada untuk tahun 2027'), findsOneWidget);
  });

  testWidgets('Kewangan mengisi no. inden dan arahan bayaran',
      (tester) async {
    final sent = <Object?>[];
    await _show(tester, _section((name, params) async {
      if (name == 'get_project_finance') return _project(clerk: true);
      sent.add([params['p_kind'], params['p_id'], params['p_data']]);
      return _saved;
    }, FinanceForms()));
    await tester.tap(find.byKey(const Key('finance_indent')));
    await tester.pumpAndSettle();
    await tester.enterText(_input('indent_print_no'), 'CI-01');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('finance_order_$_claimId')));
    await tester.pumpAndSettle();
    await tester.enterText(_input('order_no'), 'AB-01');
    await tester.tap(find.byKey(const Key('finance_save')));
    await tester.pumpAndSettle();
    expect(sent, [
      ['project', projectId, {'indent_no': 'IK-01', 'indent_print_no': 'CI-01'}],
      ['claim', _claimId, {'order_no': 'AB-01'}],
    ]);
  });
}
