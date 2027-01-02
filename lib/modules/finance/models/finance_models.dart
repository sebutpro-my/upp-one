// UPP ONE — Fasa 6A. Finance RPC models, forms and display rules.
import '../../correspondence/models/correspondence_models.dart';
import '../../projects/models/project_models.dart';

T _code<T extends ProjectCode>(Object? value, List<T> values) {
  for (final item in values) {
    if (item.code == value) return item;
  }
  throw const FormatException('Unsupported finance code');
}

int _integer(JsonMap json, String key) {
  final value = json[key];
  if (value is! int || value < 0) throw FormatException('Invalid field: $key');
  return value;
}

/// Signed sen. Balances may be negative when a commitment exceeds its budget.
class FinanceMoney {
  FinanceMoney._();

  static BigInt sen(String amount) => amount.startsWith('-')
      ? -ProjectMoney.sen(amount.substring(1)) : ProjectMoney.sen(amount);

  static String display(BigInt sen) => sen.isNegative
      ? '-${ProjectMoney.displaySen(-sen)}' : ProjectMoney.displaySen(sen);

  /// Plain digits for form fields, for example 75000.00.
  static String plain(BigInt sen) =>
      display(sen).replaceAll(RegExp(r'[RM,\s]'), '');

  /// Share of [total] from 0 to 1; zero when there is nothing to compare.
  static double ratio(BigInt part, BigInt total) => total <= BigInt.zero
      ? 0 : (part.toDouble() / total.toDouble()).clamp(0.0, 1.0);

  static String percent(BigInt part, BigInt total) => total <= BigInt.zero
      ? '—' : '${(part.toDouble() * 100 / total.toDouble()).toStringAsFixed(2)}%';
}

BigInt _money(JsonMap json, String key) =>
    FinanceMoney.sen(RpcJson.text(json, key));
BigInt? _optionalMoney(JsonMap json, String key) =>
    json[key] == null ? null : _money(json, key);

enum AllocationKind implements ProjectCode {
  original('original', 'Peruntukan asal'),
  addition('addition', 'Tambahan'),
  reduction('reduction', 'Pengurangan'),
  transfer('transfer', 'Pindah ke vot / sumber lain');

  @override
  final String code;
  @override
  final String label;
  const AllocationKind(this.code, this.label);
}

enum ClaimKind implements ProjectCode {
  interim('interim', 'Interim'),
  completion('completion', 'Siap kerja'),
  finalClaim('final', 'Muktamad');

  @override
  final String code;
  @override
  final String label;
  const ClaimKind(this.code, this.label);
}

enum ClaimStatus implements ProjectCode {
  received('received', 'Tuntutan diterima'),
  checking('checking', 'Semakan dokumen'),
  certifying('certifying', 'Menunggu perakuan'),
  complete('complete', 'Dokumen lengkap'),
  submitted('submitted', 'Dikemukakan untuk bayaran'),
  paid('paid', 'Bayaran selesai'),
  queried('queried', 'Dikuiri'),
  cancelled('cancelled', 'Dibatalkan');

  @override
  final String code;
  @override
  final String label;
  const ClaimStatus(this.code, this.label);
}

enum ClaimAction implements ProjectCode {
  certify('certify', 'Perakukan amaun'),
  check('check', 'Mula semak dokumen'),
  request('request', 'Minta perakuan PIC'),
  complete('complete', 'Sahkan dokumen lengkap'),
  submit('submit', 'Kemukakan untuk bayaran'),
  pay('pay', 'Rekod bayaran'),
  query('query', 'Kuiri'),
  resume('resume', 'Dokumen diterima semula'),
  edit('edit', 'Pinda tuntutan'),
  documents('documents', 'Tanda dokumen'),
  cancel('cancel', 'Batalkan tuntutan');

  @override
  final String code;
  @override
  final String label;
  const ClaimAction(this.code, this.label);
}

