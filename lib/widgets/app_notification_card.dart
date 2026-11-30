import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

enum AppNotificationType {
  general,
  letter,
  project,
  task,
  approval,
  warning,
  emergency,
  success,
}

class AppNotificationCard extends StatelessWidget {
  final String title;
  final String message;
  final String timeLabel;
  final AppNotificationType type;
  final bool isRead;
  final IconData? icon;
  final VoidCallback? onTap;
  final VoidCallback? onMarkAsRead;

  const AppNotificationCard({
    super.key,
    required this.title,
    required this.message,
    required this.timeLabel,
    this.type = AppNotificationType.general,
    this.isRead = false,
    this.icon,
    this.onTap,
    this.onMarkAsRead,
  });

  Color _notificationColor(bool isDark) {
    switch (type) {
      case AppNotificationType.general:
        return AppColors.primary(isDark);

      case AppNotificationType.letter:
      case AppNotificationType.project:
      case AppNotificationType.task:
        return AppColors.statusInfo(isDark);

      case AppNotificationType.approval:
      case AppNotificationType.success:
        return AppColors.statusSuccess(isDark);

      case AppNotificationType.warning:
        return AppColors.statusWarning(isDark);

      case AppNotificationType.emergency:
        return AppColors.statusError(isDark);
    }
  }

  IconData _defaultIcon() {
    switch (type) {
      case AppNotificationType.general:
        return Icons.notifications_outlined;

      case AppNotificationType.letter:
        return Icons.mail_outline;

      case AppNotificationType.project:
        return Icons.folder_outlined;

      case AppNotificationType.task:
        return Icons.assignment_outlined;

      case AppNotificationType.approval:
        return Icons.fact_check_outlined;

      case AppNotificationType.warning:
        return Icons.warning_amber_rounded;

      case AppNotificationType.emergency:
        return Icons.error_outline;

      case AppNotificationType.success:
        return Icons.check_circle_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final Color notificationColor =
        _notificationColor(isDark);

    final Color backgroundColor = isRead
        ? AppColors.surface(isDark)
        : AppColors.secondarySurface(isDark);

    final Color unreadColor = isDark
        ? AppColors.primary(isDark)
        : AppColors.statusInfo(isDark);

    final borderRadius = BorderRadius.circular(16);

    return Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: borderRadius,
        side: BorderSide(
          color: AppColors.border(isDark),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color:
                      notificationColor.withValues(
                    alpha: isDark ? 0.18 : 0.10,
                  ),
                  borderRadius:
                      BorderRadius.circular(12),
                ),
                child: Icon(
                  icon ?? _defaultIcon(),
                  size: 22,
                  color: notificationColor,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style:
                          AppTypography.bodyMedium(
                        isDark,
                      ).copyWith(
                        color: AppColors.primaryText(
                          isDark,
                        ),
                        fontWeight: isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      message,
                      style: AppTypography.bodySmall(
                        isDark,
                      ).copyWith(
                        color:
                            AppColors.secondaryText(
                          isDark,
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      timeLabel,
                      style: AppTypography.caption(
                        isDark,
                      ).copyWith(
                        color:
                            AppColors.secondaryText(
                          isDark,
                        ),
                      ),
                    ),

                    if (!isRead &&
                        onMarkAsRead != null) ...[
                      const SizedBox(height: 8),

                      TextButton(
                        onPressed: onMarkAsRead,
                        style: TextButton.styleFrom(
                          foregroundColor:
                              AppColors.primary(
                            isDark,
                          ),
                        ),
                        child: const Text(
                          'Tandakan telah dibaca',
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              if (!isRead) ...[
                const SizedBox(width: 10),

                Semantics(
                  label: 'Belum dibaca',
                  child: Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.only(
                      top: 5,
                    ),
                    decoration: BoxDecoration(
                      color: unreadColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
