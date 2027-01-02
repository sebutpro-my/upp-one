// Print page for one or more reports. The browser saves it as a PDF.
import 'dart:convert';

import '../models/finance_models.dart';
import 'finance_report.dart';

String _display(Object? value, ReportKind kind) => switch (value) {
      null => '',
      final BigInt sen => FinanceMoney.display(sen).replaceFirst('RM ', ''),
      final double ratio => '${(ratio * 100).toStringAsFixed(2)}%',
      final String text when kind == ReportKind.date => reportDate(text),
      _ => value.toString(),
    };

String _html(String text) =>
    const HtmlEscape().convert(text).replaceAll('\n', '<br>');

String buildReportHtml(List<ReportTable> tables, String subtitle) {
  final body = StringBuffer();
  for (final table in tables) {
    String cells(String tag, Object? Function(int index) value) => [
      for (final (index, column) in table.columns.indexed)
        '<$tag class="${column.kind.name}">'
            '${_html(_display(value(index), column.kind))}</$tag>',
    ].join();
    body.write('<section><h2>$reportDepartment<br>${_html(reportUnit)}</h2>'
        '<h1>${_html(table.title)}</h1><p class="sub">${_html(subtitle)}</p>');
    if (table.facts.isNotEmpty) {
      body.write('<dl>${[
        for (final (label, value) in table.facts)
          '<div><dt>${_html(label)}</dt><dd>'
              '${_html(_display(value, ReportKind.text))}</dd></div>',
      ].join()}</dl>');
    }
    body.write('<table><thead><tr>${[
      for (final column in table.columns) '<th>${_html(column.label)}</th>',
    ].join()}</tr></thead><tbody>');
    for (final row in table.rows) {
      body.write('<tr${row.isDetail ? ' class="detail"' : ''}>'
          '${cells('td', (index) => table.cell(row, index))}</tr>');
    }
    if (table.rows.isEmpty) {
      body.write('<tr><td colspan="${table.columns.length}">Tiada rekod</td>'
          '</tr>');
    }
    body.write('<tr class="total">${cells('td', (index) =>
        index == 1 ? 'JUMLAH' : table.total(index))}</tr></tbody></table>');
    if (table.note != null) {
      body.write('<p class="sub">${_html(table.note!)}</p>');
    }
    body.write('<div class="sign"><div>Disediakan oleh:<br><br><br>'
        '____________________________<br>Nama dan tarikh</div>'
        '<div>Disemak oleh:<br><br><br>____________________________<br>'
        'Nama dan tarikh</div></div></section>');
  }
  return '<!DOCTYPE html><html lang="ms"><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width">'
      '<title>${_html(tables.length == 1
          ? tables.single.title : 'Laporan kewangan')}</title><style>'
      '@page{size:A4 landscape;margin:10mm}'
      'body{font:9pt Arial,sans-serif;color:#102b46;margin:8px}'
      'section{break-after:page}section:last-child{break-after:auto}'
      'h1{font-size:13pt;margin:6px 0 2px;text-align:center}'
      'h2{font-size:10pt;margin:0;text-align:center;font-weight:600}'
      '.sub{font-size:8pt;color:#64748b;margin:4px 0 8px;text-align:center}'
      'table{width:100%;border-collapse:collapse}thead{display:table-header-group}'
      'th,td{border:1px solid #b6c2cf;padding:3px 4px;vertical-align:top;'
      'text-align:left;overflow-wrap:anywhere}'
      'th{background:#dce6f1;text-align:center;font-size:8pt}'
      'tr{break-inside:avoid}.money,.percent{text-align:right;white-space:nowrap}'
      '.number,.date{text-align:center;white-space:nowrap}'
      '.detail td{color:#475569;font-size:8pt}.total td{font-weight:700;background:#f1f5f9}'
      'dl{display:flex;flex-wrap:wrap;gap:4px 18px;margin:0 0 8px}'
      'dl div{display:flex;gap:6px}dt{color:#64748b}dd{margin:0;font-weight:700}'
      '.sign{display:flex;justify-content:space-around;margin-top:24px;break-inside:avoid}'
      '*{-webkit-print-color-adjust:exact;print-color-adjust:exact}'
      '</style></head><body>$body</body></html>';
}
