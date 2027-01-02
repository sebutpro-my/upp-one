// UPP ONE — Fasa 6B. Report data and tables. Pure Dart: Excel and PDF are
// both produced from the same [ReportTable], so their figures cannot differ.
import '../../correspondence/models/correspondence_models.dart';
import '../../projects/models/project_models.dart';
import '../models/finance_models.dart';

BigInt _money(JsonMap json, String key) =>
    FinanceMoney.sen(RpcJson.text(json, key));
BigInt? _optional(JsonMap json, String key) =>
    json[key] == null ? null : _money(json, key);
String? _text(JsonMap json, String key) => RpcJson.optionalText(json, key);
String _source(Object? code) => FundingSource.values
    .firstWhere((item) => item.code == code,
        orElse: () => throw const FormatException('Invalid source')).label;

class ReportVariation {
  final String reference;
  final BigInt amount;
  final String? indentNo;

  ReportVariation._(JsonMap json)
      : reference = RpcJson.text(json, 'reference'),
        amount = _money(json, 'amount'),
        indentNo = _text(json, 'indent_no');
}

class ReportClaim {
  final String claimNo;
  final String receivedDate;
  final BigInt claimed;
  final BigInt? certified;
  final BigInt paid;
  final ClaimStatus status;
  final String? queryReason;
  final String? orderNo;

  ReportClaim._(JsonMap json)
      : claimNo = RpcJson.text(json, 'claim_no'),
        receivedDate = RpcJson.date(RpcJson.text(json, 'received_date')),
        claimed = _money(json, 'amount_claimed'),
        certified = _optional(json, 'amount_certified'),
        paid = _money(json, 'paid'),
        status = ClaimStatus.values.firstWhere(
            (item) => item.code == json['status'],
            orElse: () => throw const FormatException('Invalid status')),
        queryReason = _text(json, 'query_reason'),
        orderNo = _text(json, 'order_no');
}

class ReportPayment {
  final String claimNo;
  final String voucherNo;
  final String paymentDate;
  final String bucket;
  final BigInt gross;
  final BigInt retention;
  final BigInt lad;
  final BigInt deduction;

  ReportPayment._(JsonMap json)
      : claimNo = RpcJson.text(json, 'claim_no'),
        voucherNo = RpcJson.text(json, 'voucher_no'),
        paymentDate = RpcJson.date(RpcJson.text(json, 'payment_date')),
        bucket = _text(json, 'vote_code') ?? _source(json['source']),
        gross = _money(json, 'gross'),
        retention = _money(json, 'retention'),
        lad = _money(json, 'lad'),
        deduction = _money(json, 'deduction');
}

class ReportProject {
  final String projectNo;
  final String title;
  final bool isContinuing;
  final String phase;
  final String? contractorName;
  final String source;
  final String? voteCode;
  final List<String> buckets;
  final String? startDate;
  final String? endDate;
  final bool isAwarded;
  final BigInt ceiling;
  final BigInt funding;
  final BigInt? price;
  final BigInt? value;
  final BigInt received;
  final BigInt given;
  final BigInt committed;
  final BigInt paid;
  final BigInt settled;
  final BigInt retention;
  final String? indentNo;
  final String? indentPrintNo;
  final List<ReportVariation> variations;
  final List<ReportClaim> claims;
  final List<ReportPayment> payments;

  ReportProject._(JsonMap json)
      : projectNo = RpcJson.text(json, 'project_no'),
        title = RpcJson.text(json, 'title'),
        isContinuing = json['kind'] == 'continuing',
        phase = RpcJson.text(json, 'phase'),
        contractorName = _text(json, 'contractor_name'),
        source = RpcJson.text(json, 'source'),
        voteCode = _text(json, 'vote_code'),
        buckets = RpcJson.list(json['buckets'], (value) => value is String
            ? value : throw const FormatException('Invalid bucket')),
        startDate = _text(json, 'start_date'),
        endDate = _text(json, 'end_date'),
        isAwarded = RpcJson.boolean(json, 'is_awarded'),
        ceiling = _money(json, 'ceiling'),
        funding = _money(json, 'funding'),
        price = _optional(json, 'price'),
        value = _optional(json, 'value'),
        received = _money(json, 'received'),
        given = _money(json, 'given'),
        committed = _money(json, 'committed'),
        paid = _money(json, 'paid'),
        settled = _money(json, 'settled'),
        retention = _money(json, 'retention'),
        indentNo = _text(json, 'indent_no'),
        indentPrintNo = _text(json, 'indent_print_no'),
        variations = RpcJson.list(json['variations'],
            (value) => ReportVariation._(RpcJson.object(value))),
        claims = RpcJson.list(json['claims'],
            (value) => ReportClaim._(RpcJson.object(value))),
        payments = RpcJson.list(json['payments'],
            (value) => ReportPayment._(RpcJson.object(value)));

