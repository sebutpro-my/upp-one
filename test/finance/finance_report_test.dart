// Fasa 6B laporan: kiraan, fail Excel sebenar dan halaman cetakan.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upp_one/modules/finance/models/finance_models.dart';
import 'package:upp_one/modules/finance/reports/finance_report.dart';
import 'package:upp_one/modules/finance/reports/finance_report_section.dart';
import 'package:upp_one/modules/finance/reports/report_html.dart';
import 'package:upp_one/modules/finance/reports/report_xlsx.dart';

Map<String, Object?> _project(String no, {
  String? price = '270000.00', String value = '282000.00',
  String settled = '100000.00', String phase = 'planning',
  List<Object?> claims = const [],
  List<Object?> payments = const [], List<Object?> variations = const [],
}) => {
  'id': no, 'project_no': no, 'title': 'Projek $no <A&B>', 'kind': 'new',
  'phase': phase,
  'contractor_name': 'Syarikat Rekaan', 'source': 'P73', 'vote_code': '73002',
  'buckets': ['73002'], 'start_date': '2027-01-05', 'end_date': '2027-03-01',
  'is_awarded': price != null, 'ceiling': '300000.00', 'funding': '300000.00',
  'price': price, 'value': price == null ? null : value, 'received': '0',
  'given': '0', 'committed': price == null ? '0' : value,
  'paid': price == null ? '0' : settled,
  'settled': price == null ? '0' : settled, 'retention': '0',
  'indent_no': 'IK-$no', 'indent_print_no': null, 'variations': variations,
  'claims': claims, 'payments': payments,
};

FinanceReportData _data() => FinanceReportData.fromJson({
  'generated_at': '2027-01-10T01:00:00+00:00',
  'overview': {
    'year': 2027, 'can_manage': true,
    'votes': [{'code': '73002', 'name': 'Sekolah Agama'}],
    'rows': [
      {'allocation_id': null, 'source': 'P73', 'vote_code': '73002',
        'vote_name': 'Sekolah Agama', 'original': '900000.00',
        'addition': '100000.10', 'reduction': '0', 'transfer': '0',
        'allocation': '1000000.10', 'committed': '282000.00',
        'paid': '100000.00', 'uncommitted': '718000.10'},
    ],
    'total': {'allocation': '1000000.10', 'committed': '282000.00',
      'paid': '100000.00', 'uncommitted': '718000.10'},
    'attention': {'checking': 0, 'certifying': 0, 'processing': 0,
      'queried': 0, 'no_claim': 0},
  },
  'projects': [
    _project('A', variations: [
      {'reference': 'VO1', 'amount': '12000.00', 'indent_no': 'DB1'},
    ], claims: [
      {'claim_no': 'IP1', 'kind': 'interim', 'received_date': '2027-01-06',
        'amount_claimed': '100000.00', 'amount_certified': '100000.00',
        'status': 'paid', 'query_reason': null, 'order_no': 'AB1',
        'paid': '100000.00'},
      {'claim_no': 'IP2', 'kind': 'interim', 'received_date': '2027-01-07',
        'amount_claimed': '50000.00', 'amount_certified': null,
        'status': 'queried', 'query_reason': 'Invois salah',
        'order_no': null, 'paid': '0'},
    ], payments: [
      {'claim_no': 'IP1', 'voucher_no': 'BV1', 'payment_date': '2027-01-08',
        'source': 'P73', 'vote_code': '73002', 'gross': '100000.00',
        'retention': '5000.00', 'lad': '0', 'deduction': '100.05'},
    ]),
    _project('B', price: null),
    _project('C', price: null, phase: 'procurement'),
  ],
});

ReportTable _table(List<ReportTable> tables, String code) =>
    tables.singleWhere((item) => item.code == code);

BigInt _rm(String amount) => FinanceMoney.sen(amount);

