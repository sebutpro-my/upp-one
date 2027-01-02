// A small .xlsx writer: text, numbers, dates, SUM formulas and print setup.
import 'dart:convert';
import 'dart:typed_data';

import 'finance_report.dart';

const _styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="2"><numFmt numFmtId="164" formatCode="#,##0.00;[Red]\\-#,##0.00"/>'
    '<numFmt numFmtId="165" formatCode="dd/mm/yyyy"/></numFmts>'
    '<fonts count="4"><font><sz val="10"/><name val="Arial"/></font>'
    '<font><b/><sz val="14"/><name val="Arial"/></font>'
    '<font><b/><sz val="10"/><name val="Arial"/></font>'
    '<font><i/><sz val="9"/><color rgb="FF64748B"/><name val="Arial"/></font></fonts>'
    '<fills count="4"><fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFDCE6F1"/><bgColor indexed="64"/></patternFill></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFF1F5F9"/><bgColor indexed="64"/></patternFill></fill></fills>'
    '<borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border>'
    '<border><left style="thin"><color rgb="FFB6C2CF"/></left><right style="thin"><color rgb="FFB6C2CF"/></right>'
    '<top style="thin"><color rgb="FFB6C2CF"/></top><bottom style="thin"><color rgb="FFB6C2CF"/></bottom><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="14">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' // 0 plain
    '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>' // 1 title
    '<xf numFmtId="0" fontId="2" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf>' // 2 header
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>' // 3 text
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment vertical="top"/></xf>' // 4 money
    '<xf numFmtId="10" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment vertical="top"/></xf>' // 5 percent
    '<xf numFmtId="165" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="top"/></xf>' // 6 date
    '<xf numFmtId="0" fontId="2" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>' // 7 total text
    '<xf numFmtId="164" fontId="2" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"/>' // 8 total money
    '<xf numFmtId="10" fontId="2" fillId="3" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1"/>' // 9 total percent
    '<xf numFmtId="0" fontId="3" fillId="0" borderId="0" xfId="0" applyFont="1"/>' // 10 note
    '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>' // 11 bold
    '<xf numFmtId="164" fontId="2" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1"/>' // 12 fact money
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="top"/></xf>' // 13 number
    '</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>';

String _escape(String text) => text
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
    .replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String columnName(int index) => index < 26
    ? String.fromCharCode(65 + index)
    : '${columnName(index ~/ 26 - 1)}${columnName(index % 26)}';

/// Exact decimal text from sen; no floating-point rounding.
String senNumber(BigInt sen) {
  final digits = sen.abs().toString().padLeft(3, '0');
  final cut = digits.length - 2;
  return '${sen.isNegative ? '-' : ''}${digits.substring(0, cut)}.'
      '${digits.substring(cut)}';
}

int _serial(String date) => DateTime.parse('${date}T00:00:00Z')
    .difference(DateTime.utc(1899, 12, 30)).inDays;

String _string(String ref, String text, int style) => text.isEmpty
    ? '<c r="$ref" s="$style"/>'
    : '<c r="$ref" s="$style" t="inlineStr"><is><t xml:space="preserve">'
        '${_escape(text)}</t></is></c>';

String _number(String ref, String value, int style, [String? formula]) =>
    '<c r="$ref" s="$style">'
    '${formula == null ? '' : '<f>${_escape(formula)}</f>'}<v>$value</v></c>';

String _value(Object value) =>
    value is BigInt ? senNumber(value) : value.toString();

String _sheet(ReportTable table, String subtitle) {
  final rows = StringBuffer();
  var line = 0;
  void row(String cells, {double? height}) {
    line++;
    rows.write('<row r="$line"${height == null ? ''
        : ' ht="$height" customHeight="1"'}>$cells</row>');
  }

  row(_string('A1', table.title, 1));
  row(_string('A2', subtitle, 0));
  row('');
  for (final (label, value) in table.facts) {
    final next = line + 1;
    row(_string('B$next', label, 11) +
        _number('C$next', _value(value), value is BigInt ? 12 : 11));
  }
  if (table.facts.isNotEmpty) row('');
  final header = line + 1;
  row([
    for (final (index, column) in table.columns.indexed)
      _string('${columnName(index)}$header', column.label, 2),
  ].join(), height: 42);
  final first = header + 1;
  for (final item in table.rows) {
    final current = line + 1;
    row([
      for (final (index, column) in table.columns.indexed)
        _cell(table, item, index, column, current),
    ].join());
  }
  final last = line;
  final totalLine = line + 1;
  row([
    for (final (index, column) in table.columns.indexed)
      if (column.kind == ReportKind.money)
        _number('${columnName(index)}$totalLine',
            _value(table.total(index)!), 8,
            table.rows.isEmpty ? null
                : 'SUM(${columnName(index)}$first:${columnName(index)}$last)')
      else if (column.kind == ReportKind.percent)
        _number('${columnName(index)}$totalLine', _value(table.total(index)!),
            9, _ratioFormula(column, totalLine))
      else
        _string('${columnName(index)}$totalLine', index == 1 ? 'JUMLAH' : '', 7),
  ].join());
  if (table.note != null) {
    row('');
    row(_string('A${line + 1}', table.note!, 10));
  }
  row('');
  row('');
  row(_string('B${line + 1}', 'Disediakan oleh:', 0) +
      _string('E${line + 1}', 'Disemak oleh:', 0));
  row('');
  row('');
  row(_string('B${line + 1}', '____________________________', 0) +
      _string('E${line + 1}', '____________________________', 0));
  row(_string('B${line + 1}', 'Nama dan tarikh', 10) +
      _string('E${line + 1}', 'Nama dan tarikh', 10));

  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetPr><pageSetUpPr fitToPage="1"/></sheetPr>'
      '<sheetViews><sheetView workbookViewId="0"><pane ySplit="$header" '
      'topLeftCell="A$first" activePane="bottomLeft" state="frozen"/>'
      '</sheetView></sheetViews><sheetFormatPr defaultRowHeight="14"/><cols>'
      '${[
        for (final (index, column) in table.columns.indexed)
          '<col min="${index + 1}" max="${index + 1}" '
              'width="${column.width}" customWidth="1"/>',
      ].join()}'
      '</cols><sheetData>$rows</sheetData>'
      '<pageMargins left="0.4" right="0.4" top="0.5" bottom="0.5" '
      'header="0.3" footer="0.3"/>'
      '<pageSetup paperSize="9" orientation="landscape" fitToWidth="1" '
      'fitToHeight="0"/><headerFooter><oddFooter>&amp;L${_escape(reportUnit.replaceAll('&', '&&'))}'
      '&amp;RMuka surat &amp;P / &amp;N</oddFooter></headerFooter></worksheet>';
}

