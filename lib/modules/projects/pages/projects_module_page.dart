import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_empty_state.dart';
import '../../../widgets/app_error_state.dart';
import '../../../widgets/app_filter_stats.dart';
import '../../../widgets/app_loading_state.dart';
import '../../../widgets/app_responsive_grid.dart';
import '../../../widgets/app_stat_card.dart';
import '../../correspondence/controllers/correspondence_transaction_recovery.dart';
import '../../correspondence/models/correspondence_models.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../../finance/repositories/finance_repository.dart';
import '../../tasks/pages/task_badges.dart' show TaskProgressBar;
import '../models/project_models.dart';
import '../repositories/projects_repository.dart';
import '../services/project_photo_service.dart';
import 'project_badges.dart';
import 'project_contract_page.dart';
import 'project_detail_page.dart';
import 'project_form_page.dart';

class ProjectsModulePage extends StatefulWidget {
  final ProjectsRepository repository;
  final ProjectModuleNavigation navigation;
  final bool Function() allowsAccess;
  final ProjectPhotoService photos;

  /// Null when the role or this release has no finance access.
  final FinanceRepository? finance;

  const ProjectsModulePage({
    super.key,
    required this.repository,
    required this.navigation,
    required this.allowsAccess,
    this.photos = const SupabaseProjectPhotoService(),
    this.finance,
  });

  @override
  State<ProjectsModulePage> createState() => _ProjectsModulePageState();
}

class _ProjectsModulePageState extends State<ProjectsModulePage> {
  late final TextEditingController _search;
  Timer? _debounce;
  ProjectSummary? _summary;
  List<ProjectRecord> _items = const [];
  CorrespondenceCursor? _cursor;
  ProjectDetail? _editing;
  ProjectDraft? _editDraft;
  ProjectDetail? _contract;
  bool _loading = true;
  bool _loadingMore = false;
  RpcFailure? _error;
  int _generation = 0;
  int _filterGeneration = 0;
  bool _revealResults = false;
  final _resultsKey = GlobalKey();

