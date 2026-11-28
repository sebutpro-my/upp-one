import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Central theme configuration for UPP ONE.
class AppTheme {
  AppTheme._();

  static ThemeData get light => _buildTheme(false);

  static ThemeData get dark => _buildTheme(true);

  static ThemeData _buildTheme(bool isDark) {
    final brightness =
        isDark ? Brightness.dark : Brightness.light;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary(isDark),
      brightness: brightness,
    ).copyWith(
      primary: AppColors.primary(isDark),
      onPrimary: AppColors.onPrimary(isDark),
      secondary: AppColors.gold,
      onSecondary: AppColors.navy,
      surface: AppColors.surface(isDark),
      onSurface: AppColors.primaryText(isDark),
      onSurfaceVariant: AppColors.secondaryText(isDark),
      outline: AppColors.border(isDark),
      error: AppColors.statusError(isDark),
      onError: isDark ? AppColors.darkBackground : Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      fontFamily: AppTypography.bodyFont,

      scaffoldBackgroundColor:
          AppColors.background(isDark),

      dividerColor: AppColors.border(isDark),

      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.headingFont,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),

      textTheme: TextTheme(
        displayLarge: AppTypography.display(isDark),

        headlineLarge:
            AppTypography.headingLarge(isDark),

        headlineMedium:
            AppTypography.headingMedium(isDark),

        headlineSmall:
            AppTypography.headingSmall(isDark),

        titleLarge:
            AppTypography.headingMedium(isDark),

        titleMedium:
            AppTypography.headingSmall(isDark),

        titleSmall:
            AppTypography.label(isDark),

        bodyLarge:
            AppTypography.bodyLarge(isDark),

        bodyMedium:
            AppTypography.bodyMedium(isDark),

        bodySmall:
            AppTypography.bodySmall(isDark),

        labelLarge:
            AppTypography.label(isDark),

        labelMedium:
            AppTypography.label(isDark),

        labelSmall:
            AppTypography.caption(isDark),
      ),
    );
  }
}
