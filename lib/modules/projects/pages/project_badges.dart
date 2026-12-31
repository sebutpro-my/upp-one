import 'package:material_ui/material_ui.dart';

import '../../../widgets/app_status_badge.dart';
import '../models/project_models.dart';

class ProjectBadges extends StatelessWidget {
  final ProjectRecord project;

  const ProjectBadges({super.key, required this.project});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      AppStatusBadge(
        label: project.phase.label,
        compact: true,
        tone: switch (project.phase) {
          ProjectPhase.planning => AppStatusBadgeTone.neutral,
          ProjectPhase.procurement => AppStatusBadgeTone.info,
          ProjectPhase.inProgress => AppStatusBadgeTone.info,
          ProjectPhase.completed => AppStatusBadgeTone.success,
          ProjectPhase.defects => AppStatusBadgeTone.warning,
          ProjectPhase.onHold => AppStatusBadgeTone.warning,
          ProjectPhase.closed => AppStatusBadgeTone.success,
          ProjectPhase.cancelled => AppStatusBadgeTone.neutral,
        },
      ),
      if (project.approval != ProjectApproval.approved)
        AppStatusBadge(
          label: project.approval.label,
          compact: true,
          tone: AppStatusBadgeTone.warning,
        ),
      if (project.isLate)
        const AppStatusBadge(
          label: 'Lewat jadual',
          compact: true,
          tone: AppStatusBadgeTone.danger,
        ),
    ],
  );
}
