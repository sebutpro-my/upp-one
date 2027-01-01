import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_status_badge.dart';
import '../models/finance_models.dart';

/// Label on the left, amount or text on the right.
class FinanceLine extends StatelessWidget {
  final String label;
  final String value;
  final bool isStrong;
  final bool isWarning;

  const FinanceLine(this.label, this.value, {
    super.key, this.isStrong = false, this.isWarning = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = isStrong
        ? AppTypography.label(isDark) : AppTypography.bodyMedium(isDark);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: AppTypography.bodySmall(isDark)
                .copyWith(color: AppColors.secondaryText(isDark))),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value, textAlign: TextAlign.end, style: isWarning
                ? style.copyWith(color: AppColors.statusError(isDark)) : style),
          ),
        ],
      ),
    );
  }
}

class FinanceBar extends StatelessWidget {
  final String label;
  final String value;
  final double ratio;
  final Color color;

  const FinanceBar({
    super.key, required this.label, required this.value,
    required this.ratio, required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label,
                  style: AppTypography.bodySmall(isDark))),
              const SizedBox(width: 8),
              Text(value, style: AppTypography.label(isDark)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            color: color,
            backgroundColor: AppColors.secondarySurface(isDark),
            semanticsLabel: label,
          ),
        ],
      ),
    );
  }
}

class FinanceCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;

  const FinanceCard({
    super.key, required this.title, required this.children, this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.headingSmall(isDark)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: AppTypography.bodySmall(isDark)
                .copyWith(color: AppColors.secondaryText(isDark))),
          ],
          const SizedBox(height: 8),
          Divider(color: AppColors.border(isDark)),
          ...children,
        ],
      ),
    );
  }
}

class ClaimBadge extends StatelessWidget {
  final ClaimStatus status;
  const ClaimBadge(this.status, {super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: AppStatusBadge(
      label: status.label,
      compact: true,
      tone: switch (status) {
        ClaimStatus.received || ClaimStatus.checking ||
        ClaimStatus.submitted => AppStatusBadgeTone.info,
        ClaimStatus.certifying => AppStatusBadgeTone.warning,
        ClaimStatus.complete || ClaimStatus.paid => AppStatusBadgeTone.success,
        ClaimStatus.queried => AppStatusBadgeTone.danger,
        ClaimStatus.cancelled => AppStatusBadgeTone.neutral,
      },
    ),
  );
}
