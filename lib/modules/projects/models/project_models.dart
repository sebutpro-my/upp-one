// UPP ONE — Fasa 5. Project RPC models, drafts and display rules.
import '../../correspondence/models/correspondence_models.dart';
import '../../finance/models/finance_models.dart' show FinanceForms;
import '../controllers/project_photo_uploads.dart';

/// Common shape for server codes that are shown with a Malay label.
abstract interface class ProjectCode {
  String get code;
  String get label;
}

T _code<T extends ProjectCode>(Object? value, List<T> values) {
  for (final item in values) {
    if (item.code == value) return item;
  }
  throw const FormatException('Unsupported project code');
}

enum ProjectPhase implements ProjectCode {
  planning('planning', 'Perancangan'),
  procurement('procurement', 'Perolehan'),
  inProgress('in_progress', 'Dalam pelaksanaan'),
  completed('completed', 'Siap'),
  defects('defects', 'Tempoh kecacatan'),
  onHold('on_hold', 'Ditangguh'),
  closed('closed', 'Ditutup'),
  cancelled('cancelled', 'Dibatalkan');

  @override
  final String code;
  @override
  final String label;
  const ProjectPhase(this.code, this.label);
}

enum ProjectApproval implements ProjectCode {
  pending('pending', 'Menunggu kelulusan'),
  returned('returned', 'Dikembalikan'),
  approved('approved', 'Diluluskan');

  @override
  final String code;
  @override
  final String label;
  const ProjectApproval(this.code, this.label);
}

enum ProjectKind implements ProjectCode {
  newProject('new', 'Baharu'),
  continuing('continuing', 'Sambungan');

  @override
  final String code;
  @override
  final String label;
  const ProjectKind(this.code, this.label);
}

enum ProjectCategory implements ProjectCode {
  project('project', 'Projek'),
  supply('supply', 'Bekalan'),
  various('various', 'Pelbagai');

  @override
  final String code;
  @override
  final String label;
  const ProjectCategory(this.code, this.label);
}

enum FundingSource implements ProjectCode {
  p73('P73', 'P73'),
  mainj('MAINJ', 'MAINJ'),
  pmb('PMB', 'Pejabat Menteri Besar'),
  l171('L171', 'L171'),
  l172('L172', 'L172'),
  lkwa('LKWA', 'LKWA');

  @override
  final String code;
  @override
  final String label;
  const FundingSource(this.code, this.label);
}

enum ProcurementMethod implements ProjectCode {
  direct('direct', 'Pembelian / lantikan terus'),
  ballot('ballot', 'Kerja undi'),
  quotation('quotation', 'Sebut harga'),
  tender('tender', 'Tender'),
  other('other', 'Lain-lain');

  @override
  final String code;
  @override
  final String label;
  const ProcurementMethod(this.code, this.label);
}

enum ProjectAction implements ProjectCode {
  approve('approve', 'Luluskan'),
  returnProject('return', 'Kembalikan untuk pembetulan'),
  progress('progress', 'Kemas kini kemajuan'),
  phase('phase', 'Tukar status'),
  pic('pic', 'Tetapkan PIC'),
  edit('edit', 'Kemas kini butiran'),
  contract('contract', 'Maklumat kontrak'),
  note('note', 'Tambah catatan');

  @override
  final String code;
  @override
  final String label;
  const ProjectAction(this.code, this.label);
}

enum ProjectView implements ProjectCode {
  active('active', 'Projek aktif'),
  mine('mine', 'Projek saya'),
  pending('pending', 'Menunggu kelulusan'),
  overdue('late', 'Lewat jadual'),
  all('all', 'Semua rekod');

  @override
  final String code;
  @override
  final String label;
  const ProjectView(this.code, this.label);
}

const projectDistricts = [
  'Batu Pahat', 'Johor Bahru', 'Kluang', 'Kota Tinggi', 'Kulai', 'Mersing',
  'Muar', 'Pontian', 'Segamat', 'Tangkak', 'Pelbagai', 'Luar Johor',
];

const projectParliaments = [
  'Ayer Hitam', 'Bakri', 'Batu Pahat', 'Iskandar Puteri', 'Johor Bahru',
  'Kluang', 'Kota Tinggi', 'Kulai', 'Labis', 'Ledang', 'Mersing', 'Muar',
  'Pagoh', 'Parit Sulong', 'Pasir Gudang', 'Pengerang', 'Pontian', 'Pulai',
  'Segamat', 'Sekijang', 'Sembrong', 'Simpang Renggam', 'Sri Gading',
  'Tanjung Piai', 'Tebrau', 'Tenggara', 'Pelbagai', 'Luar Johor',
];

/// Money stays text end to end, so sen never pass through a floating number.
class ProjectMoney {
  ProjectMoney._();
  static final _pattern = RegExp(r'^\d{1,12}(\.\d{1,2})?$');

