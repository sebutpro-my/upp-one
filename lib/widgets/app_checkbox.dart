import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/app_validators.dart';

class AppCheckbox extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final bool isRequired;
  final String? Function(bool?)? validator;

  const AppCheckbox({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.enabled = true,
    this.isRequired = false,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    final bool isEnabled =
        enabled && onChanged != null;

    return FormField<bool>(
      initialValue: value,
      enabled: isEnabled,

      validator: (_) {
        if (!isEnabled) return null;

        if (isRequired) {
          final error =
              AppValidators.requiredChecked(value);

          if (error != null) return error;
        }

        return validator?.call(value);
      },

      builder: (field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CheckboxListTile(
              value: value,

              onChanged: isEnabled
                  ? (bool? newValue) {
                      if (newValue != null) {
                        field.didChange(newValue);
                        onChanged?.call(newValue);
                      }
                    }
                  : null,

              enabled: isEnabled,

              activeColor: AppColors.primary(isDark),

              checkColor: AppColors.onPrimary(isDark),

              side: BorderSide(
                color: field.hasError
                    ? AppColors.statusError(isDark)
                    : AppColors.secondaryText(isDark),
                width: 1.5,
              ),

              controlAffinity:
                  ListTileControlAffinity.leading,

              contentPadding: EdgeInsets.zero,

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),

              title: Text.rich(
                TextSpan(
                  text: label,
                  style:
                      AppTypography.bodyMedium(isDark)
                          .copyWith(
                    color: isEnabled
                        ? AppColors.primaryText(isDark)
                        : AppColors.secondaryText(isDark),
                  ),
                  children: [
                    if (isRequired)
                      TextSpan(
                        text: ' *',
                        style: TextStyle(
                          color:
                              AppColors.statusError(isDark),
                        ),
                      ),
                  ],
                ),
              ),

              subtitle: subtitle == null
                  ? null
                  : Text(
                      subtitle!,
                      style:
                          AppTypography.bodySmall(isDark)
                              .copyWith(
                        color:
                            AppColors.secondaryText(isDark),
                      ),
                    ),
            ),

            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(
                  left: 12,
                  top: 4,
                  bottom: 8,
                ),
                child: Text(
                  field.errorText!,
                  style:
                      AppTypography.bodySmall(isDark)
                          .copyWith(
                    color: AppColors.statusError(isDark),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
