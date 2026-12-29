import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/economic_margin_api.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../agri_panel.dart';
import '../parcel_plan/parcel_thumbnail.dart';

const _revenueColor = AppColors.primary;
const _chargesColor = AppColors.costFuel;

/// Légende commune aux barres de recettes et de charges.
class MarginLegend extends StatelessWidget {
  const MarginLegend({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Wrap(
        spacing: 18,
        runSpacing: 6,
        children: [
          _LegendItem('Recettes', _revenueColor),
          _LegendItem('Charges', _chargesColor),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem(this.label, this.color);

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.text),
        ),
      ],
    );
  }
}

/// Une ligne de résultat : parcelle ou année, sa marge, ses deux barres.
class MarginRow extends StatelessWidget {
  const MarginRow({
    super.key,
    this.leading,
    required this.title,
    required this.margin,
    this.marginLabel = 'de marge',
    required this.revenue,
    required this.charges,
    required this.highest,
    this.onTap,
    this.actions = const [],
  });

  /// Résultat d'une parcelle, avec sa silhouette.
  factory MarginRow.parcel({
    required EconomicParcelMargin row,
    required double highest,
    VoidCallback? onTap,
    List<Widget> actions = const [],
  }) {
    return MarginRow(
      leading: ParcelThumbnail(
        parcelId: row.parcelId,
        parcelName: row.parcelName,
        size: 36,
      ),
      title: Text(row.parcelName, style: AppTextStyles.titleSmall),
      margin: row.margin,
      marginLabel: row.completeMargin == null ? 'marge brute' : 'marge nette',
      revenue: row.revenue,
      charges: row.deductedCharges,
      highest: highest,
      onTap: onTap,
      actions: actions,
    );
  }

  final Widget? leading;
  final Widget title;
  final double margin;

  /// Écrit sous le montant, sauf en cas de perte.
  final String marginLabel;
  final double revenue;
  final double charges;

  /// Montant qui occupe toute la largeur : le même pour toutes les lignes.
  final double highest;
  final VoidCallback? onTap;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, actions.isEmpty ? 14 : 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                Expanded(child: title),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatMoney(margin.abs(), decimals: 0),
                      style: AppTextStyles.figure.copyWith(
                        fontSize: 15,
                        color: margin < 0 ? AppColors.error : AppColors.text,
                      ),
                    ),
                    Text(
                      margin < 0 ? 'de perte' : marginLabel,
                      style: AppTextStyles.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            _AmountBar(
              label: 'Recettes',
              amount: revenue,
              highest: highest,
              color: _revenueColor,
            ),
            const SizedBox(height: 4),
            _AmountBar(
              label: 'Charges',
              amount: charges,
              highest: highest,
              color: _chargesColor,
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(spacing: 4, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

class _AmountBar extends StatelessWidget {
  const _AmountBar({
    required this.label,
    required this.amount,
    required this.highest,
    required this.color,
  });

  final String label;
  final double amount;
  final double highest;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final value = formatNumber(amount, decimals: 0);
    return Tooltip(
      message: '$label : $value $moneySymbol',
      child: Semantics(
        label: '$label $value $moneySymbol',
        excludeSemantics: true,
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (amount / math.max(1, highest)).clamp(
                    0.004,
                    1.0,
                  ),
                  child: _Bar(color: color),
                ),
              ),
            ),
            SizedBox(
              width: 70,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: AppTextStyles.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.color, this.floating = false});

  final Color color;

  /// Barre qui ne part pas du bord gauche : ses deux bouts sont arrondis.
  final bool floating;

  @override
  Widget build(BuildContext context) {
    const radius = Radius.circular(3);
    return Container(
      height: 12,
      decoration: BoxDecoration(
        color: color,
        borderRadius: floating
            ? const BorderRadius.all(radius)
            : const BorderRadius.horizontal(right: radius),
      ),
    );
  }
}

/// Ce qui reste des recettes après chaque charge, jusqu'à la marge.
///
/// Chaque charge part de l'endroit où la précédente s'arrête.
class MarginCascade extends StatelessWidget {
  const MarginCascade({super.key, required this.margin});

  final EconomicParcelMargin margin;

  List<_CascadeStep> get _steps {
    final isNet = margin.completeMargin != null;
    final steps = [
      _CascadeStep(
        'Recettes',
        0,
        margin.revenue,
        margin.revenue,
        _revenueColor,
      ),
    ];
    var rest = margin.revenue;
    void deduct(String label, double amount) {
      steps.add(
        _CascadeStep(label, rest - amount, rest, -amount, _chargesColor),
      );
      rest -= amount;
    }

    deduct('Charges variables', margin.directCosts);
    if (isNet) {
      deduct('Charges de vente', margin.chargesVente);
      deduct('Charges fixes', margin.fixedCosts ?? 0);
    }
    final result = margin.margin;
    return [
      ...steps,
      _CascadeStep(
        isNet ? 'Marge nette' : 'Marge brute',
        math.min(0, result),
        math.max(0, result),
        result,
        result < 0 ? AppColors.error : AppColors.primaryDark,
        isResult: true,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final low = steps.fold<double>(0, (low, step) => math.min(low, step.from));
    final high = steps.fold<double>(1, (high, step) => math.max(high, step.to));
    return AgriPanel(
      children: [
        for (final step in steps) _CascadeRow(step: step, low: low, high: high),
      ],
    );
  }
}

class _CascadeStep {
  const _CascadeStep(
    this.label,
    this.from,
    this.to,
    this.amount,
    this.color, {
    this.isResult = false,
  });

  final String label;
  final double from;
  final double to;
  final double amount;
  final Color color;
  final bool isResult;
}

class _CascadeRow extends StatelessWidget {
  const _CascadeRow({
    required this.step,
    required this.low,
    required this.high,
  });

  final _CascadeStep step;
  final double low;
  final double high;

  @override
  Widget build(BuildContext context) {
    final sign = step.amount < 0 ? '−' : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  step.label,
                  style: step.isResult
                      ? AppTextStyles.titleMedium
                      : AppTextStyles.titleSmall,
                ),
              ),
              Text(
                '$sign${formatMoney(step.amount.abs(), decimals: 0)}',
                style: AppTextStyles.figure.copyWith(
                  fontSize: step.isResult ? 18 : 15,
                  color: step.isResult && step.amount < 0
                      ? AppColors.error
                      : AppColors.text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = constraints.maxWidth / (high - low);
              final start = (step.from - low) * scale;
              return Padding(
                padding: EdgeInsets.only(
                  left: math.min(start, constraints.maxWidth - 2),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: math.max(2, (step.to - step.from) * scale),
                    child: _Bar(color: step.color, floating: start > 0.5),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