  static String? normalize(String input) {
    final value = input.replaceAll(RegExp(r'[,\s]'), '')
        .replaceFirst(RegExp(r'^RM', caseSensitive: false), '');
    return _pattern.hasMatch(value) ? value : null;
  }

  static BigInt sen(String amount) {
    if (!_pattern.hasMatch(amount)) throw const FormatException('Invalid money');
    final parts = amount.split('.');
    final cents = parts.length == 1 ? '00' : parts[1].padRight(2, '0');
    return BigInt.parse('${parts[0]}$cents');
  }

  static String display(String amount) => displaySen(sen(amount));

  static String displaySen(BigInt sen) {
    final digits = sen.toString().padLeft(3, '0');
    final whole = digits.substring(0, digits.length - 2).replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
    return 'RM $whole.${digits.substring(digits.length - 2)}';
  }
}

int _integer(JsonMap json, String key, {int minimum = 0, int maximum = 2147483647}) {
  final value = json[key];
  if (value is! int || value < minimum || value > maximum) {
    throw FormatException('Invalid field: $key');
  }
  return value;
}

String? _optionalMoney(JsonMap json, String key) {
  final value = RpcJson.optionalText(json, key);
  if (value != null) ProjectMoney.sen(value);
  return value;
}

class ProjectRecord {
  final String id;
  final String referenceNo;
  final String? quotationNo;
  final String title;
  final String? budgetCode;
  final String implementer;
  final String district;
  final ProjectApproval approval;
  final ProjectPhase phase;
  final int progress;
  final String? picUserId;
  final String? picName;
  final bool isMine;
  final bool isLate;
  final String ceilingCost;
  final String? endDate;
  final String createdAt;
  final int version;

  ProjectRecord._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        referenceNo = RpcJson.text(json, 'reference_no'),
        quotationNo = RpcJson.optionalText(json, 'quotation_no'),
        title = RpcJson.text(json, 'title'),
        budgetCode = RpcJson.optionalText(json, 'budget_code'),
        implementer = RpcJson.text(json, 'implementer'),
        district = RpcJson.text(json, 'district'),
        approval = _code(json['approval'], ProjectApproval.values),
        phase = _code(json['phase'], ProjectPhase.values),
        progress = _integer(json, 'progress', maximum: 100),
        picUserId = RpcJson.optionalUuid(json, 'pic_user_id'),
        picName = RpcJson.optionalText(json, 'pic_name'),
        isMine = RpcJson.boolean(json, 'is_mine'),
        isLate = RpcJson.boolean(json, 'is_late'),
        ceilingCost = _optionalMoney(json, 'ceiling_cost') ??
            (throw const FormatException('Missing ceiling')),
        endDate = RpcJson.optionalDate(json, 'end_date'),
        createdAt = RpcJson.timestamp(RpcJson.text(json, 'created_at')),
        version = RpcJson.version(json['version']);

  /// The office quotation number leads; the system number is the fallback.
  String get displayNo => quotationNo ?? referenceNo;

  factory ProjectRecord.fromJson(Object? value) =>
      ProjectRecord._(RpcJson.object(value));
}

class ProjectFunding {
  final int year;
  final FundingSource source;
  final String amount;

  const ProjectFunding(this.year, this.source, this.amount);

  factory ProjectFunding.fromJson(Object? value) {
    final json = RpcJson.object(value);
    final amount = _optionalMoney(json, 'amount');
    if (amount == null) throw const FormatException('Missing amount');
    return ProjectFunding(
        _integer(json, 'year', minimum: 2000, maximum: 2100),
        _code(json['source'], FundingSource.values), amount);
  }

  JsonMap toJson() => {'year': year, 'source': source.code, 'amount': amount};
}

class ProjectEvent {
  final String id;
  final String event;
  final String actorName;
  final ProjectPhase phase;
  final int progress;
  final String? note;
  final String createdAt;

  ProjectEvent._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        event = RpcJson.text(json, 'event'),
        actorName = RpcJson.text(json, 'actor_name'),
        phase = _code(json['phase'], ProjectPhase.values),
        progress = _integer(json, 'progress', maximum: 100),
        note = RpcJson.optionalText(json, 'note'),
        createdAt = RpcJson.timestamp(RpcJson.text(json, 'created_at'));

  factory ProjectEvent.fromJson(Object? value) =>
      ProjectEvent._(RpcJson.object(value));

