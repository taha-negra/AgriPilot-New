import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/format_helpers.dart';

/// Un poste de coût et sa couleur, toujours la même dans l'application.
class CostPart {
  const CostPart(this.label, this.amount, this.color);

  final String label;
  final double amount;
  final Color color;

  /// Les cinq postes, dans l'ordre fixe des graphiques.
  static List<CostPart> of({
    required double inputs,
    required double fuel,
    required double equipment,
    required double labor,
    required double other,
    String otherLabel = 'Autres',
  }) {
    return [
      CostPart('Intrants', inputs, AppColors.costInputs),
      CostPart('Carburant', fuel, AppColors.costFuel),
      CostPart('Équipement', equipment, AppColors.costEquipment),
      CostPart('Main-d’œuvre', labor, AppColors.costLabor),
      CostPart(otherLabel, other, AppColors.costOther),
    ];
  }
}

/// Barre découpée selon la part de chaque poste.
class CostPartsBar extends StatelessWidget {
  const CostPartsBar({super.key, required this.parts, this.height = 14});

  final List<CostPart> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final shown = parts.where((part) => part.amount > 0).toList();
    final total = shown.fold<double>(0, (sum, part) => sum + part.amount);
    if (total <= 0) {
      return SizedBox(
        height: height,
        child: const ColoredBox(color: AppColors.background),
      );
    }
    return Semantics(
      label: [
        for (final part in shown)
          '${part.label} ${formatNumber(part.amount / total * 100, decimals: 0)} %',
      ].join(', '),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < shown.length; i += 1) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  flex: (shown[i].amount / total * 1000).round().clamp(8, 1000),
                  child: Tooltip(
                    message:
                        '${shown[i].label} : ${formatMoney(shown[i].amount, decimals: 0)}',
                    child: ColoredBox(color: shown[i].color),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Légende chiffrée d'une [CostPartsBar] : une ligne par poste utilisé.
class CostPartsLegend extends StatelessWidget {
  const CostPartsLegend({super.key, required this.parts});

  final List<CostPart> parts;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _build(
        context,
        // Sans la place d'écrire trois colonnes, la part passe sous le nom.
        shareBelow:
            constraints.maxWidth < MediaQuery.textScalerOf(context).scale(262),
      ),
    );
  }

  Widget _build(BuildContext context, {required bool shareBelow}) {
    final total = parts.fold<double>(0, (sum, part) => sum + part.amount);
    Widget share(CostPart part) => Text(
      '${formatNumber(part.amount / total * 100, decimals: 0)} %',
      textAlign: shareBelow ? TextAlign.start : TextAlign.end,
      style: AppTextStyles.bodySmall,
    );
    return Column(
      children: [
        for (final part in parts)
          if (part.amount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Row(
                children: [
                  Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: part.color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part.label,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.text,
                          ),
                        ),
                        if (shareBelow) share(part),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    formatMoney(part.amount, decimals: 0),
                    style: AppTextStyles.figure.copyWith(fontSize: 15),
                  ),
                  if (!shareBelow) SizedBox(width: 52, child: share(part)),
                ],
              ),
            ),
      ],
    );
  }
}
