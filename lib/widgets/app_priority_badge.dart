import 'package:material_ui/material_ui.dart';

import 'app_status_badge.dart';

enum AppPriorityLevel {
  low,
  medium,
  high,
  critical,
}

class AppPriorityBadge extends StatelessWidget {
  final AppPriorityLevel priority;
  final String? label;
  final bool showIcon;
  final bool compact;

  const AppPriorityBadge({
    super.key,
    required this.priority,
    this.label,
    this.showIcon = true,
    this.compact = false,
  });

  String get _defaultLabel {
    switch (priority) {
      case AppPriorityLevel.low:
        return 'Rendah';

      case AppPriorityLevel.medium:
        return 'Sederhana';

      case AppPriorityLevel.high:
        return 'Tinggi';

      case AppPriorityLevel.critical:
        return 'Kritikal';
    }
  }

  AppStatusBadgeTone get _tone {
    switch (priority) {
      case AppPriorityLevel.low:
        return AppStatusBadgeTone.neutral;

      case AppPriorityLevel.medium:
        return AppStatusBadgeTone.info;

      case AppPriorityLevel.high:
        return AppStatusBadgeTone.warning;

      case AppPriorityLevel.critical:
        return AppStatusBadgeTone.danger;
    }
  }

  IconData get _icon {
    switch (priority) {
      case AppPriorityLevel.low:
        return Icons.arrow_downward;

      case AppPriorityLevel.medium:
        return Icons.remove;

      case AppPriorityLevel.high:
        return Icons.arrow_upward;

      case AppPriorityLevel.critical:
        return Icons.warning_amber_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayLabel = label ?? _defaultLabel;

    return Semantics(
      label: 'Keutamaan: $displayLabel',
      excludeSemantics: true,
      child: AppStatusBadge(
        label: displayLabel,
        tone: _tone,
        icon: _icon,
        showIcon: showIcon,
        compact: compact,
      ),
    );
  }
}