enum ClaimDocument implements ProjectCode {
  award('award', 'Surat Setuju Terima / Inden Kerja', true),
  invoice('invoice', 'Invois kontraktor', true),
  certificate('certificate', 'Perakuan bayaran', true),
  progress('progress', 'Laporan atau gambar kemajuan kerja', true),
  completion('completion', 'Perakuan siap kerja (jika berkaitan)', false),
  variation('variation', 'Arahan Perubahan Kerja (jika berkaitan)', false),
  extension('extension', 'Kelulusan Lanjutan Masa (jika berkaitan)', false),
  other('other', 'Dokumen sokongan lain', false);

  @override
  final String code;
  @override
  final String label;
  final bool isRequired;
  const ClaimDocument(this.code, this.label, this.isRequired);
}

enum ClaimView implements ProjectCode {
  open('open', 'Belum selesai'),
  checking('checking', 'Menunggu semakan'),
  certifying('certifying', 'Menunggu perakuan'),
  processing('processing', 'Bayaran sedang diproses'),
  queried('queried', 'Dikuiri'),
  paid('paid', 'Bayaran selesai'),
  all('all', 'Semua tuntutan');

  @override
  final String code;
  @override
  final String label;
  const ClaimView(this.code, this.label);
}

enum CommitmentView implements ProjectCode {
  all('all', 'Semua komitmen'),
  noClaim('no_claim', 'Belum membuat tuntutan'),
  noVote('no_vote', 'Vot belum ditetapkan');

  @override
  final String code;
  @override
  final String label;
  const CommitmentView(this.code, this.label);
}

class FinanceVote {
  final String code;
  final String name;

  FinanceVote._(JsonMap json)
      : code = RpcJson.text(json, 'code'), name = RpcJson.text(json, 'name');

  factory FinanceVote.fromJson(Object? value) =>
      FinanceVote._(RpcJson.object(value));

  String get label => '$code — $name';
}

/// One vote of P73, or one other funding source, within a year.
class FinanceRow {
  final String? allocationId;
  final FundingSource source;
  final String? voteCode;
  final String? voteName;
  final BigInt original;
  final BigInt addition;
  final BigInt reduction;
  final BigInt transfer;
  final BigInt allocation;
  final BigInt committed;
  final BigInt paid;
  final BigInt uncommitted;

  FinanceRow._(JsonMap json)
      : allocationId = RpcJson.optionalUuid(json, 'allocation_id'),
        source = _code(json['source'], FundingSource.values),
        voteCode = RpcJson.optionalText(json, 'vote_code'),
        voteName = RpcJson.optionalText(json, 'vote_name'),
        original = _money(json, 'original'),
        addition = _money(json, 'addition'),
        reduction = _money(json, 'reduction'),
        transfer = _money(json, 'transfer'),
        allocation = _money(json, 'allocation'),
        committed = _money(json, 'committed'),
        paid = _money(json, 'paid'),
        uncommitted = _money(json, 'uncommitted');

  factory FinanceRow.fromJson(Object? value) =>
      FinanceRow._(RpcJson.object(value));

  bool get isVoteMissing => source == FundingSource.p73 && voteCode == null;
  String get title => isVoteMissing ? 'P73 — Vot belum ditetapkan'
      : voteCode == null ? source.label : '$voteCode — $voteName';
}

class FinanceOverview {
  final int year;
  final bool canManage;
  final List<FinanceRow> rows;
  final List<FinanceVote> votes;
  final BigInt allocation;
  final BigInt committed;
  final BigInt paid;
  final BigInt uncommitted;
  final int checking;
  final int certifying;
  final int processing;
  final int queried;
  final int noClaim;

