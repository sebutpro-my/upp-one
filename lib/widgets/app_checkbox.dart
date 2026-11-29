import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class AppCheckbox extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final bool isRequired;

  const AppCheckbox({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.enabled = true,
    this.isRequired = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    final bool isEnabled =
        enabled && onChanged != null;

    return CheckboxListTile(
      value: value,

      onChanged: isEnabled
          ? (bool? newValue) {
              if (newValue != null) {
                onChanged?.call(newValue);
              }
            }
          : null,

      enabled: isEnabled,

      activeColor: AppColors.primary(isDark),

      checkColor: AppColors.onPrimary(isDark),

      controlAffinity:
          ListTileControlAffinity.leading,

      contentPadding: EdgeInsets.zero,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),

      title: Text.rich(
        TextSpan(
          text: label,
          style: AppTypography.bodyMedium(isDark).copyWith(
            color: isEnabled
                ? AppColors.primaryText(isDark)
                : AppColors.secondaryText(isDark),
          ),
          children: [
            if (isRequired)
              TextSpan(
                text: ' *',
                style: TextStyle(
                  color: AppColors.statusError(isDark),
                ),
              ),
          ],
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
