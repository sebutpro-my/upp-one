import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class AppDropdown<T> extends StatelessWidget {
  final String label;
  final String? hint;
  final String? helperText;
  final T? initialValue;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? Function(T?)? validator;
  final IconData? prefixIcon;
  final bool isRequired;
  final bool enabled;

  const AppDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    this.hint,
    this.helperText,
    this.initialValue,
    this.validator,
    this.prefixIcon,
    this.isRequired = false,
    this.enabled = true,
  });

  String? _validate(T? value) {
    if (isRequired && value == null) {
      return '$label wajib dipilih.';
    }

    return validator?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    final bool isEnabled =
        enabled && onChanged != null && items.isNotEmpty;

    OutlineInputBorder inputBorder(
      Color color, {
      double width = 1,
    }) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: color,
          width: width,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            style: AppTypography.label(isDark),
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

        const SizedBox(height: 8),

        DropdownButtonFormField<T>(
          initialValue: initialValue,
          items: items,
          onChanged: isEnabled ? onChanged : null,
          validator: _validate,

          isExpanded: true,

          dropdownColor: AppColors.surface(isDark),

          borderRadius: BorderRadius.circular(12),

          menuMaxHeight: 320,

          icon: Icon(
            Icons.keyboard_arrow_down,
            color: AppColors.secondaryText(isDark),
          ),

          style: AppTypography.bodyLarge(isDark),

          hint: hint == null
              ? null
              : Text(
                  hint!,
                  overflow: TextOverflow.ellipsis,
                  style:
                      AppTypography.bodyMedium(isDark).copyWith(
                    color: AppColors.secondaryText(isDark),
                  ),
                ),

          decoration: InputDecoration(
            helperText: helperText,

            helperStyle:
                AppTypography.caption(isDark).copyWith(
              color: AppColors.secondaryText(isDark),
            ),

            errorStyle:
                AppTypography.bodySmall(isDark).copyWith(
              color: AppColors.statusError(isDark),
            ),

            prefixIcon: prefixIcon == null
                ? null
                : Icon(
                    prefixIcon,
                    size: 20,
                    color: AppColors.secondaryText(isDark),
                  ),

            enabled: isEnabled,

            filled: true,

            fillColor: isEnabled
                ? AppColors.surface(isDark)
                : AppColors.secondarySurface(isDark),

            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),

            border: inputBorder(
              AppColors.border(isDark),
            ),

            enabledBorder: inputBorder(
              AppColors.border(isDark),
            ),

            focusedBorder: inputBorder(
              AppColors.primary(isDark),
              width: 2,
            ),

            disabledBorder: inputBorder(
              AppColors.border(isDark),
            ),

            errorBorder: inputBorder(
              AppColors.statusError(isDark),
            ),

            focusedErrorBorder: inputBorder(
              AppColors.statusError(isDark),
              width: 2,
            ),
          ),
        ),
      ],
    );
  }
}
