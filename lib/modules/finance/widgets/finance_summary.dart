import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_loading_state.dart';
import '../models/finance_models.dart';
import '../repositories/finance_repository.dart';
import 'finance_display.dart';

/// Totals, spending performance and items that need attention.
class FinanceSummary extends StatelessWidget {
  final FinanceOverview overview;
  final ValueChanged<ClaimView> onClaims;
  final VoidCallback onNoClaim;

  const FinanceSummary({
    super.key, required this.overview, required this.onClaims,
    required this.onNoClaim,
  });

  Widget _amount(bool isDark, String title, BigInt value) => AppCard(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.bodySmall(isDark)
            .copyWith(color: AppColors.secondaryText(isDark))),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(FinanceMoney.display(value),
              style: AppTypography.headingSmall(isDark).copyWith(
                  color: value.isNegative
                      ? AppColors.statusError(isDark) : null)),
        ),
      ],
    ),
  );

  Widget _attention(bool isDark, String label, int count, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                  child: Text(label, style: AppTypography.bodyMedium(isDark))),
              Text('$count', style: AppTypography.label(isDark)),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final data = overview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth >= 840 ? 4 : 2;
          final width =
              (constraints.maxWidth - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final card in [
                _amount(isDark, 'Jumlah peruntukan', data.allocation),
                _amount(isDark, 'Jumlah komitmen', data.committed),
                _amount(isDark, 'Jumlah bayaran', data.paid),
                _amount(isDark, 'Baki belum komited', data.uncommitted),
              ])
                SizedBox(width: width, child: card),
            ],
          );
        }),
        const SizedBox(height: 16),
        FinanceCard(
          title: 'Prestasi perbelanjaan ${data.year}',
          children: [
            FinanceBar(
              label: 'Dibayar daripada peruntukan',
              value: FinanceMoney.percent(data.paid, data.allocation),
              ratio: FinanceMoney.ratio(data.paid, data.allocation),
              color: AppColors.statusSuccess(isDark),
            ),
          ],
        ),
        FinanceCard(
          title: 'Perkara memerlukan perhatian',
          children: [
            _attention(isDark, ClaimView.checking.label, data.checking,
                () => onClaims(ClaimView.checking)),
            _attention(isDark, ClaimView.certifying.label, data.certifying,
                () => onClaims(ClaimView.certifying)),
            _attention(isDark, ClaimView.processing.label, data.processing,
                () => onClaims(ClaimView.processing)),
            _attention(isDark, 'Tuntutan dikuiri', data.queried,
                () => onClaims(ClaimView.queried)),
            _attention(isDark, 'Projek belum membuat tuntutan', data.noClaim,
                onNoClaim),
          ],
        ),
      ],
    );
  }
}

/// Live summary for the finance dashboard.
class FinanceDashboardSection extends StatefulWidget {
  final FinanceRepository repository;
  final bool Function() allowsAccess;
  final ValueChanged<ClaimView> onClaims;
  final VoidCallback onNoClaim;

  const FinanceDashboardSection({
    super.key, required this.repository, required this.allowsAccess,
    required this.onClaims, required this.onNoClaim,
  });

  @override
  State<FinanceDashboardSection> createState() =>
      _FinanceDashboardSectionState();
}

class _FinanceDashboardSectionState extends State<FinanceDashboardSection> {
  FinanceOverview? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (!widget.allowsAccess()) return;
    try {
      final data = await widget.repository.overview(DateTime.now().year);
      if (mounted) setState(() => _data = data);
    } on RpcException catch (error) {
      if (mounted) setState(() => _error = error.failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) return const SizedBox.shrink();
    final data = _data;
    if (data != null) {
      return FinanceSummary(overview: data, onClaims: widget.onClaims,
          onNoClaim: widget.onNoClaim);
    }
    return _error == null
        ? const AppLoadingState(title: 'Memuatkan kewangan', compact: true)
        : AppAlert(title: 'Kewangan tidak dapat dimuatkan', message: _error!,
            type: AppAlertType.warning, actionLabel: 'Cuba semula',
            onAction: () {
              setState(() => _error = null);
              unawaited(_load());
            });
  }
}
