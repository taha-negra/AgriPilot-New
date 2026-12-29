import 'package:flutter/material.dart';

import '../models/farm_parcel.dart';
import '../services/operation_api.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/agri_tabs.dart';
import '../widgets/cost_parts_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/agri_fade.dart';

/// Où part l'argent d'une parcelle : par type de charge, puis par opération.
class CostDistributionScreen extends StatefulWidget {
  const CostDistributionScreen({
    super.key,
    required this.operations,
    required this.parcel,
  });

  final List<OperationCost> operations;
  final FarmParcel parcel;

  @override
  State<CostDistributionScreen> createState() => _CostDistributionScreenState();
}

class _CostDistributionScreenState extends State<CostDistributionScreen> {
  int _tab = 0;

  late final _parts = _partsOf(widget.operations)
    ..removeWhere((part) => part.amount <= 0)
    ..sort((a, b) => b.amount.compareTo(a.amount));

  /// Les opérations de même nom comptent ensemble.
  late final _groups = _groupByName(widget.operations);

  double get _total => _sum(widget.operations, (item) => item.totalCost);

  void _openPart(CostPart part) {
    final amountOf = _amountOf(part.label);
    final operations = [
      for (final operation in widget.operations)
        if (amountOf(operation) > 0) operation,
    ]..sort((a, b) => amountOf(b).compareTo(amountOf(a)));
    showAgriSheet<void>(
      context,
      builder: (_) => AgriSheet(
        title: part.label,
        subtitle:
            '${_percent(part.amount, _total)} du coût de ${widget.parcel.name}',
        children: [
          AgriPanel(
            children: [
              AgriValueRow('Total', formatMoney(part.amount), strong: true),
            ],
          ),
          AgriPanel(
            children: [
              for (final operation in operations)
                _ShareRow(
                  label: operation.name,
                  detail: formatDateFr(operation.date),
                  amount: amountOf(operation),
                  total: part.amount,
                  largest: amountOf(operations.first),
                  color: part.color,
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _openGroup(_Group group) {
    final parts = _partsOf(group.operations);
    final byDate = [...group.operations]
      ..sort((a, b) => b.date.compareTo(a.date));
    showAgriSheet<void>(
      context,
      builder: (_) => AgriSheet(
        title: group.name,
        subtitle:
            '${_percent(group.amount, _total)} du coût de ${widget.parcel.name}',
        children: [
          AgriPanel(
            children: [
              AgriValueRow('Total', formatMoney(group.amount), strong: true),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CostPartsBar(parts: parts),
                    const SizedBox(height: 5),
                    CostPartsLegend(parts: parts),
                  ],
                ),
              ),
            ],
          ),
          AgriPanel(
            children: [
              for (final operation in byDate)
                AgriValueRow(
                  'Le ${formatDateFr(operation.date)}',
                  formatMoney(operation.totalCost),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: AgriPageBody(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Répartition des coûts',
              subtitle: widget.parcel.name,
            ),
            Expanded(
              child: total <= 0
                  ? const EmptyState(
                      icon: Icons.donut_small_outlined,
                      title: 'Aucun coût pour le moment',
                      subtitle:
                          'La répartition s’affichera dès la première opération réalisée avec un coût.',
                    )
                  : ListView(
                      padding: AppSpacing.page,
                      children: [
                        const Text(
                          'Coût total',
                          style: AppTextStyles.bodyMedium,
                        ),
                        Text(
                          formatMoney(total),
                          style: AppTextStyles.displayMedium,
                        ),
                        const SizedBox(height: 14),
                        CostPartsBar(parts: _parts),
                        const SizedBox(height: 24),
                        AgriTabs(
                          tabs: [
                            const AgriTab('Par type de charge'),
                            AgriTab('Par opération', count: _groups.length),
                          ],
                          selected: _tab,
                          onSelect: (tab) => setState(() => _tab = tab),
                        ),
                        const SizedBox(height: 16),
                        AgriFade(
                          step: _tab,
                          slides: true,
                          child: AgriPanel(
                            children: [
                              if (_tab == 0)
                                for (final part in _parts)
                                  _ShareRow(
                                    label: part.label,
                                    amount: part.amount,
                                    total: total,
                                    largest: _parts.first.amount,
                                    color: part.color,
                                    onTap: () => _openPart(part),
                                  )
                              else
                                for (final group in _groups)
                                  _ShareRow(
                                    label: group.name,
                                    detail: group.operations.length == 1
                                        ? null
                                        : countLabel(
                                            group.operations.length,
                                            'opération',
                                          ),
                                    amount: group.amount,
                                    total: total,
                                    largest: _groups.first.amount,
                                    color: AppColors.primary,
                                    onTap: () => _openGroup(group),
                                  ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

typedef _Group = ({String name, double amount, List<OperationCost> operations});

double _sum(
  Iterable<OperationCost> operations,
  double Function(OperationCost operation) amountOf,
) => operations.fold(0, (sum, operation) => sum + amountOf(operation));

List<CostPart> _partsOf(List<OperationCost> operations) => CostPart.of(
  inputs: _sum(operations, (item) => item.intrantCost),
  fuel: _sum(operations, (item) => item.fuelCost),
  equipment: _sum(operations, (item) => item.equipmentCost),
  labor: _sum(operations, (item) => item.laborCost),
  other: _sum(operations, (item) => item.otherCost),
);

/// Ce qu'un poste prend dans une opération.
double Function(OperationCost operation) _amountOf(String label) =>
    (operation) =>
        _partsOf([operation]).firstWhere((part) => part.label == label).amount;

List<_Group> _groupByName(List<OperationCost> operations) {
  final byName = <String, List<OperationCost>>{};
  for (final operation in operations) {
    if (operation.totalCost > 0) {
      byName.putIfAbsent(operation.name, () => []).add(operation);
    }
  }
  return [
    for (final MapEntry(key: name, value: group) in byName.entries)
      (
        name: name,
        amount: _sum(group, (item) => item.totalCost),
        operations: group,
      ),
  ]..sort((a, b) => b.amount.compareTo(a.amount));
}

String _percent(double amount, double total) =>
    '${formatNumber(amount / total * 100, decimals: 0)} %';

/// Une part du total : son montant, et une barre pour la comparer aux autres.
class _ShareRow extends StatelessWidget {
  const _ShareRow({
    required this.label,
    this.detail,
    required this.amount,
    required this.total,
    required this.largest,
    required this.color,
    this.onTap,
  });

  final String label;
  final String? detail;
  final double amount;
  final double total;

  /// Montant qui remplit la barre.
  final double largest;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 13, onTap == null ? 16 : 10, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: label,
                            style: AppTextStyles.titleSmall,
                            children: [
                              if (detail != null)
                                TextSpan(
                                  text: '  $detail',
                                  style: AppTextStyles.bodySmall,
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        formatMoney(amount, decimals: 0),
                        style: AppTextStyles.figure.copyWith(fontSize: 15),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(
                          _percent(amount, total),
                          textAlign: TextAlign.end,
                          style: AppTextStyles.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(
                      height: 6,
                      child: ColoredBox(
                        color: AppColors.background,
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (amount / largest).clamp(0.01, 1),
                          child: ColoredBox(color: color),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              const Icon(Icons.chevron_right, color: AppColors.muted, size: 22),
            ],
          ],
        ),
      ),
    );
  }
}
