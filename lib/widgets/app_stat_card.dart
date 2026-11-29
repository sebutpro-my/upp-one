import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'app_card.dart';

enum AppStatCardTone {
  neutral,
  success,
  warning,
  danger,
  info,
}

class AppStatCard extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final AppStatCardTone tone;

  const AppStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.onTap,
    this.tone = AppStatCardTone.neutral,
  });

  Color _toneColor(bool isDark) {
    switch (tone) {
      case AppStatCardTone.neutral:
        return AppColors.primary(isDark);

      case AppStatCardTone.success:
        return AppColors.statusSuccess(isDark);

      case AppStatCardTone.warning:
        return AppColors.statusWarning(isDark);

      case AppStatCardTone.danger:
        return AppColors.statusError(isDark);

      case AppStatCardTone.info:
        return AppColors.statusInfo(isDark);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    final Color accentColor = _toneColor(isDark);

    return AppCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.secondarySurface(isDark),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: accentColor,
                ),
              ),
              const Spacer(),
              if (onTap != null)
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: AppColors.secondaryText(isDark),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyMedium(isDark).copyWith(
              color: AppColors.secondaryText(isDark),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTypography.display(isDark),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall(isDark).copyWith(
                color: accentColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
