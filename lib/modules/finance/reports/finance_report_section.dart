import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../tasks/models/task_models.dart' show taskTimeLabel, taskToday;
import '../widgets/finance_display.dart';
import 'finance_report.dart';
import 'report_html.dart';
import 'report_output.dart';
import 'report_xlsx.dart';

class FinanceReportSection extends StatefulWidget {
  final FinanceReportData data;
  final void Function(String name, Uint8List bytes) onSave;
  final bool Function(String html) onPrint;

  const FinanceReportSection({
    super.key, required this.data,
    this.onSave = saveReportFile, this.onPrint = printReportPage,
  });

  @override
  State<FinanceReportSection> createState() => _FinanceReportSectionState();
}

class _FinanceReportSectionState extends State<FinanceReportSection> {
  String? _problem;

  void _output(void Function(List<ReportTable> tables, String subtitle) action) {
    setState(() => _problem = null);
    try {
      action(buildFinanceReports(widget.data, taskToday()),
          'Dijana daripada UPP ONE pada '
              '${taskTimeLabel(widget.data.generatedAt)}');
    } catch (_) {
      setState(() => _problem = 'Laporan tidak dapat dijana. Cuba semula.');
    }
  }

  void _excel() => _output((tables, subtitle) => widget.onSave(
      'Laporan-Kewangan-${widget.data.overview.year}-'
          '${taskToday().replaceAll('-', '')}.xlsx',
      buildReportWorkbook(tables, subtitle)));

  void _print(String? code) => _output((tables, subtitle) {
    final chosen = code == null ? tables
        : tables.where((item) => item.code == code).toList();
    if (!widget.onPrint(buildReportHtml(chosen, subtitle))) {
      setState(() => _problem = 'Pelayar menyekat tetingkap cetakan. Benarkan '
          'pop-up untuk laman ini, kemudian cuba semula.');
    }
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tables = buildFinanceReports(widget.data, taskToday());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceCard(
          title: 'Semua laporan ${widget.data.overview.year}',
          subtitle: 'Excel mengandungi satu helaian bagi setiap laporan dan '
              'setiap vot. Data setakat '
              '${taskTimeLabel(widget.data.generatedAt)}.',
          children: [
            const SizedBox(height: 12),
            AppButton(
              key: const Key('finance_report_excel'),
              label: 'Muat turun Excel',
              icon: Icons.table_view_outlined,
              onPressed: _excel,
            ),
            const SizedBox(height: 12),
            AppButton(
              key: const Key('finance_report_print_all'),
              label: 'Cetak / PDF semua',
              icon: Icons.print_outlined,
              type: AppButtonType.secondary,
              onPressed: () => _print(null),
            ),
            if (_problem != null) ...[
              const SizedBox(height: 12),
              AppAlert(title: 'Perlu perhatian', message: _problem!,
                  type: AppAlertType.warning),
            ],
          ],
        ),
        FinanceCard(
          title: 'Cetak satu laporan',
          subtitle: 'Dalam tetingkap cetakan, pilih "Save as PDF" untuk '
              'simpan sebagai fail.',
          children: [
            for (final table in tables)
              ListTile(
                key: ValueKey('finance_report_${table.code}'),
                contentPadding: EdgeInsets.zero,
                title: Text(table.title,
                    style: AppTypography.bodyMedium(isDark)),
                subtitle: Text('${table.code} · '
                    '${table.rows.where((row) => !row.isDetail).length} rekod',
                    style: AppTypography.bodySmall(isDark)),
                trailing: const Icon(Icons.print_outlined),
                onTap: () => _print(table.code),
              ),
          ],
        ),
      ],
    );
  }
}