  BigInt get variation =>
      price == null ? BigInt.zero : value! - price!;
  String get bucketText => buckets.join(', ');
  /// UPP flow: ditanggung (title and budget approved), perolehan, pelaksanaan.
  String get status => !isAwarded
      ? phase == 'procurement' ? 'Perolehan' : 'Tanggung'
      : settled >= value! ? 'Siap bayaran' : 'Dalam pelaksanaan';
}

class FinanceReportData {
  final FinanceOverview overview;
  final List<ReportProject> projects;
  final String generatedAt;

  FinanceReportData._(JsonMap json)
      : overview = FinanceOverview.fromJson(json['overview']),
        projects = RpcJson.list(json['projects'],
            (value) => ReportProject._(RpcJson.object(value))),
        generatedAt = RpcJson.timestamp(RpcJson.text(json, 'generated_at'));

  factory FinanceReportData.fromJson(Object? value) =>
      FinanceReportData._(RpcJson.object(value));
}

enum ReportKind { number, text, date, money, percent }

class ReportColumn {
  final String label;
  final double width;
  final ReportKind kind;

  /// Money computed from other columns, for example {2: 1, 3: -1}.
  final Map<int, int>? terms;

  /// A computed cell stays blank while this column is blank.
  final int? needs;

  /// Percentage: numerator and denominator columns.
  final (int, int)? ratio;

  const ReportColumn(this.label, this.width,
      {this.kind = ReportKind.text, this.terms, this.needs, this.ratio});
  const ReportColumn.money(this.label, {this.terms, this.needs})
      : width = 16, kind = ReportKind.money, ratio = null;
  const ReportColumn.percent(this.label, int part, int whole)
      : width = 11, kind = ReportKind.percent, terms = null, needs = null,
        ratio = (part, whole);

  bool get isComputed => terms != null || ratio != null;
}

class ReportRow {
  /// int, String, BigInt (sen) or null. Computed cells are left null.
  final List<Object?> cells;

  /// A line that explains the row above; never computed.
  final bool isDetail;
  const ReportRow(this.cells, {this.isDetail = false});
}

class ReportTable {
  final String code;
  final String title;
  final List<(String, Object)> facts;
  final List<ReportColumn> columns;
  final List<ReportRow> rows;
  final String? note;

  const ReportTable({
    required this.code, required this.title, required this.columns,
    required this.rows, this.facts = const [], this.note,
  });

  Object? cell(ReportRow row, int index) {
    final column = columns[index];
    if (!column.isComputed) return row.cells[index];
    if (row.isDetail ||
        (column.needs != null && cell(row, column.needs!) == null)) {
      return null;
    }
    if (column.ratio case (final part, final whole)) {
      return _ratio(_sen(cell(row, part)), _sen(cell(row, whole)));
    }
    return column.terms!.entries.fold<BigInt>(BigInt.zero, (sum, term) =>
        sum + _sen(cell(row, term.key)) * BigInt.from(term.value));
  }

  /// Column total: a sum for money, a fresh ratio for percentages.
  Object? total(int index) {
    final column = columns[index];
    if (column.ratio case (final part, final whole)) {
      return _ratio(_sen(total(part)), _sen(total(whole)));
    }
    return column.kind != ReportKind.money ? null : rows.fold<BigInt>(
        BigInt.zero, (sum, row) => sum + _sen(cell(row, index)));
  }

  static BigInt _sen(Object? value) => value is BigInt ? value : BigInt.zero;
  static double _ratio(BigInt part, BigInt whole) =>
      whole <= BigInt.zero ? 0 : part.toDouble() / whole.toDouble();
}

