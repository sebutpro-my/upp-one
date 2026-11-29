import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'app_card.dart';

class AppFormSection extends StatelessWidget {
  final String title;
  final String? description;
  final IconData? icon;
  final List<Widget> children;
  final double spacing;
  final bool showDivider;
  final EdgeInsetsGeometry padding;

  const AppFormSection({
    super.key,
    required this.title,
    required this.children,
    this.description,
    this.icon,
    this.spacing = 16,
    this.showDivider = true,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    return AppCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color:
                        AppColors.secondarySurface(isDark),
                    borderRadius:
                        BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: AppColors.primary(isDark),
                  ),
                ),
                const SizedBox(width: 12),
              ],

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style:
                          AppTypography.headingSmall(
                        isDark,
                      ),
                    ),

                    if (description != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        description!,
                        style:
                            AppTypography.bodySmall(
                          isDark,
                        ).copyWith(
                          color:
                              AppColors.secondaryText(
                            isDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          if (children.isNotEmpty) ...[
            if (showDivider) ...[
              const SizedBox(height: 12),
              Divider(
                color: AppColors.border(isDark),
              ),
            ],

            const SizedBox(height: 12),

            for (int i = 0;
                i < children.length;
                i++) ...[
              if (i > 0)
                SizedBox(height: spacing),

              children[i],
            ],
          ],
        ],
      ),
    );
  }
}
