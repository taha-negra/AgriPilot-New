import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../theme/app_colors.dart';
import '../utils/bilan_figures.dart';
import '../utils/format_helpers.dart';
import '../utils/french_text.dart';
import '../widgets/margin/margin_statement.dart';
import 'economic_margin_api.dart';

/// Le bilan d'une campagne clôturée en pages A4, avec les chiffres de l'écran :
/// à garder, à imprimer ou à remettre à sa banque ou à son comptable.
Future<Uint8List> buildBilanPdf(
  EconomicFinalBilan bilan, {
  String? farmer,
  DateTime? today,
}) async {
  final regular = await rootBundle.load('assets/fonts/Montserrat-Regular.ttf');
  final semiBold = await rootBundle.load(
    'assets/fonts/Montserrat-SemiBold.ttf',
  );
  final date = formatDateTimeFr(today ?? DateTime.now());
  final document = pw.Document(
    title: 'Bilan de campagne, ${bilan.parcelName}',
    creator: 'ENA-AgriPilot',
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(semiBold),
    ),
  );
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(42, 34, 42, 30),
      header: (_) => _pageHeader(),
      footer: (page) => _pageFooter(
        'Montants en ${_currencyName()}. Établi le $date.',
        'Page ${page.pageNumber} sur ${page.pagesCount}',
      ),
      build: (_) => [
        ..._heading(bilan, farmer),
        _result(bilan),
        for (final warning in bilan.warnings) _warning(warning),
        pw.SizedBox(height: 20),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(flex: 11, child: _statement(bilan)),
            pw.SizedBox(width: 24),
            pw.Expanded(
              flex: 9,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  _costParts(bilan),
                  pw.SizedBox(height: 18),
                  _harvest(bilan),
                ],
              ),
            ),
          ],
        ),
        ..._sales(bilan),
        ..._operations(bilan),
      ],
    ),
  );
  return document.save();
}

/// « Bilan Grand Chemin 2026.pdf », sans signe interdit dans un nom de fichier.
String bilanFileName(EconomicFinalBilan bilan) {
  final year = (bilan.dateFin ?? bilan.dateCloture ?? '').split('-').first;
  final name = 'Bilan ${bilan.parcelName} $year'
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return '$name.pdf';
}

PdfColor _color(Color color) => PdfColor.fromInt(color.toARGB32());

final _ink = _color(AppColors.text);
final _soft = _color(AppColors.textSecondary);
final _line = _color(AppColors.border);
final _green = _color(AppColors.primaryDark);
final _fill = _color(AppColors.background);
final _red = _color(AppColors.error);

pw.TextStyle _text(double size, {bool bold = false, PdfColor? color}) =>
    pw.TextStyle(
      fontSize: size,
      lineSpacing: 2,
      color: color ?? _ink,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );

String _currencyName() =>
    moneySymbol == '€' ? 'euros' : 'dirhams ($moneySymbol)';

/// Montant sans monnaie : le pied de page la donne pour tout le document.
String _amount(double value) =>
    value == 0 ? '–' : formatNumber(value, decimals: 0);

pw.Widget _pageHeader() => pw.Container(
  margin: const pw.EdgeInsets.only(bottom: 18),
  padding: const pw.EdgeInsets.only(bottom: 9),
  decoration: pw.BoxDecoration(
    border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.8)),
  ),
  child: pw.Row(
    children: [
      pw.SvgImage(
        width: 15,
        height: 15,
        svg:
            '<svg viewBox="0 0 24 24"><path fill="#15382D" d="M11 13.2C10.6 8.9 7.6 6.4 2.5 6.5C2.4 11.4 5.5 14.1 11 13.2Z M12.6 11.2C11.9 6.2 15.2 2.9 21.6 3C21.7 9.2 18.4 12.3 12.6 11.2Z M10.8 14.5L12.8 14.5L12.8 21L10.8 21Z"/></svg>',
      ),
      pw.SizedBox(width: 6),
      pw.Text('ENA-AgriPilot', style: _text(11, bold: true, color: _green)),
      pw.Spacer(),
      pw.Text('Bilan de campagne', style: _text(9, color: _soft)),
    ],
  ),
);

pw.Widget _pageFooter(String left, String right) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 14),
  child: pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(left, style: _text(8, color: _soft)),
      pw.Text(right, style: _text(8, color: _soft)),
    ],
  ),
);

