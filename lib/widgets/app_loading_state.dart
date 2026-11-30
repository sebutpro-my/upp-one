import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

enum AppLoadingType {
  circular,
  linear,
}

class AppLoadingState extends StatelessWidget {
  final String title;
  final String? message;
  final AppLoadingType type;
  final double? progress;
  final bool compact;
  final bool showPercentage;

  const AppLoadingState({
    super.key,
    this.title = 'Memuatkan Maklumat',
    this.message,
    this.type = AppLoadingType.circular,
    this.progress,
    this.compact = false,
    this.showPercentage = true,
  });

  double? get _safeProgress {
    final value = progress;

    if (value == null || !value.isFinite) {
      return null;
    }

    return value.clamp(0.0, 1.0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness ==
            Brightness.dark;

    final Color foreground =
        AppColors.primary(isDark);

    final Color background =
        AppColors.secondarySurface(isDark);

    final double? value = _safeProgress;

    final String? percentage = value == null
        ? null
        : '${(value * 100).round()}%';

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
              if (type == AppLoadingType.circular)
                SizedBox(
                  width: compact ? 32 : 52,
                  height: compact ? 32 : 52,
                  child: CircularProgressIndicator(
                    value: value,
                    color: foreground,
                    backgroundColor: background,
                    strokeWidth: compact ? 3 : 4,
                    semanticsLabel: title,
                    semanticsValue: percentage,
                  ),
                ),

              if (type == AppLoadingType.circular)
                SizedBox(
                  height: compact ? 12 : 20,
                ),

              Text(
                title,
                textAlign: TextAlign.center,
                style: compact
                    ? AppTypography.bodyMedium(
                        isDark,
                      ).copyWith(
                        fontWeight: FontWeight.w600,
                      )
                    : AppTypography.headingSmall(
                        isDark,
                      ),
              ),

              if (message != null &&
                  message!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),

                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMedium(
                    isDark,
                  ).copyWith(
                    color: AppColors.secondaryText(
                      isDark,
                    ),
                  ),
                ),
              ],

              if (type == AppLoadingType.linear) ...[
                SizedBox(
                  height: compact ? 12 : 20,
                ),

                SizedBox(
                  width: double.infinity,
                  child: LinearProgressIndicator(
                    value: value,
                    color: foreground,
                    backgroundColor: background,
                    minHeight: compact ? 5 : 8,
                    borderRadius:
                        BorderRadius.circular(8),
                    semanticsLabel: title,
                    semanticsValue: percentage,
                  ),
                ),
              ],

              if (showPercentage &&
                  percentage != null) ...[
                const SizedBox(height: 12),

                Text(
                  percentage,
                  style: AppTypography.label(
                    isDark,
                  ).copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
