import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

enum AppStatusBadgeTone {
  neutral,
  info,
  warning,
  success,
  danger,
}

class AppStatusBadge extends StatelessWidget {
  final String label;
  final AppStatusBadgeTone tone;
  final IconData? icon;
  final bool showIcon;
  final bool compact;

  const AppStatusBadge({
    super.key,
    required this.label,
    this.tone = AppStatusBadgeTone.neutral,
    this.icon,
    this.showIcon = true,
    this.compact = false,
  });

  Color _foregroundColor(bool isDark) {
    switch (tone) {
      case AppStatusBadgeTone.neutral:
        return AppColors.secondaryText(isDark);

      case AppStatusBadgeTone.info:
        return AppColors.statusInfo(isDark);

      case AppStatusBadgeTone.warning:
        return AppColors.statusWarning(isDark);

      case AppStatusBadgeTone.success:
        return AppColors.statusSuccess(isDark);

      case AppStatusBadgeTone.danger:
        return AppColors.statusError(isDark);
    }
  }

  IconData _defaultIcon() {
    switch (tone) {
      case AppStatusBadgeTone.neutral:
        return Icons.circle_outlined;

      case AppStatusBadgeTone.info:
        return Icons.schedule;

      case AppStatusBadgeTone.warning:
        return Icons.warning_amber_rounded;

      case AppStatusBadgeTone.success:
        return Icons.check_circle_outline;

      case AppStatusBadgeTone.danger:
        return Icons.error_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final Color foreground =
        _foregroundColor(isDark);

    final Color background =
        foreground.withValues(
      alpha: isDark ? 0.16 : 0.10,
    );

    return Semantics(
      label: 'Status: $label',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: foreground.withValues(
              alpha: isDark ? 0.30 : 0.20,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showIcon) ...[
              Icon(
                icon ?? _defaultIcon(),
                size: compact ? 12 : 14,
                color: foreground,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                softWrap: true,
                style: AppTypography.label(
                  isDark,
                ).copyWith(
                  color: foreground,
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