  ProjectModuleNavigation get _navigation => widget.navigation;
  ProjectQuery get _query => _navigation.query;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: _query.search);
    if (_navigation.openProjectId == null && _navigation.draft == null) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _debounce?.cancel();
    if (!widget.allowsAccess()) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final summary = await widget.repository.summary();
      if (!mounted || generation != _generation) return;
      final page = await widget.repository.list(_query);
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _items = page.items;
        _cursor = page.nextCursor;
        _summary = summary;
      });
      if (_revealResults) {
        _revealResults = false;
        revealResults(_resultsKey);
      }
    } on RpcException catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _items = const [];
        _cursor = null;
        _summary = null;
        _error = error.failure;
      });
    }
  }

  Future<void> _loadMore() async {
    final cursor = _cursor;
    if (cursor == null || _loadingMore || _loading || !widget.allowsAccess()) {
      return;
    }
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _error = null;
    });
    try {
      final page = await widget.repository.list(_query, cursor: cursor);
      if (!mounted || generation != _generation) return;
      setState(() {
        _loadingMore = false;
        _items = [..._items, ...page.items];
        _cursor = page.nextCursor;
      });
    } on RpcException catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loadingMore = false;
        _error = error.failure;
      });
    }
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    // Older responses, including a pending next page, no longer apply.
    _generation++;
    setState(() {
      _query.search = value;
      _loading = true;
      _loadingMore = false;
    });
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) unawaited(_load());
    });
  }

  void _change(VoidCallback update) {
    setState(update);
    unawaited(_load());
  }

  void _showView(ProjectView view, {ProjectPhase? phase}) {
    _search.clear();
    // New keys make the dropdowns show the values chosen by a card.
    _filterGeneration++;
    _revealResults = true;
    _change(() => _navigation.query = ProjectQuery()
      ..view = view
      ..phase = phase);
  }

  void _openProject(String id) {
    _debounce?.cancel();
    setState(() {
      _generation++;
      _navigation.openProjectId = id;
      _navigation.draft = null;
      _editing = null;
      _editDraft = null;
      _contract = null;
    });
  }

  void _backToList() {
    setState(() {
      _navigation.openProjectId = null;
      _navigation.draft = null;
    });
    unawaited(_load());
  }

  void _startCreate() {
    if (_summary?.canCreate != true || !widget.allowsAccess()) return;
    _debounce?.cancel();
    setState(() {
      _generation++;
      _navigation.draft = ProjectDraft(
          CorrespondenceTransactionRecovery.newRequestId(),
          DateTime.now().toUtc().add(const Duration(hours: 8)).year);
    });
  }

  AppFilterStat _stat(String title, int? value, IconData icon,
      AppStatCardTone tone, ProjectView view, {ProjectPhase? phase}) =>
      AppFilterStat(
        title: title,
        value: value,
        icon: icon,
        tone: tone,
        selected: _query.view == view && _query.phase == phase,
        onTap: () => _showView(view, phase: phase),
      );

  Widget _filter<T>(String label, String allLabel, T? value,
      Map<T, String> options, ValueChanged<T?> onChanged) {
    // Index 0 means no filter, because a dropdown cannot select null again.
    final keys = options.keys.toList();
    return AppDropdown<int>(
      key: ValueKey('project_filter_${label}_$_filterGeneration'),
      label: label,
      initialValue: value == null ? 0 : keys.indexOf(value) + 1,
      items: [
        DropdownMenuItem(value: 0, child: Text(allLabel)),
        for (var i = 0; i < keys.length; i++)
          DropdownMenuItem(value: i + 1, child: Text(options[keys[i]]!)),
      ],
      onChanged: (index) => _change(
          () => onChanged(index == null || index == 0 ? null : keys[index - 1])),
    );
  }

  Widget _row(bool isDark, ProjectRecord project) {
    final secondary = AppTypography.bodySmall(isDark)
        .copyWith(color: AppColors.secondaryText(isDark));
    final endDate = project.endDate;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        key: ValueKey('project_${project.id}'),
        padding: const EdgeInsets.all(16),
        onTap: () => _openProject(project.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [
                project.displayNo,
                if (project.budgetCode != null) 'Kod ${project.budgetCode}',
              ].join(' · '),
              style: secondary,
            ),
            const SizedBox(height: 4),
            Text(project.title, style: AppTypography.headingSmall(isDark)),
            const SizedBox(height: 4),
            Text(
              [
                project.district,
                project.implementer,
                ProjectMoney.display(project.ceilingCost),
              ].join(' · '),
              style: secondary,
            ),
            Text(
              [
                'PIC: ${project.isMine ? 'Anda' : project.picName ?? 'Belum ditetapkan'}',
                if (endDate != null) 'Siap ${correspondenceDateDisplay(endDate)}',
              ].join(' · '),
              style: secondary,
            ),
            const SizedBox(height: 12),
            ProjectBadges(project: project),
            const SizedBox(height: 12),
            TaskProgressBar(progress: project.progress),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(bool isDark) {
    final error = _error;
    if (_loading) {
      return const [AppLoadingState(title: 'Memuatkan projek', compact: true)];
    }
    if (error != null && _items.isEmpty) {
      return [
        AppErrorState(
          compact: true,
          message: error.message,
          onRetry: () => unawaited(_load()),
        ),
      ];
    }
    if (_items.isEmpty) {
      return const [
        AppEmptyState(
          compact: true,
          icon: Icons.work_outline,
          title: 'Tiada projek sepadan',
          message: 'Projek yang didaftarkan akan dipaparkan di sini. '
              'Cuba tukar carian atau penapis.',
        ),
      ];
    }
    return [
      for (final project in _items) _row(isDark, project),
      if (error != null) Text(error.message),
      if (_cursor != null)
        AppButton(
          key: const Key('project_load_more'),
          label: 'Muat lagi',
          type: AppButtonType.secondary,
          isLoading: _loadingMore,
          onPressed: () => unawaited(_loadMore()),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Center(child: Text('Akses projek tidak tersedia.'));
    }
    final openId = _navigation.openProjectId;
    final editing = _editing;
    final editDraft = _editDraft;
    final contract = _contract;
    if (openId != null && editing != null && editDraft != null) {
      return ProjectFormPage(
        key: ValueKey('project_edit_$openId'),
        repository: widget.repository,
        draft: editDraft,
        existing: editing,
        allowsAccess: widget.allowsAccess,
        onSaved: _openProject,
        onCancel: () => _openProject(openId),
      );
    }
    if (openId != null && contract != null) {
      return ProjectContractPage(
        key: ValueKey('project_contract_$openId'),
        repository: widget.repository,
        project: contract,
        allowsAccess: widget.allowsAccess,
        onSaved: () => _openProject(openId),
        onCancel: () => _openProject(openId),
      );
    }
    final draft = _navigation.draft;
    if (draft != null) {
      return ProjectFormPage(
        key: ValueKey('project_create_${draft.requestId}'),
        repository: widget.repository,
        draft: draft,
        allowsAccess: widget.allowsAccess,
        onSaved: _openProject,
        onCancel: _backToList,
      );
    }
    if (openId != null) {
      return ProjectDetailPage(
        key: ValueKey('project_detail_$openId'),
        projectId: openId,
        photos: widget.photos,
        uploads: _navigation.photoUploads,
        finance: widget.finance,
        financeForms: _navigation.financeForms,
        repository: widget.repository,
        allowsAccess: widget.allowsAccess,
        onBack: _backToList,
        onEdit: (detail) => setState(() {
          _editing = detail;
          _editDraft = ProjectDraft.fromDetail(
              CorrespondenceTransactionRecovery.newRequestId(), detail);
        }),
        onContract: (detail) => setState(() => _contract = detail),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final summary = _summary;
    final thisYear = DateTime.now().year;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
        Wrap(
          spacing: 16,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Projek & Kontrak', style: AppTypography.headingLarge(isDark)),
            if (summary?.canCreate == true)
              AppButton(
                key: const Key('project_create'),
                label: 'Daftar projek',
                icon: Icons.add,
                fullWidth: false,
                onPressed: _startCreate,
              ),
          ],
        ),
        const SizedBox(height: 16),
        AppFilterStats(items: [
          _stat('Projek aktif', summary?.active, Icons.work_outline,
              AppStatCardTone.info, ProjectView.active),
          _stat('Projek saya', summary?.mine, Icons.person_outline,
              AppStatCardTone.neutral, ProjectView.mine),
          _stat('Menunggu kelulusan', summary?.pending, Icons.hourglass_empty,
              AppStatCardTone.warning, ProjectView.pending),
          _stat('Dalam pelaksanaan', summary?.inProgress, Icons.construction,
              AppStatCardTone.success, ProjectView.active,
              phase: ProjectPhase.inProgress),
          _stat('Lewat jadual', summary?.overdue, Icons.warning_amber,
              AppStatCardTone.danger, ProjectView.overdue),
        ]),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('project_search'),
                controller: _search,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Cari nama, rujukan, kod, institusi atau kontraktor',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _searchChanged,
                onSubmitted: (_) => unawaited(_load()),
              ),
              const SizedBox(height: 12),
              AppResponsiveGrid(children: [
                AppDropdown<ProjectView>(
                  key: ValueKey('project_view_$_filterGeneration'),
                  label: 'Paparan',
                  initialValue: _query.view,
                  items: [
                    for (final item in ProjectView.values)
                      DropdownMenuItem(value: item, child: Text(item.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) _change(() => _query.view = value);
                  },
                ),
                _filter<int>('Tahun', 'Semua tahun', _query.year, {
                  for (var year = thisYear + 1; year >= 2020; year--)
                    year: '$year',
                }, (value) => _query.year = value),
                _filter<FundingSource>('Sumber peruntukan', 'Semua sumber',
                    _query.source, {
                  for (final item in FundingSource.values) item: item.label,
                }, (value) => _query.source = value),
                _filter<ProjectPhase>('Status', 'Semua status', _query.phase, {
                  for (final item in ProjectPhase.values) item: item.label,
                }, (value) => _query.phase = value),
                _filter<String>('Pelaksana', 'Semua pelaksana',
                    _query.implementer, const {
                  'JAINJ': 'JAINJ', 'JKR': 'JKR', 'other': 'Lain-lain',
                }, (value) => _query.implementer = value),
                _filter<String>('Daerah', 'Semua daerah', _query.district, {
                  for (final item in projectDistricts) item: item,
                }, (value) => _query.district = value),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Senarai: ${_query.view.label}'
          '${_query.phase == null ? '' : ' · ${_query.phase!.label}'}',
          key: _resultsKey,
          style: AppTypography.headingMedium(isDark),
        ),
        const SizedBox(height: 12),
        ..._results(isDark),
        ],
      ),
    );
  }
}