List<pw.Widget> _heading(EconomicFinalBilan bilan, String? farmer) => [
  pw.Text(bilan.parcelName, style: _text(21, bold: true, color: _green)),
  pw.SizedBox(height: 5),
  pw.Text(
    [
      ?bilan.culture,
      if (bilan.variety != null) withAccents(bilan.variety!),
      if (bilan.surface != null) formatHectares(bilan.surface),
    ].join(', '),
    style: _text(11),
  ),
  pw.SizedBox(height: 3),
  pw.Text(bilanPeriod(bilan), style: _text(9, color: _soft)),
  if (farmer != null && farmer.trim().isNotEmpty) ...[
    pw.SizedBox(height: 3),
    pw.Text('Exploitant : ${farmer.trim()}', style: _text(9, color: _soft)),
  ],
  pw.SizedBox(height: 16),
];

pw.Widget _result(EconomicFinalBilan bilan) {
  final figures = bilanResult(bilan);
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 13),
    decoration: pw.BoxDecoration(
      color: _fill,
      borderRadius: pw.BorderRadius.circular(6),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (final figure in figures)
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 14),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(figure.label, style: _text(9, color: _soft)),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    formatMoney(figure.amount, decimals: 0),
                    style: _text(
                      15,
                      bold: true,
                      color: figure.amount < 0 ? _red : _green,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(figure.note ?? '', style: _text(9, color: _soft)),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

pw.Widget _warning(String message) => pw.Container(
  margin: const pw.EdgeInsets.only(top: 10),
  padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  decoration: pw.BoxDecoration(
    color: _color(AppColors.warningLight),
    borderRadius: pw.BorderRadius.circular(6),
  ),
  child: pw.Text(message, style: _text(9, color: _color(AppColors.warning))),
);

pw.Widget _title(String title) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 7),
  child: pw.Text(title, style: _text(11, bold: true, color: _green)),
);

pw.Widget _row(
  String label,
  String value, {
  bool bold = false,
  PdfColor? color,
  PdfColor? fill,
}) => pw.Container(
  padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
  decoration: pw.BoxDecoration(
    color: fill,
    border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.6)),
  ),
  child: pw.Row(
    children: [
      pw.Expanded(
        child: pw.Text(
          label,
          style: _text(9, bold: bold, color: bold ? _ink : _soft),
        ),
      ),
      pw.SizedBox(width: 8),
      pw.Text(
        value,
        style: _text(9, bold: bold, color: color),
      ),
    ],
  ),
);

pw.Widget _statement(EconomicFinalBilan bilan) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
  children: [
    _title('Des ventes à la marge nette'),
    for (final group in MarginStatement.closedCampaign(bilan).groups) ...[
      _row(
        group.title,
        group.amount,
        bold: true,
        color: group.isResult && (group.total ?? 0) < 0 ? _red : null,
        fill: group.isResult ? _fill : null,
      ),
      for (final (label, amount) in group.rows)
        _row('   $label', amount == null ? '–' : formatMoney(amount)),
    ],
  ],
);

pw.Widget _costParts(EconomicFinalBilan bilan) {
  final parts = [
    for (final part in bilanCostParts(bilan.chargeSummary))
      if (part.amount > 0) part,
  ];
  final total = parts.fold<double>(0, (sum, part) => sum + part.amount);
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      _title('Répartition des charges'),
      if (total <= 0)
        pw.Text('Aucune charge enregistrée.', style: _text(9, color: _soft))
      else ...[
        pw.SizedBox(
          height: 9,
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              for (final (index, part) in parts.indexed) ...[
                if (index > 0) pw.SizedBox(width: 1.5),
                pw.Expanded(
                  flex: (part.amount / total * 1000).round().clamp(8, 1000),
                  child: pw.Container(color: _color(part.color)),
                ),
              ],
            ],
          ),
        ),
        pw.SizedBox(height: 7),
        for (final part in parts)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
            child: pw.Row(
              children: [
                pw.Container(width: 7, height: 7, color: _color(part.color)),
                pw.SizedBox(width: 6),
                pw.Expanded(
                  child: pw.Text(part.label, style: _text(9, color: _soft)),
                ),
                pw.Text(
                  '${formatNumber(part.amount / total * 100, decimals: 0)} %',
                  style: _text(9),
                ),
              ],
            ),
          ),
      ],
    ],
  );
}

