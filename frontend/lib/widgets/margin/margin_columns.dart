import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/economic_margin_api.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../agri_panel.dart';
import '../../utils/french_text.dart';

/// Marge brute de chaque parcelle : une colonne au-dessus de la ligne quand
/// elle gagne de l'argent, en dessous quand elle en perd.
class MarginColumns extends StatelessWidget {
  const MarginColumns({super.key, required this.rows, required this.onOpen});

  static const _plotHeight = 170.0;
  static const _labelHeight = 22.0;
  static const _narrowest = 76.0;
  static const _widest = 170.0;

  final List<EconomicParcelMargin> rows;
  final ValueChanged<EconomicParcelMargin> onOpen;

  @override
  Widget build(BuildContext context) {
    final high = rows.fold<double>(0, (v, row) => math.max(v, row.grossMargin));
    final low = rows.fold<double>(0, (v, row) => math.min(v, row.grossMargin));
    final scale = _plotHeight / math.max(1, high - low);
    return AgriPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Marge brute par parcelle, en $moneySymbol',
                style: AppTextStyles.labelLarge,
              ),
              const SizedBox(height: 12),
              if (AppSpacing.isPhone(context))
                for (final row in rows)
                  _MarginLine(
                    row: row,
                    low: low,
                    high: high,
                    onTap: () => onOpen(row),
                  )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width =
                        (constraints.maxWidth / math.max(1, rows.length)).clamp(
                          _narrowest,
                          _widest,
                        );
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final row in rows)
                            SizedBox(
                              width: width,
                              child: _MarginColumn(
                                row: row,
                                above: high * scale + _labelHeight,
                                below: low < 0
                                    ? -low * scale + _labelHeight
                                    : 0,
                                scale: scale,
                                onTap: () => onOpen(row),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MarginColumn extends StatelessWidget {
  const _MarginColumn({
    required this.row,
    required this.above,
    required this.below,
    required this.scale,
    required this.onTap,
  });

  final EconomicParcelMargin row;

  /// Hauteurs réservées au-dessus et en dessous de la ligne zéro.
  final double above;
  final double below;
  final double scale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final margin = row.grossMargin;
    final isLoss = margin < 0;
    final value = SizedBox(
      height: MarginColumns._labelHeight,
      child: Center(
        child: Text(
          formatNumber(margin, decimals: 0),
          maxLines: 1,
          style: AppTextStyles.figure.copyWith(fontSize: 13),
        ),
      ),
    );
    const radius = Radius.circular(3);
    final bar = Container(
      width: 44,
      height: math.max(2, margin.abs() * scale),
      decoration: BoxDecoration(
        color: isLoss ? AppColors.loss : AppColors.primary,
        borderRadius: isLoss
            ? const BorderRadius.vertical(bottom: radius)
            : const BorderRadius.vertical(top: radius),
      ),
    );
    return Semantics(
      button: true,
      label: '${row.parcelName}, ${formatMoney(margin, decimals: 0)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            SizedBox(
              height: above,
              child: isLoss
                  ? null
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [value, bar],
                    ),
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: AppColors.fieldBorder,
            ),
            SizedBox(
              height: below,
              child: isLoss ? Column(children: [bar, value]) : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
              child: Text(
                shortParcelName(row.parcelName),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une parcelle sur téléphone : son nom, sa marge, et une barre à droite de la
/// ligne zéro si elle gagne de l'argent, à gauche si elle en perd.
class _MarginLine extends StatelessWidget {
  const _MarginLine({
    required this.row,
    required this.low,
    required this.high,
    required this.onTap,
  });

  final EconomicParcelMargin row;
  final double low;
  final double high;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final margin = row.grossMargin;
    final isLoss = margin < 0;
    const radius = Radius.circular(3);
    return Semantics(
      button: true,
      label: '${row.parcelName}, ${formatMoney(margin, decimals: 0)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      shortParcelName(row.parcelName),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    formatNumber(margin, decimals: 0),
                    style: AppTextStyles.figure.copyWith(fontSize: 13),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final scale = constraints.maxWidth / math.max(1, high - low);
                  final zero = -low * scale;
                  final length = math.max(2.0, margin.abs() * scale);
                  return SizedBox(
                    height: 12,
                    child: Stack(
                      children: [
                        Positioned(
                          left: isLoss ? zero - length : zero,
                          width: length,
                          top: 0,
                          bottom: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: isLoss
                                  ? AppColors.loss
                                  : AppColors.primary,
                              borderRadius: isLoss
                                  ? const BorderRadius.horizontal(left: radius)
                                  : const BorderRadius.horizontal(
                                      right: radius,
                                    ),
                            ),
                          ),
                        ),
                        if (low < 0)
                          Positioned(
                            left: zero,
                            width: 1,
                            top: 0,
                            bottom: 0,
                            child: const ColoredBox(
                              color: AppColors.fieldBorder,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