  FinanceOverview._(JsonMap json, JsonMap total, JsonMap attention)
      : year = _integer(json, 'year'),
        canManage = RpcJson.boolean(json, 'can_manage'),
        rows = RpcJson.list(json['rows'], FinanceRow.fromJson),
        votes = RpcJson.list(json['votes'], FinanceVote.fromJson),
        allocation = _money(total, 'allocation'),
        committed = _money(total, 'committed'),
        paid = _money(total, 'paid'),
        uncommitted = _money(total, 'uncommitted'),
        checking = _integer(attention, 'checking'),
        certifying = _integer(attention, 'certifying'),
        processing = _integer(attention, 'processing'),
        queried = _integer(attention, 'queried'),
        noClaim = _integer(attention, 'no_claim');

  factory FinanceOverview.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return FinanceOverview._(json, RpcJson.object(json['total']),
        RpcJson.object(json['attention']));
  }

  Iterable<FinanceRow> get exceeded =>
      rows.where((item) => item.uncommitted.isNegative);
}

class FinanceEntry {
  final String id;
  final String label;
  final bool isOut;
  final BigInt amount;
  final String entryDate;
  final String? reference;
  final String? note;
  final String createdByName;
  final bool isVoid;
  final String? voidReason;

  FinanceEntry._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        label = switch (json['kind']) {
          'original' => 'Peruntukan asal',
          'addition' => 'Tambahan',
          'reduction' => 'Pengurangan',
          'transfer_in' => 'Pindahan masuk',
          'transfer_out' => 'Pindahan keluar',
          _ => throw const FormatException('Invalid entry'),
        },
        isOut = json['kind'] == 'reduction' || json['kind'] == 'transfer_out',
        amount = _money(json, 'amount'),
        entryDate = RpcJson.date(RpcJson.text(json, 'entry_date')),
        reference = RpcJson.optionalText(json, 'reference'),
        note = RpcJson.optionalText(json, 'note'),
        createdByName = RpcJson.text(json, 'created_by_name'),
        isVoid = RpcJson.boolean(json, 'is_void'),
        voidReason = RpcJson.optionalText(json, 'void_reason');

  factory FinanceEntry.fromJson(Object? value) =>
      FinanceEntry._(RpcJson.object(value));
}

class FinanceCommitment {
  final String projectId;
  final String projectNo;
  final String title;
  final String? contractorName;
  final BigInt ceiling;
  final BigInt? contractValue;
  final BigInt committed;
  final BigInt paid;
  final BigInt? balance;
  final List<String> votes;

  FinanceCommitment._(JsonMap json)
      : projectId = RpcJson.uuid(RpcJson.text(json, 'id')),
        projectNo = RpcJson.text(json, 'project_no'),
        title = RpcJson.text(json, 'title'),
        contractorName = RpcJson.optionalText(json, 'contractor_name'),
        ceiling = _money(json, 'ceiling_cost'),
        contractValue = _optionalMoney(json, 'contract_value'),
        committed = _money(json, 'committed'),
        paid = _money(json, 'paid'),
        balance = _optionalMoney(json, 'balance'),
        votes = RpcJson.list(json['votes'], (value) => value is String
            ? value : throw const FormatException('Invalid vote'));

  factory FinanceCommitment.fromJson(Object? value) =>
      FinanceCommitment._(RpcJson.object(value));
}

class FinanceClaim {
  final String id;
  final String projectId;
  final String projectNo;
  final String projectTitle;
  final String? contractorName;
  final String claimNo;
  final ClaimKind kind;
  final String receivedDate;
  final BigInt claimed;
  final BigInt? certified;
  final String? certifiedByName;
  final BigInt paid;
  final ClaimStatus status;
  final String? queryReason;
  final String? orderNo;
  final Set<ClaimDocument> documents;
  final Set<ClaimAction> actions;
  final int version;