const reportDepartment = 'Jabatan Agama Islam Negeri Johor';
const reportUnit = 'Unit Pembangunan & Penyelenggaraan';

const _no = ReportColumn('Bil', 6, kind: ReportKind.number);

String reportDate(String? value) => value == null || value.length != 10 ? ''
    : '${value.substring(8)}/${value.substring(5, 7)}/${value.substring(0, 4)}';

String _rowName(FinanceRow row) => row.isVoteMissing
    ? 'Vot belum ditetapkan' : row.voteName ?? row.source.label;

/// The first report group: LK01–LK05, LK07, savings and one page per vote.
List<ReportTable> buildFinanceReports(FinanceReportData data, String today) {
  final year = data.overview.year;
  final rows = data.overview.rows;
  final awarded =
      data.projects.where((item) => item.isAwarded).toList();
  final claims = [
    for (final project in data.projects)
      for (final claim in project.claims)
        if (claim.status != ClaimStatus.paid) (project, claim),
  ]..sort((a, b) => a.$2.receivedDate.compareTo(b.$2.receivedDate));
  final payments = [
    for (final project in data.projects)
      for (final payment in project.payments) (project, payment),
  ]..sort((a, b) => a.$2.paymentDate.compareTo(b.$2.paymentDate));

  return [
    ReportTable(
      code: 'LK01',
      title: 'Ringkasan kedudukan peruntukan $year',
      columns: const [
        _no,
        ReportColumn('Vot / sumber', 12),
        ReportColumn('Keterangan', 42),
        ReportColumn.money('Peruntukan asal (RM)'),
        ReportColumn.money('Tambahan (RM)'),
        ReportColumn.money('Pengurangan (RM)'),
        ReportColumn.money('Pindahan bersih (RM)'),
        ReportColumn.money('Peruntukan semasa (RM)',
            terms: {3: 1, 4: 1, 5: -1, 6: 1}),
        ReportColumn.money('Komitmen (RM)'),
        ReportColumn.money('Dibayar (RM)'),
        ReportColumn.money('Belum komited (RM)', terms: {7: 1, 8: -1}),
      ],
      rows: [
        for (final (index, row) in rows.indexed)
          ReportRow([index + 1, row.voteCode ?? row.source.label, _rowName(row),
            row.original, row.addition, row.reduction, row.transfer, null,
            row.committed, row.paid, null]),
      ],
    ),
    ReportTable(
      code: 'LK02',
      title: 'Prestasi perbelanjaan mengikut vot $year',
      columns: const [
        _no,
        ReportColumn('Vot / sumber', 12),
        ReportColumn('Keterangan', 42),
        ReportColumn.money('Peruntukan (RM)'),
        ReportColumn.money('Komitmen (RM)'),
        ReportColumn.money('Dibayar (RM)'),
        ReportColumn.money('Belum dibelanjakan (RM)', terms: {3: 1, 5: -1}),
        ReportColumn.percent('% komitmen', 4, 3),
        ReportColumn.percent('% dibayar', 5, 3),
      ],
      rows: [
        for (final (index, row) in rows.indexed)
          ReportRow([index + 1, row.voteCode ?? row.source.label, _rowName(row),
            row.allocation, row.committed, row.paid, null, null, null]),
      ],
    ),
    ReportTable(
      code: 'LK03',
      title: 'Senarai komitmen projek $year',
      columns: const [
        _no,
        ReportColumn('No. projek', 20),
        ReportColumn('Nama projek', 45),
        ReportColumn('Vot / sumber', 14),
        ReportColumn('Kontraktor', 28),
        ReportColumn.money('Nilai kontrak semasa (RM)'),
        ReportColumn.money('Komitmen tahun ini (RM)'),
        ReportColumn.money('Dibayar tahun ini (RM)'),
        ReportColumn.money('Komitmen belum dibayar (RM)',
            terms: {6: 1, 7: -1}),
      ],
      rows: [
        for (final (index, item) in data.projects
            .where((item) => item.committed > BigInt.zero).indexed)
          ReportRow([index + 1, item.projectNo, item.title, item.bucketText,
            item.contractorName, item.value, item.committed, item.paid, null]),
      ],
    ),
    ReportTable(
      code: 'LK04',
      title: 'Senarai bayaran kontraktor $year',
      columns: const [
        _no,
        ReportColumn('Tarikh bayaran', 13, kind: ReportKind.date),
        ReportColumn('No. baucar', 20),
        ReportColumn('Nama projek', 42),
        ReportColumn('Kontraktor', 26),
        ReportColumn('Vot / sumber', 13),
        ReportColumn('Tuntutan', 12),
        ReportColumn.money('Nilai kerja (RM)'),
        ReportColumn.money('Wang tahanan (RM)'),
        ReportColumn.money('LAD (RM)'),
        ReportColumn.money('Potongan lain (RM)'),
        ReportColumn.money('Bersih (RM)',
            terms: {7: 1, 8: -1, 9: -1, 10: -1}),
      ],
      rows: [
        for (final (index, (project, item)) in payments.indexed)
          ReportRow([index + 1, item.paymentDate, item.voucherNo, project.title,
            project.contractorName, item.bucket, item.claimNo, item.gross,
            item.retention, item.lad, item.deduction, null]),
      ],
    ),
    ReportTable(
      code: 'LK05',
      title: 'Senarai tuntutan belum dibayar setakat ${reportDate(today)}',
      note: 'Belum dibayar dikira daripada amaun diperakukan; jika belum '
          'diperakukan, amaun dituntut digunakan.',
      columns: const [
        _no,
        ReportColumn('Tarikh terima', 13, kind: ReportKind.date),
        ReportColumn('Hari', 7, kind: ReportKind.number),
        ReportColumn('Nama projek', 42),
        ReportColumn('Kontraktor', 26),
        ReportColumn('Tuntutan', 12),
        ReportColumn.money('Dituntut (RM)'),
        ReportColumn.money('Diperakukan (RM)'),
        ReportColumn.money('Belum dibayar (RM)'),
        ReportColumn('Status', 24),
        ReportColumn('Catatan', 30),
      ],
      rows: [
        for (final (index, (project, item)) in claims.indexed)
          ReportRow([index + 1, item.receivedDate,
            DateTime.parse('${today}T00:00:00Z').difference(
                DateTime.parse('${item.receivedDate}T00:00:00Z')).inDays,
            project.title, project.contractorName, item.claimNo, item.claimed,
            item.certified, (item.certified ?? item.claimed) - item.paid,
            item.status.label,
            item.status == ClaimStatus.queried ? item.queryReason : null]),
      ],
    ),
    ReportTable(
      code: 'LK07',
      title: 'Baki kontrak belum dibayar setakat ${reportDate(today)}',
      columns: const [
        _no,
        ReportColumn('No. projek', 20),
        ReportColumn('Nama projek', 42),
        ReportColumn('Kontraktor', 26),
        ReportColumn.money('Harga kontrak (RM)'),
        ReportColumn.money('APK/VO (RM)'),
        ReportColumn.money('Nilai semasa (RM)', terms: {4: 1, 5: 1}),
        ReportColumn.money('Dibayar terkumpul (RM)'),
        ReportColumn.money('Baki kontrak (RM)', terms: {6: 1, 7: -1}),
        ReportColumn.money('Termasuk wang tahanan (RM)'),
      ],
      rows: [
        for (final (index, item) in awarded
            .where((item) => item.value! > item.settled).indexed)
          ReportRow([index + 1, item.projectNo, item.title, item.contractorName,
            item.price, item.variation, null, item.settled, null,
            item.retention]),
      ],
    ),
    ReportTable(
      code: 'PENJIMATAN',
      title: 'Penjimatan projek $year',
      columns: const [
        _no,
        ReportColumn('No. projek', 20),
        ReportColumn('Nama projek', 42),
        ReportColumn('Vot / sumber', 14),
        ReportColumn.money('Siling (RM)'),
        ReportColumn.money('Harga kontrak (RM)'),
        ReportColumn.money('Penjimatan asal (RM)', terms: {4: 1, 5: -1}),
        ReportColumn.money('APK/VO (RM)'),
        ReportColumn.money('Diterima (RM)'),
        ReportColumn.money('Digunakan projek lain (RM)'),
        ReportColumn.money('Baki penjimatan (RM)',
            terms: {6: 1, 7: -1, 8: 1, 9: -1}),
      ],
      rows: [
        for (final (index, item) in awarded.indexed)
          ReportRow([index + 1, item.projectNo, item.title, item.bucketText,
            item.ceiling, item.price, null, item.variation, item.received,
            item.given, null]),
      ],
    ),
    for (final row in rows) _votePage(data, row),
  ];
}

