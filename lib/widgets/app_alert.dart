import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

enum AppAlertType {
  info,
  success,
  warning,
  error,
}

class AppAlert extends StatelessWidget {
  final String title;
  final String message;
  final AppAlertType type;
  final IconData? icon;
  final bool showIcon;
  final VoidCallback? onDismiss;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AppAlert({
    super.key,
    required this.title,
    required this.message,
    this.type = AppAlertType.info,
    this.icon,
    this.showIcon = true,
    this.onDismiss,
    this.actionLabel,
    this.onAction,
  });

  Color _foregroundColor(bool isDark) {
    switch (type) {
      case AppAlertType.info:
        return AppColors.statusInfo(isDark);

      case AppAlertType.success:
        return AppColors.statusSuccess(isDark);

      case AppAlertType.warning:
        return AppColors.statusWarning(isDark);

      case AppAlertType.error:
        return AppColors.statusError(isDark);
    }
  }

  IconData _defaultIcon() {
    switch (type) {
      case AppAlertType.info:
        return Icons.info_outline;

      case AppAlertType.success:
        return Icons.check_circle_outline;

      case AppAlertType.warning:
        return Icons.warning_amber_rounded;

      case AppAlertType.error:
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

    final bool hasAction =
        actionLabel != null &&
        actionLabel!.trim().isNotEmpty &&
        onAction != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: foreground.withValues(
          alpha: isDark ? 0.12 : 0.07,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: foreground.withValues(
            alpha: isDark ? 0.35 : 0.25,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          if (showIcon) ...[
            Icon(
              icon ?? _defaultIcon(),
              size: 24,
              color: foreground,
            ),
            const SizedBox(width: 12),
          ],

          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.bodyMedium(
                    isDark,
                  ).copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  message,
                  style: AppTypography.bodyMedium(
                    isDark,
                  ).copyWith(
                    color: AppColors.primaryText(
                      isDark,
                    ),
                  ),
                ),

                if (hasAction) ...[
                  const SizedBox(height: 8),

                  TextButton(
                    onPressed: onAction,
                    style: TextButton.styleFrom(
                      foregroundColor: foreground,
                      padding:
                          const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    child: Text(
                      actionLabel!,
                      style: AppTypography.button(
                        isDark,
                      ).copyWith(
                        color: foreground,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (onDismiss != null) ...[
            const SizedBox(width: 4),

            IconButton(
              onPressed: onDismiss,
              tooltip: 'Tutup makluman',
              icon: Icon(
                Icons.close,
                size: 20,
                color: AppColors.secondaryText(
                  isDark,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