  FinanceClaim._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        projectId = RpcJson.uuid(RpcJson.text(json, 'project_id')),
        projectNo = RpcJson.text(json, 'project_no'),
        projectTitle = RpcJson.text(json, 'project_title'),
        contractorName = RpcJson.optionalText(json, 'contractor_name'),
        claimNo = RpcJson.text(json, 'claim_no'),
        kind = _code(json['kind'], ClaimKind.values),
        receivedDate = RpcJson.date(RpcJson.text(json, 'received_date')),
        claimed = _money(json, 'amount_claimed'),
        certified = _optionalMoney(json, 'amount_certified'),
        certifiedByName = RpcJson.optionalText(json, 'certified_by_name'),
        paid = _money(json, 'paid'),
        status = _code(json['status'], ClaimStatus.values),
        queryReason = RpcJson.optionalText(json, 'query_reason'),
        orderNo = RpcJson.optionalText(json, 'order_no'),
        documents = Set<ClaimDocument>.unmodifiable(RpcJson.list(
            json['documents'], (value) => _code(value, ClaimDocument.values))),
        actions = Set<ClaimAction>.unmodifiable(RpcJson.list(
            json['actions'], (value) => _code(value, ClaimAction.values))),
        version = RpcJson.version(json['version']);

  factory FinanceClaim.fromJson(Object? value) =>
      FinanceClaim._(RpcJson.object(value));

  bool get isLackingDocuments => ClaimDocument.values
      .any((item) => item.isRequired && !documents.contains(item));
}

class FinancePayment {
  final String id;
  final String claimId;
  final String voucherNo;
  final String paymentDate;
  final FundingSource source;
  final String? voteCode;
  final BigInt gross;
  final BigInt retention;
  final BigInt lad;
  final BigInt deduction;
  final BigInt net;
  final String? note;
  final bool isVoid;

  FinancePayment._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        claimId = RpcJson.uuid(RpcJson.text(json, 'claim_id')),
        voucherNo = RpcJson.text(json, 'voucher_no'),
        paymentDate = RpcJson.date(RpcJson.text(json, 'payment_date')),
        source = _code(json['source'], FundingSource.values),
        voteCode = RpcJson.optionalText(json, 'vote_code'),
        gross = _money(json, 'gross'),
        retention = _money(json, 'retention'),
        lad = _money(json, 'lad'),
        deduction = _money(json, 'deduction'),
        net = _money(json, 'net'),
        note = RpcJson.optionalText(json, 'note'),
        isVoid = RpcJson.boolean(json, 'is_void');

  factory FinancePayment.fromJson(Object? value) =>
      FinancePayment._(RpcJson.object(value));
}

class VoteAmount {
  final String code;
  final BigInt amount;

  VoteAmount._(JsonMap json)
      : code = RpcJson.text(json, 'code'), amount = _money(json, 'amount');

  factory VoteAmount.fromJson(Object? value) =>
      VoteAmount._(RpcJson.object(value));
}

class FinanceYear {
  final int year;
  final BigInt? projection;
  final BigInt? funding;
  final BigInt? p73;
  final BigInt paid;
  final List<VoteAmount> votes;

  FinanceYear._(JsonMap json)
      : year = _integer(json, 'year'),
        projection = _optionalMoney(json, 'projection'),
        funding = _optionalMoney(json, 'funding'),
        p73 = _optionalMoney(json, 'p73'),
        paid = _money(json, 'paid'),
        votes = RpcJson.list(json['votes'], VoteAmount.fromJson);

  factory FinanceYear.fromJson(Object? value) =>
      FinanceYear._(RpcJson.object(value));

  /// The P73 amount changed after its votes were set.
  bool get hasStaleVotes => votes.isNotEmpty &&
      votes.fold(BigInt.zero, (sum, item) => sum + item.amount) != p73;
}

class ContractVariation {
  final String id;
  final String reference;
  final BigInt amount;
  final String approvedDate;
  final String? note;
  final bool isVoid;
  final String? indentNo;