void main() {
  final tables = buildFinanceReports(_data(), '2027-01-10');

  test('Laporan kumpulan pertama dan satu helaian bagi setiap vot', () {
    expect(tables.map((item) => item.code), ['LK01', 'LK02', 'LK03', 'LK04',
      'LK05', 'LK07', 'PENJIMATAN', '73002']);
  });

  test('Kiraan baki, peratus, bersih dan penjimatan', () {
    expect(_table(tables, 'LK01').total(7), _rm('1000000.10'));
    expect(_table(tables, 'LK01').total(10), _rm('718000.10'));
    expect(_table(tables, 'LK02').total(8) as double, closeTo(0.1, 1e-6));
    expect(_table(tables, 'LK04').total(11), _rm('94899.95'));
    final unpaid = _table(tables, 'LK05');
    expect(unpaid.rows, hasLength(1));
    expect(unpaid.rows.single.cells[2], 3);
    expect(unpaid.total(8), _rm('50000'));
    expect(_table(tables, 'LK07').total(8), _rm('182000'));
    expect(_table(tables, 'PENJIMATAN').total(10), _rm('18000'));
  });

  test('Helaian vot: APK/VO dikira sekali; projek belum SST tiada baki', () {
    final vote = _table(tables, '73002');
    expect(vote.rows, hasLength(4));
    expect([for (final row in vote.rows) if (!row.isDetail) row.cells[13]],
        ['Dalam pelaksanaan', 'Tanggung', 'Perolehan']);
    expect(vote.rows[1].isDetail, isTrue);
    expect(vote.rows[1].cells[9], 'DB1');
    expect(vote.total(4), _rm('12000'));
    expect(vote.total(5), _rm('18000'));
    expect(vote.cell(vote.rows[2], 5), isNull);
    expect(vote.rows[0].cells[11], 'AB1');
    expect(vote.rows[0].cells[12], 'BV1 (08/01/2027)');
    expect(vote.rows[0].cells[14], contains('Kuiri IP2: Invois salah'));
  });

  test('Nombor tepat dan nama lajur', () {
    expect(senNumber(BigInt.from(5)), '0.05');
    expect(senNumber(-_rm('1234.50')), '-1234.50');
    expect([columnName(0), columnName(25), columnName(26)], ['A', 'Z', 'AA']);
  });

  test('Fail Excel ialah ZIP dan XML yang sah dengan formula', () async {
    final folder = await Directory.systemTemp.createTemp('upp-report');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/report.xlsx');
    await file.writeAsBytes(buildReportWorkbook(tables, 'Ujian'));
    final result = await Process.run('python3', ['-c', '''
import sys, zipfile, xml.etree.ElementTree as E
z = zipfile.ZipFile(sys.argv[1])
assert z.testzip() is None
for n in z.namelist(): E.fromstring(z.read(n))
s = z.read("xl/worksheets/sheet8.xml").decode()
assert "<f>C17-D17-E17</f><v>18000.00</v>" in s, s[:3000]
assert "SUM(F17:F20)" in s and "Projek A &lt;A&amp;B&gt;" in s
print(len(z.namelist()))
''', file.path]);
    expect(result.exitCode, 0, reason: '${result.stderr}');
    expect('${result.stdout}'.trim(), '13');
    final copy = Platform.environment['REPORT_SAMPLE'];
    if (copy != null) await file.copy(copy);
  });

  test('Halaman cetakan menapis HTML dan memaparkan jumlah', () {
    final html = buildReportHtml(tables, 'Ujian');
    expect(html, contains('Projek A &lt;A&amp;B&gt;'));
    expect(html, isNot(contains('<A&B>')));
    expect(html, contains('94,899.95'));
    expect(html, contains('Disemak oleh'));
  });

  testWidgets('Butang Excel dan cetakan; pop-up disekat diterangkan',
      (tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? name;
    Uint8List? bytes;
    final pages = <String>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: SingleChildScrollView(child: FinanceReportSection(
        data: _data(),
        onSave: (file, data) {
          name = file;
          bytes = data;
        },
        onPrint: (html) {
          pages.add(html);
          return false;
        },
      )),
    )));
    await tester.tap(find.byKey(const Key('finance_report_excel')));
    await tester.pumpAndSettle();
    expect(name, startsWith('Laporan-Kewangan-2027-'));
    expect(bytes!.take(2), [0x50, 0x4B]);
    await tester.tap(find.byKey(const ValueKey('finance_report_LK04')));
    await tester.pumpAndSettle();
    expect(pages.single, contains('Senarai bayaran kontraktor'));
    expect(pages.single, isNot(contains('Senarai komitmen projek')));
    expect(find.textContaining('menyekat tetingkap cetakan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
