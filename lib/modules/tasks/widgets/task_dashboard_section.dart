import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_responsive_grid.dart';
import '../../../widgets/app_stat_card.dart';
import '../models/task_models.dart';
import '../repositories/tasks_repository.dart';

/// Live task counts shared by every role dashboard. The server decides which
/// tasks are counted; a card opens the module with the matching filter.
class TaskDashboardSection extends StatefulWidget {
  final String title;
  final TasksRepository repository;
  final bool Function() allowsAccess;
  final ValueChanged<TaskFilter> onOpen;

  const TaskDashboardSection({
    super.key,
    required this.title,
    required this.repository,
    required this.allowsAccess,
    required this.onOpen,
  });

  @override
  State<TaskDashboardSection> createState() => _TaskDashboardSectionState();
}

class _TaskDashboardSectionState extends State<TaskDashboardSection> {
  TaskSummary? _summary;
  TaskError? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_loading || !widget.allowsAccess()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await widget.repository.summary();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _summary = summary;
      });
    } on TaskException catch (failure) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        // Never leave old counts beside a failed refresh.
        _summary = null;
        _error = failure.error;
      });
    }
  }

  Widget _card(String title, int? value, IconData icon, TaskFilter filter,
      AppStatCardTone tone) => AppStatCard(
    key: ValueKey('dashboard_task_${filter.name}'),
    title: title,
    value: value?.toString() ?? '—',
    subtitle: value == null && _loading ? 'Memuatkan...' : null,
    icon: icon,
    tone: tone,
    onTap: () => widget.onOpen(filter),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final summary = _summary;
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(widget.title,
                  style: AppTypography.headingMedium(isDark)),
            ),
            IconButton(
              key: const Key('dashboard_task_refresh'),
              tooltip: 'Muat semula angka tugasan',
              onPressed: _loading ? null : () => unawaited(_load()),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (error != null) ...[
          AppAlert(
            title: 'Angka tugasan tidak dapat dimuatkan',
            message: error.message,
            type: AppAlertType.warning,
          ),
          const SizedBox(height: 12),
        ],
        AppResponsiveGrid(children: [
          _card('Tugasan Aktif', summary?.open, Icons.assignment_outlined,
              TaskFilter.active, AppStatCardTone.info),
          _card('Tugasan Lewat', summary?.overdue, Icons.warning_amber,
              TaskFilter.overdue,
              (summary?.overdue ?? 0) > 0
                  ? AppStatCardTone.danger : AppStatCardTone.neutral),
          _card('Menunggu Pengesahan', summary?.submitted,
              Icons.hourglass_empty, TaskFilter.submitted,
              AppStatCardTone.warning),
          _card('Tugasan Selesai', summary?.completed,
              Icons.check_circle_outline, TaskFilter.completed,
              AppStatCardTone.success),
        ]),
      ],
    );
  }
}