/// The register used by the finance clerk today, one page per vote.
ReportTable _votePage(FinanceReportData data, FinanceRow row) {
  final projects = data.projects.where((item) =>
      item.source == row.source.code && item.voteCode == row.voteCode).toList();
  int count(String status) =>
      projects.where((item) => item.status == status).length;
  final code = row.isVoteMissing ? 'P73 TIADA VOT'
      : row.voteCode ?? row.source.code;
  return ReportTable(
    code: code,
    title: '$code — ${_rowName(row)} (${data.overview.year})',
    note: 'Baki = siling − harga kontrak − APK/VO. Penjimatan yang dipindahkan '
        'antara projek dipaparkan dalam laporan PENJIMATAN.',
    facts: [
      ('Peruntukan asal (RM)', row.original),
      ('Tambahan, pengurangan dan pindahan (RM)',
          row.addition - row.reduction + row.transfer),
      ('Peruntukan keseluruhan (RM)', row.allocation),
      ('Komitmen (RM)', row.committed),
      ('Dibayar (RM)', row.paid),
      ('Belum komited (RM)', row.uncommitted),
      ('Bilangan kerja', projects.length),
      ('Tanggung', count('Tanggung')),
      ('Perolehan', count('Perolehan')),
      ('Dalam pelaksanaan', count('Dalam pelaksanaan')),
      ('Siap bayaran', count('Siap bayaran')),
    ],
    columns: const [
      _no,
      ReportColumn('Nama projek', 48),
      ReportColumn.money('Siling peruntukan (RM)'),
      ReportColumn.money('Harga kontrak (RM)'),
      ReportColumn.money('Kerja tambahan APK/VO (RM)'),
      ReportColumn.money('Baki (RM)',
          terms: {2: 1, 3: -1, 4: -1}, needs: 3),
      ReportColumn.money('Jumlah kerja (RM)', terms: {3: 1, 4: 1}, needs: 3),
      ReportColumn('Nama kontraktor', 26),
      ReportColumn('Tarikh mula dan siap', 23),
      ReportColumn('Inden', 18),
      ReportColumn('Cetak inden', 16),
      ReportColumn('Terimaan arahan bayaran', 20),
      ReportColumn('Baucar bayaran', 24),
      ReportColumn('Status', 18),
      ReportColumn('Catatan', 30),
    ],
    rows: [
      for (final (index, item) in projects.indexed) ...[
        ReportRow([index + 1, item.title, item.ceiling, item.price,
          item.price == null ? null : item.variation, null, null,
          item.contractorName,
          [reportDate(item.startDate), reportDate(item.endDate)]
              .where((date) => date.isNotEmpty).join(' - '),
          item.indentNo, item.indentPrintNo,
          item.claims.map((claim) => claim.orderNo).nonNulls.join('\n'),
          item.payments.map((payment) => '${payment.voucherNo} '
              '(${reportDate(payment.paymentDate)})').join('\n'),
          item.status,
          [
            if (item.isContinuing) 'Sambungan. Peruntukan '
                '${data.overview.year}: ${FinanceMoney.display(item.funding)}',
            if (item.buckets.length > 1) 'Beberapa vot: ${item.bucketText}',
            for (final claim in item.claims)
              if (claim.status == ClaimStatus.queried)
                'Kuiri ${claim.claimNo}: ${claim.queryReason}',
          ].join('\n')]),
        for (final extra in item.variations)
          ReportRow([null, 'APK/VO ${extra.reference}: '
              '${FinanceMoney.display(extra.amount)}', null, null, null, null,
            null, null, null, extra.indentNo, null, null, null, null, null],
            isDetail: true),
      ],
    ],
  );
}
