import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_priority_badge.dart';
import '../../../widgets/app_status_badge.dart';
import '../models/task_models.dart';

class TaskBadges extends StatelessWidget {
  final TaskRecord task;

  const TaskBadges({super.key, required this.task});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      AppStatusBadge(
        label: task.status.label,
        compact: true,
        tone: switch (task.status) {
          TaskStatus.assigned => AppStatusBadgeTone.neutral,
          TaskStatus.inProgress => AppStatusBadgeTone.info,
          TaskStatus.submitted => AppStatusBadgeTone.info,
          TaskStatus.returned => AppStatusBadgeTone.warning,
          TaskStatus.completed => AppStatusBadgeTone.success,
          TaskStatus.cancelled => AppStatusBadgeTone.neutral,
        },
      ),
      if (task.isOverdue)
        const AppStatusBadge(
          label: 'Lewat',
          compact: true,
          tone: AppStatusBadgeTone.danger,
        ),
      if (task.priority != TaskPriority.normal)
        AppPriorityBadge(
          label: task.priority.label,
          compact: true,
          priority: task.priority == TaskPriority.critical
              ? AppPriorityLevel.critical : AppPriorityLevel.high,
        ),
    ],
  );
}

class TaskProgressBar extends StatelessWidget {
  final int progress;

  const TaskProgressBar({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Expanded(
          child: LinearProgressIndicator(
            value: progress / 100,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            color: AppColors.primary(isDark),
            backgroundColor: AppColors.secondarySurface(isDark),
            semanticsLabel: 'Kemajuan',
          ),
        ),
        const SizedBox(width: 12),
        Text('$progress%', style: AppTypography.label(isDark)),
      ],
    );
  }
}
