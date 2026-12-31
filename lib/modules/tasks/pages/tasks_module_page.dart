import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_empty_state.dart';
import '../../../widgets/app_error_state.dart';
import '../../../widgets/app_loading_state.dart';
import '../../../widgets/app_filter_stats.dart';
import '../../../widgets/app_stat_card.dart';
import '../../correspondence/controllers/correspondence_transaction_recovery.dart';
import '../../correspondence/models/correspondence_models.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../models/task_models.dart';
import '../repositories/tasks_repository.dart';
import 'task_badges.dart';
import 'task_detail_page.dart';
import 'task_form_page.dart';

class TasksModulePage extends StatefulWidget {
  final TasksRepository repository;
  final TaskModuleNavigation navigation;
  final bool Function() allowsAccess;
  final bool canCreate;

  const TasksModulePage({
    super.key,
    required this.repository,
    required this.navigation,
    required this.allowsAccess,
    required this.canCreate,
  });

  @override
  State<TasksModulePage> createState() => _TasksModulePageState();
}

class _TasksModulePageState extends State<TasksModulePage> {
  final _search = TextEditingController();
  Timer? _debounce;
  TaskPriority? _priority;
  TaskSummary? _summary;
  List<TaskRecord> _items = const [];
  CorrespondenceCursor? _cursor;
  TaskDetail? _editing;
  TaskDraft? _editDraft;
  bool _loading = false;
  bool _loaded = false;
  bool _loadingMore = false;
  TaskError? _error;
  int _generation = 0;
  final _resultsKey = GlobalKey();

  TaskModuleNavigation get _navigation => widget.navigation;
  TaskFilter get _filter => _navigation.filter;

