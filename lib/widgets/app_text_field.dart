import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class AppTextField extends StatelessWidget {
  final String label;
  final String? hint;
  final String? helperText;
  final TextEditingController? controller;
  final TextInputType keyboardType;
  final TextInputAction? textInputAction;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool isRequired;
  final bool enabled;
  final bool readOnly;
  final bool obscureText;
  final int maxLines;
  final int? maxLength;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;

  const AppTextField({
    super.key,
    required this.label,
    this.hint,
    this.helperText,
    this.controller,
    this.keyboardType = TextInputType.text,
    this.textInputAction,
    this.prefixIcon,
    this.suffixIcon,
    this.isRequired = false,
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.maxLines = 1,
    this.maxLength,
    this.validator,
    this.onChanged,
    this.onTap,
  });

  String? _validate(String? value) {
    if (isRequired &&
        (value == null || value.trim().isEmpty)) {
      return '$label wajib diisi.';
    }

    return validator?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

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

        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          enabled: enabled,
          readOnly: readOnly,
          obscureText: obscureText,
          maxLines: obscureText ? 1 : maxLines,
          maxLength: maxLength,
          validator: _validate,
          onChanged: onChanged,
          onTap: onTap,

          style: AppTypography.bodyLarge(isDark).copyWith(
            color: enabled
                ? AppColors.primaryText(isDark)
                : AppColors.secondaryText(isDark),
          ),

          cursorColor: AppColors.primary(isDark),

          decoration: InputDecoration(
            hintText: hint,
            helperText: helperText,

            hintStyle:
                AppTypography.bodyMedium(isDark).copyWith(
              color: AppColors.secondaryText(isDark),
            ),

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

            suffixIcon: suffixIcon,

            filled: true,
            fillColor: enabled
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