  ContractVariation._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        reference = RpcJson.text(json, 'reference'),
        amount = _money(json, 'amount'),
        approvedDate = RpcJson.date(RpcJson.text(json, 'approved_date')),
        note = RpcJson.optionalText(json, 'note'),
        isVoid = RpcJson.boolean(json, 'is_void'),
        indentNo = RpcJson.optionalText(json, 'indent_no');

  factory ContractVariation.fromJson(Object? value) =>
      ContractVariation._(RpcJson.object(value));
}

/// A vote of P73, or another funding source, with an amount.
class BucketAmount {
  final FundingSource source;
  final String? voteCode;
  final BigInt amount;

  BucketAmount._(JsonMap json)
      : source = _code(json['source'], FundingSource.values),
        voteCode = RpcJson.optionalText(json, 'vote_code'),
        amount = _money(json, 'amount');

  factory BucketAmount.fromJson(Object? value) =>
      BucketAmount._(RpcJson.object(value));

  String get label => voteCode ??
      (source == FundingSource.p73 ? 'P73 (vot belum ditetapkan)'
          : source.label);
}

class SavingTransfer {
  final String id;
  final bool isOut;
  final BigInt amount;
  final String bucket;
  final String transferDate;
  final String reference;
  final String? note;
  final bool isVoid;
  final String otherNo;
  final String otherTitle;

  SavingTransfer._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        isOut = RpcJson.boolean(json, 'is_out'),
        amount = _money(json, 'amount'),
        bucket = RpcJson.optionalText(json, 'vote_code') ??
            _code(json['source'], FundingSource.values).label,
        transferDate = RpcJson.date(RpcJson.text(json, 'transfer_date')),
        reference = RpcJson.text(json, 'reference'),
        note = RpcJson.optionalText(json, 'note'),
        isVoid = RpcJson.boolean(json, 'is_void'),
        otherNo = RpcJson.text(json, 'other_no'),
        otherTitle = RpcJson.text(json, 'other_title');

  factory SavingTransfer.fromJson(Object? value) =>
      SavingTransfer._(RpcJson.object(value));
}

/// Siling less the current contract. Null amounts: no contract yet.
class ProjectSaving {
  final BigInt? original;
  final BigInt? variation;
  final BigInt received;
  final BigInt given;
  final BigInt? balance;
  final bool canShare;
  final bool canVoid;
  final List<BucketAmount> votes;
  final List<SavingTransfer> transfers;

  ProjectSaving._(JsonMap json)
      : original = _optionalMoney(json, 'original'),
        variation = _optionalMoney(json, 'variation'),
        received = _money(json, 'received'),
        given = _money(json, 'given'),
        balance = _optionalMoney(json, 'balance'),
        canShare = RpcJson.boolean(json, 'can_share'),
        canVoid = RpcJson.boolean(json, 'can_void'),
        votes = RpcJson.list(json['votes'], BucketAmount.fromJson),
        transfers = RpcJson.list(json['transfers'], SavingTransfer.fromJson);

  factory ProjectSaving.fromJson(Object? value) =>
      ProjectSaving._(RpcJson.object(value));
}

class SavingTarget {
  final String projectId;
  final FundingSource source;
  final String? voteCode;
  final String label;

  SavingTarget._(JsonMap json)
      : projectId = RpcJson.uuid(RpcJson.text(json, 'project_id')),
        source = _code(json['source'], FundingSource.values),
        voteCode = RpcJson.optionalText(json, 'vote_code'),
        label = '${json['vote_code'] ?? json['source']} · '
            '${RpcJson.text(json, 'project_no')} · '
            '${RpcJson.text(json, 'title')}';

  factory SavingTarget.fromJson(Object? value) =>
      SavingTarget._(RpcJson.object(value));

  String get key => '$projectId|${source.code}|${voteCode ?? ''}';
}

class SavingRow {
  final String projectId;
  final String projectNo;
  final String title;
  final String? contractorName;
  final BigInt ceiling;
  final BigInt price;
  final BigInt original;
  final BigInt variation;
  final BigInt received;
  final BigInt given;
  final BigInt balance;
  final List<String> votes;

