import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class AppSwitch extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final IconData? icon;

  const AppSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.enabled = true,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    final bool isEnabled =
        enabled && onChanged != null;

    return SwitchListTile(
      value: value,

      onChanged: isEnabled ? onChanged : null,

      activeThumbColor: AppColors.onPrimary(isDark),

      activeTrackColor: AppColors.primary(isDark),

      inactiveThumbColor:
          AppColors.secondaryText(isDark),

      inactiveTrackColor:
          AppColors.secondarySurface(isDark),

      contentPadding: EdgeInsets.zero,

      controlAffinity:
          ListTileControlAffinity.trailing,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),

      secondary: icon == null
          ? null
          : Icon(
              icon,
              size: 24,
              color: isEnabled
                  ? AppColors.primary(isDark)
                  : AppColors.secondaryText(isDark),
            ),

      title: Text(
        label,
        style: AppTypography.bodyMedium(isDark).copyWith(
          color: isEnabled
              ? AppColors.primaryText(isDark)
              : AppColors.secondaryText(isDark),
        ),
      ),

      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: AppTypography.bodySmall(isDark).copyWith(
                color: AppColors.secondaryText(isDark),
              ),
            ),
    );
  }
}
