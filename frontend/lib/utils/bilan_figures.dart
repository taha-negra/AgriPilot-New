import '../services/economic_margin_api.dart';
import '../widgets/cost_parts_bar.dart';
import 'format_helpers.dart';

/// Ce que l'écran du bilan et son PDF écrivent de la même façon.

/// « Du 1er mars 2026 au 20 septembre 2026. Clôturée le 25 septembre 2026. »
String bilanPeriod(EconomicFinalBilan bilan) {
  final start = DateTime.tryParse(bilan.dateDebut ?? '');
  final end = DateTime.tryParse(bilan.dateFin ?? bilan.dateCloture ?? '');
  final closure = DateTime.tryParse(bilan.dateCloture ?? '');
  return [
    if (start != null && end != null)
      'Du ${longDate(start)} au ${longDate(end)}.',
    if (closure != null) 'Clôturée le ${longDate(closure)}.',
  ].join(' ');
}

/// Recettes, charges et marge : intitulé, montant, précision.
List<({String label, double amount, String? note})> bilanResult(
  EconomicFinalBilan bilan,
) {
  final summary = bilan.summary;
  final net = summary.completeMargin;
  final margin = net ?? summary.marginAfterSalesCharges;
  final surface = bilan.surface ?? 0;
  return [
    (
      label: 'Recettes',
      amount: summary.revenue,
      note: countLabel(summary.salesCount, 'vente'),
    ),
    (
      label: 'Charges',
      amount: summary.totalCost ?? summary.directCosts + summary.salesCharges,
      note: countLabel(summary.operationsCount, 'opération'),
    ),
    (
      label: net == null ? 'Marge après frais de vente' : 'Marge nette',
      amount: margin,
      note: surface > 0
          ? '${formatMoney(margin / surface, decimals: 0)}/ha'
          : null,
    ),
  ];
}

List<CostPart> bilanCostParts(EconomicFinalBilanCharges charges) => CostPart.of(
  inputs: charges.intrants,
  fuel: charges.fuel,
  equipment: charges.equipment,
  labor: charges.occasionalLabor + (charges.permanentLabor ?? 0),
  other: charges.others + charges.salesCharges,
  otherLabel: charges.others == 0
      ? 'Frais de vente'
      : 'Autres et frais de vente',
);

/// Ce qui a été récolté, vendu, et à quel prix. Vide sans récolte.
List<(String, String)> bilanHarvest(EconomicFinalBilan bilan) {
  final production = bilan.production;
  final unit = production.unit ?? 'kg';
  final harvested = production.harvestedQuantity ?? 0;
  final remaining = production.remainingQuantity ?? 0;
  final surface = bilan.surface ?? 0;
  final totalCost = bilan.summary.totalCost;
  if (harvested <= 0) return const [];
  return [
    ('Quantité récoltée', '${formatQuantity(harvested)} $unit'),
    if (unit == 'kg' && surface > 0)
      ('Rendement', '${formatNumber(harvested / 1000 / surface)} t/ha'),
    (
      'Quantité vendue',
      '${formatQuantity(production.soldQuantity ?? 0)} $unit',
    ),
    if (remaining > 0) ('Reste en stock', '${formatQuantity(remaining)} $unit'),
    if (production.averageSalePrice != null)
      (
        'Prix de vente moyen',
        '${formatMoney(production.averageSalePrice, decimals: 2)}/$unit',
      ),
    if (totalCost != null)
      (
        'Charges par $unit récolté',
        '${formatMoney(totalCost / harvested, decimals: 2)}/$unit',
      ),
  ];
}