  SavingRow._(JsonMap json)
      : projectId = RpcJson.uuid(RpcJson.text(json, 'id')),
        projectNo = RpcJson.text(json, 'project_no'),
        title = RpcJson.text(json, 'title'),
        contractorName = RpcJson.optionalText(json, 'contractor_name'),
        ceiling = _money(json, 'ceiling'),
        price = _money(json, 'price'),
        original = _money(json, 'original'),
        variation = _money(json, 'variation'),
        received = _money(json, 'received'),
        given = _money(json, 'given'),
        balance = _money(json, 'balance'),
        votes = RpcJson.list(json['votes'], (value) => value is String
            ? value : throw const FormatException('Invalid vote'));

  factory SavingRow.fromJson(Object? value) =>
      SavingRow._(RpcJson.object(value));
}

class SavingPage extends FinancePage<SavingRow> {
  final BigInt ceiling;
  final BigInt price;
  final BigInt variation;
  final BigInt balance;
  final List<BucketAmount> votes;

  SavingPage._(JsonMap json, JsonMap total)
      : ceiling = _money(total, 'ceiling'),
        price = _money(total, 'price'),
        variation = _money(total, 'variation'),
        balance = _money(total, 'balance'),
        votes = RpcJson.list(json['votes'], BucketAmount.fromJson),
        super(RpcJson.list(json['items'], SavingRow.fromJson),
            RpcJson.boolean(json, 'has_more'));

  factory SavingPage.fromJson(Object? value) {
    final json = RpcJson.object(value);
    return SavingPage._(json, RpcJson.object(json['total']));
  }
}

class FinanceEvent {
  final String summary;
  final String? note;
  final String actorName;
  final String createdAt;

  FinanceEvent._(JsonMap json)
      : summary = RpcJson.text(json, 'summary'),
        note = RpcJson.optionalText(json, 'note'),
        actorName = RpcJson.text(json, 'actor_name'),
        createdAt = RpcJson.timestamp(RpcJson.text(json, 'created_at'));

  factory FinanceEvent.fromJson(Object? value) =>
      FinanceEvent._(RpcJson.object(value));
}

class ProjectFinance {
  final String projectId;
  final String projectNo;
  final String title;
  final String? contractorName;
  final int progress;
  final bool isAwarded;
  final BigInt ceiling;
  final BigInt? contractPrice;
  final BigInt? contractValue;
  final BigInt settled;
  final BigInt? balance;
  final BigInt retention;
  final ProjectSaving saving;
  final String? indentNo;
  final String? indentPrintNo;
  final int planVersion;
  final bool canProject;
  final bool canVary;
  final bool canVote;
  final bool canClaim;
  final bool canVoid;
  final List<FinanceVote> votes;
  final String? defaultVote;
  final List<FundingSource> sources;
  final List<FinanceYear> years;
  final List<ContractVariation> variations;
  final List<FinanceClaim> claims;
  final List<FinancePayment> payments;
  final List<FinanceEvent> events;

