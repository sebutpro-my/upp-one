import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_error_state.dart';
import '../../../widgets/app_form_section.dart';
import '../../../widgets/app_loading_state.dart';
import '../../../widgets/app_text_field.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../models/task_models.dart';
import '../repositories/tasks_repository.dart';
import 'task_badges.dart';

class TaskDetailPage extends StatefulWidget {
  final String taskId;
  final TasksRepository repository;
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final ValueChanged<TaskDetail> onEdit;

  const TaskDetailPage({
    super.key,
    required this.taskId,
    required this.repository,
    required this.allowsAccess,
    required this.onBack,
    required this.onEdit,
  });

  @override
  State<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends State<TaskDetailPage> {
  final _formKey = GlobalKey<FormState>();
  final _note = TextEditingController();
  TaskDetail? _detail;
  TaskError? _loadError;
  TaskAction? _action;
  List<TaskAssignee>? _assignees;
  String? _assigneeId;
  double _progress = 0;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!widget.allowsAccess()) return;
    setState(() {
      _busy = true;
      _loadError = null;
    });
    try {
      final detail = await widget.repository.get(widget.taskId);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _detail = detail;
        if (!detail.actions.contains(_action)) _action = null;
      });
    } on TaskException catch (failure) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _detail = null;
        _action = null;
        _loadError = failure.error;
      });
    }
  }

  void _open(TaskAction action) {
    final detail = _detail;
    if (_busy || detail == null || !widget.allowsAccess()) return;
    if (action == TaskAction.edit) {
      widget.onEdit(detail);
      return;
    }
    setState(() {
      _action = action;
      _message = null;
      _note.clear();
      _assigneeId = null;
      _progress = detail.record.progress.toDouble();
    });
    if (action == TaskAction.reassign) unawaited(_loadAssignees());
  }

  Future<void> _loadAssignees() async {
    try {
      final items = await widget.repository.assignees();
      if (mounted) setState(() => _assignees = items);
    } on TaskException catch (failure) {
      if (mounted) {
        setState(() {
          _message = failure.error.message;
          _messageIsError = true;
        });
      }
    }
  }

  Future<void> _confirm() async {
    final task = _detail?.record;
    final action = _action;
    if (_busy || task == null || action == null || !widget.allowsAccess() ||
        _formKey.currentState?.validate() != true) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final repository = widget.repository;
    final note = _note.text;
    try {
      final result = await switch (action) {
        TaskAction.progress => repository.progress(task, _progress.round(), note),
        TaskAction.submit => repository.submit(task, note),
        TaskAction.approve => repository.review(task, approve: true, note: note),
        TaskAction.returnTask =>
          repository.review(task, approve: false, note: note),
        TaskAction.reassign => repository.reassign(task, _assigneeId!, note),
        TaskAction.cancel => repository.cancel(task, note),
        TaskAction.note || TaskAction.edit => repository.addNote(task, note),
      };
      if (!mounted) return;
      if (!result.isConflict) {
        _note.clear();
        _action = null;
      }
      _messageIsError = result.isConflict;
      _message = result.isConflict
          ? 'Tugasan ini baru diubah oleh pengguna lain. Butiran terkini '
              'telah dimuatkan; sila semak sebelum mencuba lagi.'
          : 'Tugasan telah dikemas kini.';
      await _load();
    } on TaskException catch (failure) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = failure.error.message;
        _messageIsError = true;
      });
    }
  }

  static String _actionLabel(TaskAction action) => switch (action) {
    TaskAction.progress => 'Kemas kini kemajuan',
    TaskAction.submit => 'Hantar untuk pengesahan',
    TaskAction.approve => 'Sahkan selesai',
    TaskAction.returnTask => 'Kembalikan kepada PIC',
    TaskAction.edit => 'Kemas kini butiran',
    TaskAction.reassign => 'Tukar PIC',
    TaskAction.note => 'Tambah catatan',
    TaskAction.cancel => 'Batalkan tugasan',
  };

  static IconData _actionIcon(TaskAction action) => switch (action) {
    TaskAction.progress => Icons.trending_up,
    TaskAction.submit => Icons.send_outlined,
    TaskAction.approve => Icons.check_circle_outline,
    TaskAction.returnTask => Icons.undo,
    TaskAction.edit => Icons.edit_outlined,
    TaskAction.reassign => Icons.person_outline,
    TaskAction.note => Icons.comment_outlined,
    TaskAction.cancel => Icons.cancel_outlined,
  };

  static bool _noteRequired(TaskAction action) => const {
    TaskAction.submit,
    TaskAction.returnTask,
    TaskAction.cancel,
    TaskAction.note,
  }.contains(action);

  static String _noteLabel(TaskAction action) => switch (action) {
    TaskAction.submit => 'Ringkasan kerja yang disiapkan',
    TaskAction.returnTask => 'Perkara yang perlu dibetulkan',
    TaskAction.cancel => 'Sebab pembatalan',
    _ => 'Catatan',
  };

  Widget _field(bool isDark, String label, String value) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption(isDark)
            .copyWith(color: AppColors.secondaryText(isDark))),
        const SizedBox(height: 2),
        Text(value, style: AppTypography.bodyMedium(isDark)),
      ],
    ),
  );

  Widget _actionPanel(bool isDark, TaskAction action) {
    final options = [
      for (final item in _assignees ?? const <TaskAssignee>[])
        if (item.userId != _detail?.record.assigneeUserId) item,
    ];
    return AppFormSection(
      key: ValueKey('task_panel_${action.name}'),
      title: _actionLabel(action),
      icon: _actionIcon(action),
      description: switch (action) {
        TaskAction.cancel => 'Tugasan yang dibatalkan tidak boleh dibuka semula.',
        TaskAction.approve => 'Tugasan akan ditutup dan tidak boleh diubah lagi.',
        TaskAction.reassign => 'PIC semasa tidak lagi boleh melihat tugasan ini.',
        _ => null,
      },
      children: [
        if (action == TaskAction.progress)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kemajuan: ${_progress.round()}%',
                  style: AppTypography.label(isDark)),
              Slider(
                key: const Key('task_progress_slider'),
                value: _progress,
                max: 100,
                divisions: 20,
                label: '${_progress.round()}%',
                onChanged: _busy
                    ? null : (value) => setState(() => _progress = value),
              ),
            ],
          ),
        if (action == TaskAction.reassign)
          AppDropdown<String>(
            key: ValueKey('task_reassign_${_assignees?.length}'),
            label: 'PIC baharu',
            hint: _assignees == null
                ? 'Memuatkan senarai kakitangan...'
                : options.isEmpty ? 'Tiada kakitangan lain' : 'Pilih PIC',
            isRequired: true,
            enabled: !_busy,
            initialValue: _assigneeId,
            items: [
              for (final item in options)
                DropdownMenuItem(
                  value: item.userId,
                  child: Text('${item.fullName} · ${item.positionLabel}',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _assigneeId = value,
          ),
        AppTextField(
          key: const Key('task_note'),
          label: _noteLabel(action),
          controller: _note,
          isRequired: _noteRequired(action),
          enabled: !_busy,
          maxLines: 4,
          maxLength: 4000,
          keyboardType: TextInputType.multiline,
        ),
        AppButton(
          key: const Key('task_action_confirm'),
          label: _actionLabel(action),
          icon: _actionIcon(action),
          type: action == TaskAction.cancel
              ? AppButtonType.danger : AppButtonType.primary,
          isLoading: _busy,
          onPressed: () => unawaited(_confirm()),
        ),
        AppButton(
          label: 'Tutup',
          type: AppButtonType.secondary,
          onPressed: _busy ? null : () => setState(() => _action = null),
        ),
      ],
    );
  }

  Widget _timeline(bool isDark, TaskDetail detail) => AppFormSection(
    title: 'Sejarah tugasan',
    icon: Icons.history,
    description: detail.eventsTotal > detail.events.length
        ? '${detail.events.length} rekod terkini daripada ${detail.eventsTotal}'
        : null,
    children: [
      for (final event in detail.events)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(event.label, style: AppTypography.label(isDark)),
            const SizedBox(height: 2),
            Text('${event.actorName} · ${taskTimeLabel(event.createdAt)}',
                style: AppTypography.caption(isDark)
                    .copyWith(color: AppColors.secondaryText(isDark))),
            if (event.note != null) ...[
              const SizedBox(height: 4),
              Text(event.note!, style: AppTypography.bodyMedium(isDark)),
            ],
          ],
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Center(child: Text('Akses tugasan tidak tersedia.'));
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final detail = _detail;
    if (detail == null) {
      final error = _loadError;
      if (error == null) {
        return const AppLoadingState(title: 'Memuatkan tugasan');
      }
      return SingleChildScrollView(
        child: AppErrorState(
          type: error == TaskError.notFound
              ? AppErrorType.notFound
              : error == TaskError.accessDenied
                  ? AppErrorType.permission : AppErrorType.general,
          message: error.message,
          onRetry: () => unawaited(_load()),
          onBack: widget.onBack,
        ),
      );
    }
    final task = detail.record;
    final action = _action;
    final closedAt = task.closedAt;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali ke senarai'),
                ),
              ),
              const SizedBox(height: 8),
              if (_message != null) ...[
                AppAlert(
                  title: _messageIsError ? 'Perlu perhatian' : 'Berjaya',
                  message: _message!,
                  type: _messageIsError
                      ? AppAlertType.warning : AppAlertType.success,
                  actionLabel: _messageIsError ? 'Muat semula' : null,
                  onAction: _messageIsError && !_busy
                      ? () => unawaited(_load()) : null,
                ),
                const SizedBox(height: 16),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(task.title, style: AppTypography.headingMedium(isDark)),
                    const SizedBox(height: 12),
                    TaskBadges(task: task),
                    if (detail.description != null)
                      _field(isDark, 'Penerangan', detail.description!),
                    _field(isDark, 'PIC', task.assigneeName),
                    _field(isDark, 'Tarikh akhir',
                        correspondenceDateDisplay(task.dueDate)),
                    _field(isDark, 'Dicipta oleh',
                        '${detail.createdByName} · ${taskTimeLabel(task.createdAt)}'),
                    if (closedAt != null)
                      _field(isDark, 'Ditutup pada', taskTimeLabel(closedAt)),
                    const SizedBox(height: 16),
                    TaskProgressBar(progress: task.progress),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (action != null) ...[
                Form(key: _formKey, child: _actionPanel(isDark, action)),
                const SizedBox(height: 16),
              ] else if (detail.actions.isNotEmpty) ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in TaskAction.values)
                      if (detail.actions.contains(item))
                        AppButton(
                          key: ValueKey('task_action_${item.name}'),
                          label: _actionLabel(item),
                          icon: _actionIcon(item),
                          fullWidth: false,
                          type: const {TaskAction.submit, TaskAction.approve}
                                  .contains(item)
                              ? AppButtonType.primary : AppButtonType.secondary,
                          onPressed: _busy ? null : () => _open(item),
                        ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              _timeline(isDark, detail),
            ],
          ),
        ),
      ),
    );
  }
}