  String get label => switch (event) {
    'created' => 'Projek didaftarkan',
    'updated' => 'Butiran dikemas kini',
    'contract' => 'Maklumat kontrak dikemas kini',
    'approved' => 'Diluluskan',
    'returned' => 'Dikembalikan untuk pembetulan',
    'pic' => 'PIC ditetapkan',
    'progress' => 'Kemajuan dikemas kini: $progress%',
    'phase' => 'Status: ${phase.label}',
    'note' => 'Catatan',
    'document' => 'Senarai semak dokumen',
    'visit' => 'Pemantauan projek',
    'photo' => 'Gambar lawatan',
    _ => 'Kemas kini',
  };
}

class ProjectDetail {
  final ProjectRecord record;
  final ProjectKind kind;
  final ProjectCategory category;
  final String ownerAgency;
  final String? parliament;
  final String? location;
  final String? scope;
  final ProcurementMethod? procurementMethod;
  final String? contractorName;
  final String? contractPrice;
  final String? awardDate;
  final String? startDate;
  final String? plannedEndDate;
  final String? extendedEndDate;
  final String createdByName;
  final List<ProjectFunding> fundings;
  final Set<ProjectAction> actions;
  final List<ProjectPhase> phaseOptions;
  final List<ProjectEvent> events;
  final int eventsTotal;

  ProjectDetail._(JsonMap json)
      : record = ProjectRecord._(json),
        kind = _code(json['kind'], ProjectKind.values),
        category = _code(json['category'], ProjectCategory.values),
        ownerAgency = RpcJson.text(json, 'owner_agency'),
        parliament = RpcJson.optionalText(json, 'parliament'),
        location = RpcJson.optionalText(json, 'location'),
        scope = RpcJson.optionalText(json, 'scope'),
        procurementMethod = json['procurement_method'] == null
            ? null : _code(json['procurement_method'], ProcurementMethod.values),
        contractorName = RpcJson.optionalText(json, 'contractor_name'),
        contractPrice = _optionalMoney(json, 'contract_price'),
        awardDate = RpcJson.optionalDate(json, 'award_date'),
        startDate = RpcJson.optionalDate(json, 'start_date'),
        plannedEndDate = RpcJson.optionalDate(json, 'planned_end_date'),
        extendedEndDate = RpcJson.optionalDate(json, 'extended_end_date'),
        createdByName = RpcJson.text(json, 'created_by_name'),
        fundings = RpcJson.list(json['fundings'], ProjectFunding.fromJson),
        actions = Set<ProjectAction>.unmodifiable(RpcJson.list(json['actions'],
            (value) => _code(value, ProjectAction.values))),
        phaseOptions = RpcJson.list(json['phase_options'],
            (value) => _code(value, ProjectPhase.values)),
        events = RpcJson.list(json['events'], ProjectEvent.fromJson),
        eventsTotal = _integer(json, 'events_total');

  /// Explains the date behind the "Lewat jadual" label, extension included.
  String? deadlineLabel(String today) {
    final deadline = record.endDate;
    if (deadline == null) return null;
    final source = extendedEndDate == null ? '' : ' selepas EOT';
    final date = '${deadline.substring(8)}/${deadline.substring(5, 7)}/'
        '${deadline.substring(0, 4)}$source';
    if (record.phase != ProjectPhase.inProgress) return date;
    final days = DateTime.parse('${deadline}T00:00:00Z')
        .difference(DateTime.parse('${today}T00:00:00Z')).inDays;
    return '$date · ${days < 0 ? 'lewat ${-days} hari'
        : days == 0 ? 'hari ini' : '$days hari lagi'}';
  }

  factory ProjectDetail.fromJson(Object? value) =>
      ProjectDetail._(RpcJson.object(value));
}

class ProjectSummary {
  final bool canCreate;
  final int active;
  final int mine;
  final int pending;
  final int inProgress;
  final int overdue;

  ProjectSummary._(JsonMap json)
      : canCreate = RpcJson.boolean(json, 'can_create'),
        active = _integer(json, 'active'),
        mine = _integer(json, 'mine'),
        pending = _integer(json, 'pending'),
        inProgress = _integer(json, 'in_progress'),
        overdue = _integer(json, 'late');

  factory ProjectSummary.fromJson(Object? value) =>
      ProjectSummary._(RpcJson.object(value));
}

class ProjectPic {
  final String userId;
  final String fullName;
  final String positionLabel;

  ProjectPic._(JsonMap json)
      : userId = RpcJson.uuid(RpcJson.text(json, 'user_id')),
        fullName = RpcJson.text(json, 'full_name'),
        positionLabel = RpcJson.text(json, 'position_label');

  factory ProjectPic.fromJson(Object? value) =>
      ProjectPic._(RpcJson.object(value));
}

class ProjectQuery {
  String search = '';
  ProjectView view = ProjectView.active;
  int? year;
  FundingSource? source;
  ProjectPhase? phase;
  String? implementer;
  String? district;

