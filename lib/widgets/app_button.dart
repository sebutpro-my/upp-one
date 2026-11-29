import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

enum AppButtonType {
  primary,
  secondary,
  danger,
  accent,
}

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonType type;
  final IconData? icon;
  final bool isLoading;
  final bool fullWidth;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.type = AppButtonType.primary,
    this.icon,
    this.isLoading = false,
    this.fullWidth = true,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    final Color background;
    final Color foreground;

    switch (type) {
      case AppButtonType.primary:
        background = AppColors.primary(isDark);
        foreground = AppColors.onPrimary(isDark);
        break;

      case AppButtonType.secondary:
        background = Colors.transparent;
        foreground = AppColors.primary(isDark);
        break;

      case AppButtonType.danger:
        background = AppColors.statusError(isDark);
        foreground =
            isDark ? AppColors.darkBackground : Colors.white;
        break;

      case AppButtonType.accent:
        background = AppColors.gold;
        foreground = AppColors.navy;
        break;
    }

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: foreground,
            ),
          )
        else if (icon != null)
          Icon(icon, size: 18),

        if (isLoading || icon != null)
          const SizedBox(width: 8),

        Flexible(
          child: Text(
            isLoading ? 'Sila tunggu...' : label,
            textAlign: TextAlign.center,
            style: AppTypography.button(isDark).copyWith(
              color: foreground,
            ),
          ),
        ),
      ],
    );

    final VoidCallback? action =
        isLoading ? null : onPressed;

    final Widget button;

    if (type == AppButtonType.secondary) {
      button = OutlinedButton(
        onPressed: action,
        style: OutlinedButton.styleFrom(
          foregroundColor: foreground,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),
          side: BorderSide(
            color: AppColors.primary(isDark),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: content,
      );
    } else {
      button = ElevatedButton(
        onPressed: action,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: content,
      );
    }

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: button,
    );
  }
}