String _ratioFormula(ReportColumn column, int line) {
  final (part, whole) = column.ratio!;
  final divisor = '${columnName(whole)}$line';
  return 'IF($divisor>0,${columnName(part)}$line/$divisor,0)';
}

String _cell(ReportTable table, ReportRow row, int index, ReportColumn column,
    int line) {
  final ref = '${columnName(index)}$line';
  final value = table.cell(row, index);
  final style = switch (column.kind) {
    ReportKind.number => 13, ReportKind.text => 3, ReportKind.date => 6,
    ReportKind.money => 4, ReportKind.percent => 5,
  };
  if (value == null) return '<c r="$ref" s="$style"/>';
  if (column.ratio != null) {
    return _number(ref, _value(value), style, _ratioFormula(column, line));
  }
  if (column.terms case final terms?) {
    final formula = terms.entries.map((term) =>
        '${term.value < 0 ? '-' : '+'}${columnName(term.key)}$line').join();
    return _number(ref, _value(value), style,
        formula.startsWith('+') ? formula.substring(1) : formula);
  }
  if (column.kind == ReportKind.date) {
    return _number(ref, '${_serial(value as String)}', style);
  }
  return value is String
      ? _string(ref, value, style) : _number(ref, _value(value), style);
}

/// Builds the workbook, one sheet per table.
Uint8List buildReportWorkbook(List<ReportTable> tables, String subtitle) {
  const head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
  const office =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const package = 'http://schemas.openxmlformats.org/package/2006';
  final count = tables.length;
  return buildZip({
    '[Content_Types].xml': '$head<Types xmlns="$package/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '${[for (var i = 1; i <= count; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'].join()}'
        '</Types>',
    '_rels/.rels': '$head<Relationships xmlns="$package/relationships">'
        '<Relationship Id="rId1" Type="$office/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    'xl/workbook.xml': '$head<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="$office"><sheets>'
        '${[for (final (i, table) in tables.indexed) '<sheet name="${_escape(table.code)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
        '</sheets><calcPr calcId="191029" fullCalcOnLoad="1"/></workbook>',
    'xl/_rels/workbook.xml.rels': '$head<Relationships xmlns="$package/relationships">'
        '${[for (var i = 1; i <= count; i++) '<Relationship Id="rId$i" Type="$office/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
        '<Relationship Id="rId${count + 1}" Type="$office/styles" Target="styles.xml"/></Relationships>',
    'xl/styles.xml': _styles,
    for (final (i, table) in tables.indexed)
      'xl/worksheets/sheet${i + 1}.xml': _sheet(table, subtitle),
  });
}

int _crc32(Uint8List data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc & 1 == 1 ? (crc >>> 1) ^ 0xEDB88320 : crc >>> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

/// An uncompressed ZIP archive with UTF-8 names.
Uint8List buildZip(Map<String, String> files) {
  final body = BytesBuilder();
  final directory = BytesBuilder();
  List<int> u16(int value) => [value & 0xFF, (value >> 8) & 0xFF];
  List<int> u32(int value) => [...u16(value & 0xFFFF), ...u16(value >>> 16)];
  for (final MapEntry(:key, :value) in files.entries) {
    final name = utf8.encode(key);
    final data = utf8.encode(value);
    final offset = body.length;
    // Version 2.0, UTF-8 flag, stored, 1 January 2027 00:00.
    final common = [...u16(20), ...u16(0x0800), ...u16(0), ...u16(0),
      ...u16(0x5E21), ...u32(_crc32(data)), ...u32(data.length),
      ...u32(data.length), ...u16(name.length), ...u16(0)];
    body
      ..add([...u32(0x04034B50), ...common, ...name])
      ..add(data);
    directory.add([...u32(0x02014B50), ...u16(20), ...common, ...u16(0),
      ...u16(0), ...u16(0), ...u32(0), ...u32(offset), ...name]);
  }
  final start = body.length;
  final entries = directory.toBytes();
  body
    ..add(entries)
    ..add([...u32(0x06054B50), ...u16(0), ...u16(0), ...u16(files.length),
      ...u16(files.length), ...u32(entries.length), ...u32(start), ...u16(0)]);
  return body.toBytes();
}
