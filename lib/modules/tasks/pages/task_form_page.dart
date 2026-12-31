import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_form_section.dart';
import '../../../widgets/app_text_field.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../models/task_models.dart';
import '../repositories/tasks_repository.dart';

/// Create a task from [draft], or edit [existing] when it is supplied.
class TaskFormPage extends StatefulWidget {
  final TasksRepository repository;
  final TaskDraft draft;
  final TaskDetail? existing;
  final bool Function() allowsAccess;
  final ValueChanged<String> onSaved;
  final VoidCallback onCancel;

  const TaskFormPage({
    super.key,
    required this.repository,
    required this.draft,
    required this.allowsAccess,
    required this.onSaved,
    required this.onCancel,
    this.existing,
  });

  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  List<TaskAssignee>? _assignees;
  bool _saving = false;
  String? _error;

  TaskDraft get _draft => widget.draft;
  bool get _editing => widget.existing != null;
  bool get _locked => _saving || _draft.outcomeUnknown;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: _draft.title);
    _description = TextEditingController(text: _draft.description);
    if (!_editing) unawaited(_loadAssignees());
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadAssignees() async {
    setState(() => _error = null);
    try {
      final items = await widget.repository.assignees();
      if (!mounted) return;
      setState(() {
        _assignees = items;
        if (!_draft.outcomeUnknown &&
            !items.any((item) => item.userId == _draft.assigneeUserId)) {
          _draft.assigneeUserId = null;
        }
      });
    } on TaskException catch (failure) {
      if (mounted) setState(() => _error = failure.error.message);
    }
  }

  Future<void> _save() async {
    if (_saving || !widget.allowsAccess()) return;
    if (!_draft.outcomeUnknown && _formKey.currentState?.validate() != true) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final existing = widget.existing;
      final result = existing == null
          ? await widget.repository.create(_draft)
          : await widget.repository.update(existing.record, {
              'title': _draft.title.trim(),
              'description': _draft.description.trim().isEmpty
                  ? null : _draft.description.trim(),
              'priority': _draft.priority.code,
              'due_date': _draft.dueDate,
            });
      if (!mounted) return;
      if (result.isConflict) {
        setState(() {
          _saving = false;
          _error = 'Tugasan ini telah diubah oleh pengguna lain. '
              'Tekan Batal dan buka semula butiran terkini.';
        });
        return;
      }
      widget.onSaved(result.id);
    } on TaskException catch (failure) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (!_editing) {
          // Only a definite server rejection resolves an earlier unknown save.
          _draft.outcomeUnknown = failure.error == TaskError.outcomeUnknown ||
              (_draft.outcomeUnknown &&
                  failure.error != TaskError.invalidInput);
        }
        _error = _draft.outcomeUnknown
            ? 'Sambungan terputus semasa menyimpan. Tekan Sahkan simpanan; '
                'tugasan tidak akan dicipta dua kali.'
            : failure.error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final assignees = _assignees;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_editing ? 'Kemas Kini Tugasan' : 'Tugasan Baharu',
                    style: AppTypography.headingLarge(isDark)),
                const SizedBox(height: 16),
                AppFormSection(
                  title: 'Butiran tugasan',
                  icon: Icons.assignment_outlined,
                  children: [
                    AppTextField(
                      key: const Key('task_title'),
                      label: 'Tajuk',
                      controller: _title,
                      isRequired: true,
                      enabled: !_locked,
                      maxLength: 300,
                      onChanged: (value) => _draft.title = value,
                    ),
                    AppTextField(
                      key: const Key('task_description'),
                      label: 'Penerangan',
                      controller: _description,
                      enabled: !_locked,
                      maxLines: 5,
                      maxLength: 4000,
                      keyboardType: TextInputType.multiline,
                      onChanged: (value) => _draft.description = value,
                    ),
                    if (!_editing)
                      AppDropdown<String>(
                        // Rebuild once options arrive so a restored PIC shows.
                        key: ValueKey('task_assignee_${assignees?.length}'),
                        label: 'PIC',
                        hint: assignees == null
                            ? 'Memuatkan senarai kakitangan...'
                            : assignees.isEmpty
                                ? 'Tiada kakitangan layak'
                                : 'Pilih PIC',
                        isRequired: true,
                        enabled: !_locked,
                        initialValue: assignees?.any((item) =>
                                    item.userId == _draft.assigneeUserId) == true
                            ? _draft.assigneeUserId : null,
                        items: [
                          for (final item in assignees ?? const <TaskAssignee>[])
                            DropdownMenuItem(
                              value: item.userId,
                              child: Text(
                                '${item.fullName} · ${item.positionLabel}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => _draft.assigneeUserId = value,
                      ),
                    AppDropdown<TaskPriority>(
                      key: const Key('task_priority'),
                      label: 'Keutamaan',
                      enabled: !_locked,
                      initialValue: _draft.priority,
                      items: [
                        for (final item in TaskPriority.values)
                          DropdownMenuItem(value: item, child: Text(item.label)),
                      ],
                      onChanged: (value) {
                        if (value != null) _draft.priority = value;
                      },
                    ),
                    CorrespondenceCalendarField(
                      value: _draft.dueDate,
                      label: 'Tarikh akhir',
                      requiredField: true,
                      canEdit: () => mounted && !_locked && widget.allowsAccess(),
                      onChanged: (value) =>
                          setState(() => _draft.dueDate = value),
                      validator: (_) {
                        final value = _draft.dueDate;
                        if (value.isEmpty) return 'Tarikh akhir wajib dipilih.';
                        if (value != widget.existing?.record.dueDate &&
                            value.compareTo(taskToday()) < 0) {
                          return 'Tarikh akhir tidak boleh sebelum hari ini.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  AppAlert(
                    title: 'Belum disimpan',
                    message: _error!,
                    type: AppAlertType.error,
                    actionLabel: !_editing && assignees == null
                        ? 'Muat semula senarai PIC' : null,
                    onAction: !_editing && assignees == null
                        ? () => unawaited(_loadAssignees()) : null,
                  ),
                ],
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('task_save'),
                  label: _draft.outcomeUnknown
                      ? 'Sahkan simpanan'
                      : _editing ? 'Simpan perubahan' : 'Cipta tugasan',
                  icon: Icons.save_outlined,
                  isLoading: _saving,
                  onPressed: () => unawaited(_save()),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Batal',
                  type: AppButtonType.secondary,
                  onPressed: _locked ? null : widget.onCancel,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
