import 'package:flutter/material.dart';

import '../../services/economic_margin_api.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../agri_panel.dart';

/// Le calcul ligne par ligne, des ventes jusqu'à la marge nette.
class MarginStatement extends StatelessWidget {
  const MarginStatement({
    super.key,
    required this.salesCount,
    required this.revenue,
    required this.inputs,
    required this.occasionalLabor,
    required this.fuel,
    required this.equipment,
    required this.others,
    required this.directCosts,
    required this.grossMargin,
    required this.salesCharges,
    required this.permanentLabor,
    required this.netMargin,
  });

  MarginStatement.parcel(EconomicParcelMargin margin, {super.key})
    : salesCount = margin.salesCount,
      revenue = margin.revenue,
      inputs = margin.costBreakdown.intrants,
      occasionalLabor = margin.costBreakdown.occasionalLabor,
      fuel = margin.costBreakdown.fuel,
      equipment = margin.costBreakdown.equipment,
      others = margin.costBreakdown.others,
      directCosts = margin.directCosts,
      grossMargin = margin.grossMargin,
      salesCharges = margin.chargesVente,
      permanentLabor = margin.fixedCosts,
      netMargin = margin.completeMargin;

  MarginStatement.closedCampaign(EconomicFinalBilan bilan, {super.key})
    : salesCount = bilan.summary.salesCount,
      revenue = bilan.summary.revenue,
      inputs = bilan.chargeSummary.intrants,
      occasionalLabor = bilan.chargeSummary.occasionalLabor,
      fuel = bilan.chargeSummary.fuel,
      equipment = bilan.chargeSummary.equipment,
      others = bilan.chargeSummary.others,
      directCosts = bilan.summary.directCosts,
      grossMargin = bilan.summary.grossMargin,
      salesCharges = bilan.summary.salesCharges,
      permanentLabor = bilan.chargeSummary.permanentLabor,
      netMargin = bilan.summary.completeMargin;

  final int salesCount;
  final double revenue;
  final double inputs;
  final double occasionalLabor;
  final double fuel;
  final double equipment;
  final double others;
  final double directCosts;
  final double grossMargin;
  final double salesCharges;

  /// Inconnue tant que les salaires ne sont pas répartis entre les parcelles.
  final double? permanentLabor;
  final double? netMargin;

  /// Les blocs du calcul, dans l'ordre. Le bilan en PDF reprend les mêmes.
  List<StatementGroup> get groups => [
    StatementGroup(
      title: 'Recettes',
      total: revenue,
      rows: [(countLabel(salesCount, 'vente'), revenue)],
    ),
    StatementGroup(
      sign: '−',
      title: 'Charges variables',
      total: directCosts,
      rows: [
        ('Intrants', inputs),
        ('Main-d’œuvre occasionnelle', occasionalLabor),
        ('Carburant', fuel),
        ('Équipement', equipment),
        if (others != 0) ('Autres', others),
      ],
    ),
    StatementGroup(title: 'Marge brute', total: grossMargin, isResult: true),
    StatementGroup(
      sign: '−',
      title: 'Charges de vente',
      total: salesCharges,
      rows: [('Transport, emballage, commission', salesCharges)],
    ),
    StatementGroup(
      sign: '−',
      title: 'Charges fixes',
      total: permanentLabor,
      rows: [('Main-d’œuvre permanente', permanentLabor)],
    ),
    StatementGroup(title: 'Marge nette', total: netMargin, isResult: true),
  ];

  @override
  Widget build(BuildContext context) => AgriPanel(children: groups);
}

/// Un total et les lignes qui le composent.
class StatementGroup extends StatelessWidget {
  const StatementGroup({
    super.key,
    required this.title,
    required this.total,
    this.sign = '',
    this.rows = const [],
    this.isResult = false,
  });

  final String title;
  final double? total;
  final String sign;
  final List<(String, double?)> rows;

  /// Total à afficher, avec son signe. Zéro n'en a pas.
  String get amount => switch (total) {
    null => 'Non disponible',
    0 => formatMoney(0),
    final total => '$sign${formatMoney(total)}',
  };

  /// Une marge : le résultat des lignes du dessus.
  final bool isResult;

  @override
  Widget build(BuildContext context) {
    final total = this.total;
    final style = isResult
        ? AppTextStyles.titleMedium
        : AppTextStyles.titleSmall;
    return Container(
      color: isResult ? AppColors.background : null,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: style)),
              Text(
                amount,
                style: style.copyWith(
                  color: total == null
                      ? AppColors.muted
                      : isResult && total < 0
                      ? AppColors.error
                      : null,
                ),
              ),
            ],
          ),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: AppTextStyles.bodyMedium)),
                  Text(
                    value == null ? '—' : formatMoney(value),
                    style: AppTextStyles.bodyMedium,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