  JsonMap toParams({int limit = 20, CorrespondenceCursor? cursor}) => {
    'p_search': search.trim().isEmpty ? null : search.trim(),
    'p_year': year,
    'p_source': source?.code,
    'p_phase': phase?.code,
    'p_implementer': implementer,
    'p_district': district,
    // A closed or cancelled phase can never match "active" records.
    'p_view': view == ProjectView.active &&
            (phase == ProjectPhase.closed || phase == ProjectPhase.cancelled)
        ? ProjectView.all.code : view.code,
    'p_limit': limit,
    'p_before_created_at': cursor?.createdAt,
    'p_before_id': cursor?.id,
  };
}

class FundingDraft {
  int year;
  FundingSource? source;
  String amount;
  FundingDraft({required this.year, this.source, this.amount = ''});
}

/// Unsent form input, held in memory by the managed session only.
class ProjectDraft {
  final String requestId;
  int year;
  String title = '';
  String quotationNo = '';
  String budgetCode = '';
  ProjectKind kind = ProjectKind.newProject;
  ProjectCategory category = ProjectCategory.project;
  String ownerAgency = 'JAINJ';
  String implementer = 'JAINJ';
  String otherImplementer = '';
  String? district;
  String? parliament;
  String location = '';
  String scope = '';
  String ceilingCost = '';
  List<FundingDraft> fundings;

  /// A create request whose result is unknown must be repeated unchanged.
  bool outcomeUnknown = false;

  ProjectDraft(String requestId, this.year)
      : requestId = RpcJson.uuid(requestId),
        fundings = [FundingDraft(year: year)];

  factory ProjectDraft.fromDetail(String requestId, ProjectDetail detail) {
    final record = detail.record;
    final known = record.implementer == 'JAINJ' || record.implementer == 'JKR';
    return ProjectDraft(requestId, 2000)
      ..title = record.title
      ..quotationNo = record.quotationNo ?? ''
      ..budgetCode = record.budgetCode ?? ''
      ..kind = detail.kind
      ..category = detail.category
      ..ownerAgency = detail.ownerAgency
      ..implementer = known ? record.implementer : otherImplementerCode
      ..otherImplementer = known ? '' : record.implementer
      ..district = record.district
      ..parliament = detail.parliament
      ..location = detail.location ?? ''
      ..scope = detail.scope ?? ''
      ..ceilingCost = record.ceilingCost
      ..fundings = [
        for (final item in detail.fundings)
          FundingDraft(year: item.year, source: item.source, amount: item.amount),
      ];
  }

  static const otherImplementerCode = 'other';

  /// Total for display; null while any amount is still incomplete.
  BigInt? get fundingTotal {
    var total = BigInt.zero;
    for (final item in fundings) {
      final amount = ProjectMoney.normalize(item.amount);
      if (amount == null) return null;
      total += ProjectMoney.sen(amount);
    }
    return total;
  }

  bool get hasDuplicateFunding {
    final keys = <String>{};
    return fundings.any((item) => item.source != null &&
        !keys.add('${item.year}-${item.source!.code}'));
  }

  static String? _optional(String value) =>
      value.trim().isEmpty ? null : value.trim();

  JsonMap toPayload() => {
    'title': title.trim(),
    'quotation_no': _optional(quotationNo),
    'budget_code': _optional(budgetCode),
    'kind': kind.code,
    'category': category.code,
    'owner_agency': ownerAgency.trim(),
    'implementer': implementer == otherImplementerCode
        ? otherImplementer.trim() : implementer,
    'district': district,
    'parliament': parliament,
    'location': _optional(location),
    'scope': _optional(scope),
    'ceiling_cost': ProjectMoney.normalize(ceilingCost),
    'fundings': [
      for (final item in fundings)
        {
          'year': item.year,
          'source': item.source?.code,
          'amount': ProjectMoney.normalize(item.amount),
        },
    ],
  };
}

/// Survives access revalidation; cleared when leaving the module or session.
class ProjectModuleNavigation {
  String? openProjectId;
  ProjectDraft? draft;
  ProjectQuery query = ProjectQuery();
  final photoUploads = ProjectPhotoUploads();
  final financeForms = FinanceForms();

  void clear() {
    photoUploads.cancel();
    financeForms.current = null;
    openProjectId = null;
    draft = null;
    query = ProjectQuery();
  }
}

class ProjectMutationResult {
  final String id;
  final int version;
  final bool isConflict;

  ProjectMutationResult._(JsonMap json)
      : id = RpcJson.uuid(RpcJson.text(json, 'id')),
        version = RpcJson.version(json['version']),
        isConflict = switch (json['status']) {
          'conflict' => true,
          'created' || 'updated' || 'unchanged' => false,
          _ => throw const FormatException('Invalid mutation status'),
        };

  factory ProjectMutationResult.fromJson(Object? value) =>
      ProjectMutationResult._(RpcJson.object(value));
}