  ProjectFinance._(JsonMap json)
      : projectId = RpcJson.uuid(RpcJson.text(json, 'id')),
        projectNo = RpcJson.text(json, 'project_no'),
        title = RpcJson.text(json, 'title'),
        contractorName = RpcJson.optionalText(json, 'contractor_name'),
        progress = _integer(json, 'progress'),
        isAwarded = RpcJson.boolean(json, 'is_awarded'),
        ceiling = _money(json, 'ceiling_cost'),
        contractPrice = _optionalMoney(json, 'contract_price'),
        contractValue = _optionalMoney(json, 'contract_value'),
        settled = _money(json, 'settled'),
        balance = _optionalMoney(json, 'balance'),
        retention = _money(json, 'retention'),
        saving = ProjectSaving.fromJson(json['saving']),
        indentNo = RpcJson.optionalText(json, 'indent_no'),
        indentPrintNo = RpcJson.optionalText(json, 'indent_print_no'),
        planVersion = _integer(json, 'plan_version'),
        canProject = RpcJson.boolean(json, 'can_project'),
        canVary = RpcJson.boolean(json, 'can_vary'),
        canVote = RpcJson.boolean(json, 'can_vote'),
        canClaim = RpcJson.boolean(json, 'can_claim'),
        canVoid = RpcJson.boolean(json, 'can_void'),
        votes = RpcJson.list(json['votes'], FinanceVote.fromJson),
        defaultVote = RpcJson.optionalText(json, 'default_vote'),
        sources = RpcJson.list(json['sources'],
            (value) => _code(value, FundingSource.values)),
        years = RpcJson.list(json['years'], FinanceYear.fromJson),
        variations =
            RpcJson.list(json['variations'], ContractVariation.fromJson),
        claims = RpcJson.list(json['claims'], FinanceClaim.fromJson),
        payments = RpcJson.list(json['payments'], FinancePayment.fromJson),
        events = RpcJson.list(json['events'], FinanceEvent.fromJson);

  factory ProjectFinance.fromJson(Object? value) =>
      ProjectFinance._(RpcJson.object(value));

  BigInt get projectionTotal => years.fold(
      BigInt.zero, (sum, item) => sum + (item.projection ?? BigInt.zero));
  BigInt get fundingTotal => years.fold(
      BigInt.zero, (sum, item) => sum + (item.funding ?? BigInt.zero));
  BigInt get paidTotal =>
      years.fold(BigInt.zero, (sum, item) => sum + item.paid);
}

class FinancePage<T> {
  final List<T> items;
  final bool hasMore;
  const FinancePage(this.items, this.hasMore);

  static FinancePage<T> fromJson<T>(
      Object? value, T Function(Object?) parse) {
    final json = RpcJson.object(value);
    return FinancePage(RpcJson.list(json['items'], parse),
        RpcJson.boolean(json, 'has_more'));
  }
}

enum FinanceFormKind {
  allocation, voidAllocation, projection, votes, variation, voidVariation,
  claim, editClaim, certify, query, cancelClaim, payment, voidPayment,
  saving, voidSaving, reference;

  /// Creates are repeated with the same request id when the result is unknown.
  bool get isCreate => this == allocation || this == variation ||
      this == claim || this == payment || this == saving;
}

/// Unsent input. Kept by the signed-in session, so switching to the official
/// payment system and back does not erase a half-filled form.
class FinanceForm {
  final FinanceFormKind kind;
  final String requestId;
  final String? projectId;
  final String? targetId;
  final int version;
  final int year;
  final Map<String, String> values;
  bool outcomeUnknown = false;

  FinanceForm(this.kind, String requestId, {
    this.projectId, this.targetId, this.version = 0, this.year = 0,
    Map<String, String>? values,
  }) : requestId = RpcJson.uuid(requestId), values = values ?? {};

  String? text(String key) {
    final value = values[key]?.trim() ?? '';
    return value.isEmpty ? null : value;
  }

  String? money(String key) => ProjectMoney.normalize(values[key] ?? '');
}

class FinanceForms {
  FinanceForm? current;
}

enum FinanceTab { summary, allocation, commitment, saving, claim, report }

/// Survives access revalidation; cleared when leaving the module or session.
class FinanceModuleNavigation {
  FinanceTab tab = FinanceTab.summary;
  int? year;
  String? openProjectId;
  String search = '';
  ClaimView claimView = ClaimView.open;
  CommitmentView commitmentView = CommitmentView.all;
  final forms = FinanceForms();

  void clear() {
    tab = FinanceTab.summary;
    year = null;
    openProjectId = null;
    search = '';
    claimView = ClaimView.open;
    commitmentView = CommitmentView.all;
    forms.current = null;
  }
}