pw.Widget _harvest(EconomicFinalBilan bilan) {
  final figures = bilanHarvest(bilan);
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      _title('Récolte'),
      if (figures.isEmpty)
        pw.Text('Aucune récolte enregistrée.', style: _text(9, color: _soft)),
      for (final (label, value) in figures) _row(label, value),
    ],
  );
}

List<pw.Widget> _sales(EconomicFinalBilan bilan) => [
  if (bilan.sales.isNotEmpty) ...[
    // Le titre ne reste jamais seul en bas d'une page.
    pw.NewPage(freeSpace: 100),
    pw.SizedBox(height: 20),
    _title('Ventes'),
    _table(
      columns: const ['Date', 'Client', 'Quantité', 'Prix', 'Montant'],
      widths: const [16, 34, 20, 18, 18],
      firstNumber: 2,
      rows: [for (final sale in bilan.sales) saleCells(sale)],
      total: ['Total', '', '', '', _amount(bilan.summary.revenue)],
    ),
  ],
];

/// Une vente sans client laisse un tiret, comme un montant nul.
@visibleForTesting
List<String> saleCells(EconomicMarginSaleDetail sale) => [
  formatDateFr(sale.date),
  sale.client ?? '–',
  '${formatQuantity(sale.quantity)} ${sale.unit}',
  formatNumber(sale.unitPrice, decimals: 2),
  _amount(sale.totalAmount),
];

List<pw.Widget> _operations(EconomicFinalBilan bilan) {
  double sum(double Function(EconomicMarginCostDetail cost) read) =>
      bilan.costs.fold(0, (total, cost) => total + read(cost));
  return [
    if (bilan.costs.isNotEmpty) ...[
      // Le titre ne reste jamais seul en bas d'une page.
      pw.NewPage(freeSpace: 100),
      pw.SizedBox(height: 20),
      _title('Opérations'),
      _table(
        columns: const [
          'Date',
          'Opération',
          'Intrants',
          'Équipement',
          'Carburant',
          'Main-d’œuvre',
          'Autres',
          'Total',
        ],
        widths: const [17, 32, 15, 18, 16, 21, 13, 14],
        firstNumber: 2,
        rows: [
          for (final cost in bilan.costs)
            [
              formatDateFr(cost.date),
              withAccents(cost.operation),
              _amount(cost.inputCost),
              _amount(cost.equipmentCost),
              _amount(cost.fuelCost),
              _amount(cost.laborCost),
              _amount(cost.otherCost),
              _amount(cost.totalCost),
            ],
        ],
        total: [
          'Total',
          '',
          _amount(sum((cost) => cost.inputCost)),
          _amount(sum((cost) => cost.equipmentCost)),
          _amount(sum((cost) => cost.fuelCost)),
          _amount(sum((cost) => cost.laborCost)),
          _amount(sum((cost) => cost.otherCost)),
          _amount(sum((cost) => cost.totalCost)),
        ],
      ),
    ],
  ];
}

/// L'en-tête revient en haut de chaque page quand le tableau est long.
pw.Widget _table({
  required List<String> columns,
  required List<double> widths,
  required int firstNumber,
  required List<List<String>> rows,
  required List<String> total,
}) {
  pw.Widget cell(int column, String text, pw.TextStyle style) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4.5),
    child: pw.Text(
      text,
      textAlign: column >= firstNumber ? pw.TextAlign.right : null,
      style: style,
    ),
  );
  pw.TableRow line(
    List<String> values,
    pw.TextStyle style, {
    bool repeat = false,
    PdfColor? fill,
  }) => pw.TableRow(
    repeat: repeat,
    verticalAlignment: pw.TableCellVerticalAlignment.middle,
    decoration: pw.BoxDecoration(
      color: fill,
      border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.6)),
    ),
    children: [
      for (final (column, value) in values.indexed) cell(column, value, style),
    ],
  );

  return pw.Table(
    columnWidths: {
      for (final (column, width) in widths.indexed)
        column: pw.FlexColumnWidth(width),
    },
    children: [
      line(columns, _text(8, color: _soft), repeat: true, fill: _fill),
      for (final row in rows) line(row, _text(8.5)),
      line(total, _text(8.5, bold: true)),
    ],
  );
}
