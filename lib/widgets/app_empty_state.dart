import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'app_button.dart';

class AppEmptyState extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final bool compact;

  const AppEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final bool hasAction =
        actionLabel != null &&
        actionLabel!.trim().isNotEmpty &&
        onAction != null;

    final double iconContainerSize =
        compact ? 56 : 80;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 420,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 16 : 24,
            vertical: compact ? 20 : 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
                CrossAxisAlignment.center,
            children: [
              Container(
                width: iconContainerSize,
                height: iconContainerSize,
                decoration: BoxDecoration(
                  color: AppColors.secondarySurface(
                    isDark,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: compact ? 28 : 40,
                  color: AppColors.primary(isDark),
                ),
              ),

              SizedBox(
                height: compact ? 12 : 20,
              ),

              Text(
                title,
                textAlign: TextAlign.center,
                style: compact
                    ? AppTypography.bodyLarge(
                        isDark,
                      ).copyWith(
                        fontWeight: FontWeight.w600,
                      )
                    : AppTypography.headingSmall(
                        isDark,
                      ),
              ),

              const SizedBox(height: 8),

              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium(
                  isDark,
                ).copyWith(
                  color: AppColors.secondaryText(
                    isDark,
                  ),
                ),
              ),

              if (hasAction) ...[
                SizedBox(
                  height: compact ? 16 : 24,
                ),

                AppButton(
                  label: actionLabel!,
                  icon: actionIcon,
                  onPressed: onAction,
                  fullWidth: false,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
