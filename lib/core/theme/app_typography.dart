import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Official UPP ONE typography system.
class AppTypography {
  AppTypography._();

  static const String headingFont = 'PlusJakartaSans';
  static const String bodyFont = 'Inter';

  // DISPLAY AND KPI

  static TextStyle display(bool isDark) => TextStyle(
    fontFamily: headingFont,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: AppColors.primaryText(isDark),
  );

  // HEADINGS

  static TextStyle headingLarge(bool isDark) => TextStyle(
    fontFamily: headingFont,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.3,
    color: AppColors.primaryText(isDark),
  );

  static TextStyle headingMedium(bool isDark) => TextStyle(
    fontFamily: headingFont,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: AppColors.primaryText(isDark),
  );

  static TextStyle headingSmall(bool isDark) => TextStyle(
    fontFamily: headingFont,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: AppColors.primaryText(isDark),
  );

  // BODY TEXT

  static TextStyle bodyLarge(bool isDark) => TextStyle(
    fontFamily: bodyFont,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.primaryText(isDark),
  );

  static TextStyle bodyMedium(bool isDark) => TextStyle(
    fontFamily: bodyFont,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.primaryText(isDark),
  );

  static TextStyle bodySmall(bool isDark) => TextStyle(
    fontFamily: bodyFont,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: AppColors.secondaryText(isDark),
  );

  // LABELS AND BUTTONS

  static TextStyle label(bool isDark) => TextStyle(
    fontFamily: bodyFont,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.4,
    color: AppColors.primaryText(isDark),
  );

  static TextStyle button(bool isDark) => TextStyle(
    fontFamily: bodyFont,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.4,
    color: AppColors.onPrimary(isDark),
  );

  static TextStyle caption(bool isDark) => TextStyle(
    fontFamily: bodyFont,
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: AppColors.secondaryText(isDark),
  );
}
