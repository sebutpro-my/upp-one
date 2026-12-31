import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'app_stat_card.dart';

class AppFilterStat {
  final String title;
  final int? value;
  final IconData icon;
  final AppStatCardTone tone;
  final bool selected;
  final VoidCallback onTap;

  const AppFilterStat({
    required this.title,
    required this.value,
    required this.icon,
    required this.onTap,
    this.tone = AppStatCardTone.neutral,
    this.selected = false,
  });
}

/// Compact counts that act as filters. Two per row on phones, so the list
/// they control stays close by; a border marks the active filter.
class AppFilterStats extends StatelessWidget {
  final List<AppFilterStat> items;

  const AppFilterStats({super.key, required this.items});

  static Color _color(AppStatCardTone tone, bool isDark) => switch (tone) {
    AppStatCardTone.neutral => AppColors.primary(isDark),
    AppStatCardTone.success => AppColors.statusSuccess(isDark),
    AppStatCardTone.warning => AppColors.statusWarning(isDark),
    AppStatCardTone.danger => AppColors.statusError(isDark),
    AppStatCardTone.info => AppColors.statusInfo(isDark),
  };

  Widget _card(bool isDark, AppFilterStat item) => Semantics(
    button: true,
    selected: item.selected,
    child: Material(
      color: AppColors.surface(isDark),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: item.selected
              ? AppColors.primary(isDark) : AppColors.border(isDark),
          width: item.selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(item.icon, size: 20, color: _color(item.tone, isDark)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.value?.toString() ?? '—',
                      style: AppTypography.headingLarge(isDark),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                item.title,
                style: AppTypography.bodySmall(isDark)
                    .copyWith(color: AppColors.secondaryText(isDark)),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 12.0;
      final fit = (constraints.maxWidth / 200).floor();
      final columns = fit.clamp(2, items.length < 2 ? 2 : items.length);
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in items)
            SizedBox(width: width, child: _card(isDark, item)),
        ],
      );
    });
  }
}

/// Brings the filtered list into view after the current frame is laid out.
void revealResults(GlobalKey key) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = key.currentContext;
    if (context == null || !context.mounted) return;
    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  });
}