  @override
  void initState() {
    super.initState();
    if (!widget.canCreate) _navigation.draft = null;
    if (_navigation.openTaskId == null && _navigation.draft == null) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  TaskQuery get _query => TaskQuery(
    search: _search.text, filter: _filter, priority: _priority);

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
      final (page, summary) = await (
        widget.repository.list(_query),
        widget.repository.summary(),
      ).wait;
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _loaded = true;
        _items = page.items;
        _cursor = page.nextCursor;
        _summary = summary;
      });
      if (_navigation.revealResults) {
        _navigation.revealResults = false;
        revealResults(_resultsKey);
      }
    } catch (failure) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _loaded = true;
        _items = const [];
        _cursor = null;
        _error = _errorOf(failure);
      });
    }
  }

  static TaskError _errorOf(Object failure) {
    if (failure is TaskException) return failure.error;
    if (failure is ParallelWaitError) {
      final errors = failure.errors;
      if (errors is (AsyncError?, AsyncError?)) {
        final first = errors.$1?.error ?? errors.$2?.error;
        if (first is TaskException) return first.error;
      }
    }
    return TaskError.requestFailed;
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
    } on TaskException catch (failure) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loadingMore = false;
        _error = failure.error;
      });
    }
  }

  void _searchChanged() {
    _debounce?.cancel();
    // Older responses, including a pending next page, no longer apply.
    _generation++;
    setState(() {
      _loading = true;
      _loadingMore = false;
    });
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) unawaited(_load());
    });
  }

  void _setFilter(TaskFilter filter) {
    setState(() => _navigation.filter = filter);
    unawaited(_load());
  }

  void _openTask(String id) {
    _debounce?.cancel();
    setState(() {
      _generation++;
      _navigation.openTaskId = id;
      _navigation.draft = null;
      _editing = null;
      _editDraft = null;
    });
  }

  void _closeTask() {
    setState(() => _navigation.openTaskId = null);
    unawaited(_load());
  }

  void _startCreate() {
    if (!widget.canCreate || !widget.allowsAccess()) return;
    _debounce?.cancel();
    setState(() {
      _generation++;
      _navigation.draft = TaskDraft(
          CorrespondenceTransactionRecovery.newRequestId());
    });
  }

  void _cancelCreate() {
    setState(() => _navigation.draft = null);
    unawaited(_load());
  }

  void _startEdit(TaskDetail detail) {
    final task = detail.record;
    setState(() {
      _editing = detail;
      _editDraft = TaskDraft(CorrespondenceTransactionRecovery.newRequestId())
        ..title = task.title
        ..description = detail.description ?? ''
        ..assigneeUserId = task.assigneeUserId
        ..priority = task.priority
        ..dueDate = task.dueDate;
    });
  }

  void _stopEdit() => setState(() {
    _editing = null;
    _editDraft = null;
  });

  AppFilterStat _stat(String title, int? value, IconData icon,
      TaskFilter filter, AppStatCardTone tone) => AppFilterStat(
    title: title,
    value: value,
    icon: icon,
    tone: tone,
    selected: _filter == filter,
    onTap: () {
      _navigation.revealResults = true;
      _setFilter(filter);
    },
  );

  Widget _row(bool isDark, TaskRecord task) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AppCard(
      key: ValueKey('task_${task.id}'),
      padding: const EdgeInsets.all(16),
      onTap: () => _openTask(task.id),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(task.title, style: AppTypography.headingSmall(isDark)),
          const SizedBox(height: 4),
          Text(
            '${task.isMine ? 'PIC: Anda' : 'PIC: ${task.assigneeName}'} · '
            'Tarikh akhir ${correspondenceDateDisplay(task.dueDate)}',
            style: AppTypography.bodySmall(isDark)
                .copyWith(color: AppColors.secondaryText(isDark)),
          ),
          const SizedBox(height: 12),
          TaskBadges(task: task),
          const SizedBox(height: 12),
          TaskProgressBar(progress: task.progress),
        ],
      ),
    ),
  );

  List<Widget> _results(bool isDark) {
    final error = _error;
    if (_loading || !_loaded) {
      return const [AppLoadingState(title: 'Memuatkan tugasan', compact: true)];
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
      final unfiltered = _filter == TaskFilter.active && _priority == null &&
          _search.text.trim().isEmpty;
      return [
        AppEmptyState(
          compact: true,
          icon: Icons.assignment_outlined,
          title: unfiltered ? 'Tiada tugasan aktif' : 'Tiada tugasan sepadan',
          message: unfiltered
              ? 'Tugasan baharu akan dipaparkan di sini.'
              : 'Cuba tukar carian atau penapis.',
        ),
      ];
    }
    return [
      for (final task in _items) _row(isDark, task),
      if (error != null) Text(error.message),
      if (_cursor != null)
        AppButton(
          key: const Key('task_load_more'),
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
      return const Center(child: Text('Akses tugasan tidak tersedia.'));
    }
    final editing = _editing;
    final editDraft = _editDraft;
    if (editing != null && editDraft != null) {
      return TaskFormPage(
        key: ValueKey('task_edit_${editing.record.id}'),
        repository: widget.repository,
        draft: editDraft,
        existing: editing,
        allowsAccess: widget.allowsAccess,
        onSaved: _openTask,
        onCancel: _stopEdit,
      );
    }
    final draft = _navigation.draft;
    if (draft != null) {
      return TaskFormPage(
        key: ValueKey('task_create_${draft.requestId}'),
        repository: widget.repository,
        draft: draft,
        allowsAccess: widget.allowsAccess,
        onSaved: _openTask,
        onCancel: _cancelCreate,
      );
    }
    final openTaskId = _navigation.openTaskId;
    if (openTaskId != null) {
      return TaskDetailPage(
        key: ValueKey('task_detail_$openTaskId'),
        taskId: openTaskId,
        repository: widget.repository,
        allowsAccess: widget.allowsAccess,
        onBack: _closeTask,
        onEdit: _startEdit,
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final summary = _summary;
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
            Text('Tugasan', style: AppTypography.headingLarge(isDark)),
            if (widget.canCreate)
              AppButton(
                key: const Key('task_create'),
                label: 'Tugasan baharu',
                icon: Icons.add,
                fullWidth: false,
                onPressed: _startCreate,
              ),
          ],
        ),
        const SizedBox(height: 16),
        AppFilterStats(items: [
          _stat('Aktif', summary?.open, Icons.assignment_outlined,
              TaskFilter.active, AppStatCardTone.info),
          _stat('Lewat', summary?.overdue, Icons.warning_amber,
              TaskFilter.overdue, AppStatCardTone.danger),
          _stat('Menunggu pengesahan', summary?.submitted,
              Icons.hourglass_empty, TaskFilter.submitted,
              AppStatCardTone.warning),
          _stat('Selesai', summary?.completed, Icons.check_circle_outline,
              TaskFilter.completed, AppStatCardTone.success),
        ]),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('task_search'),
                controller: _search,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Cari tajuk atau nama PIC',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => _searchChanged(),
                onSubmitted: (_) => unawaited(_load()),
              ),
              const SizedBox(height: 12),
              AppDropdown<TaskFilter>(
                // The form field keeps its own value; rebuild on card taps.
                key: ValueKey('task_filter_${_filter.name}'),
                label: 'Status',
                initialValue: _filter,
                items: [
                  for (final item in TaskFilter.values)
                    DropdownMenuItem(value: item, child: Text(item.label)),
                ],
                onChanged: (value) {
                  if (value != null) _setFilter(value);
                },
              ),
              const SizedBox(height: 12),
              AppDropdown<String>(
                label: 'Keutamaan',
                initialValue: _priority?.code ?? '',
                items: [
                  const DropdownMenuItem(
                      value: '', child: Text('Semua keutamaan')),
                  for (final item in TaskPriority.values)
                    DropdownMenuItem(value: item.code, child: Text(item.label)),
                ],
                onChanged: (value) {
                  setState(() => _priority = value == null || value.isEmpty
                      ? null : TaskPriority.fromCode(value));
                  unawaited(_load());
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('Senarai: ${_filter.label}',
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
