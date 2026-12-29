import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

/// En-tête d'une fiche (ouvrier, équipement, parcelle) : vignette, nom, détail.
class DetailHeader extends StatelessWidget {
  const DetailHeader({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    // Sur téléphone, le statut passe sous le nom au lieu de le serrer.
    final below = trailing != null && AppSpacing.isPhone(context);
    return Row(
      crossAxisAlignment: below
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        leading,
        SizedBox(width: below ? 14 : 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.headlineMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: AppTextStyles.bodyMedium),
              if (below) ...[const SizedBox(height: 8), trailing!],
            ],
          ),
        ),
        if (trailing != null && !below) ...[
          const SizedBox(width: 12),
          trailing!,
        ],
      ],
    );
  }
}

/// Ligne d'une fiche : intitulé à gauche, valeur à droite.
///
/// À placer dans un `AgriPanel`, qui sépare les lignes par un filet. Une valeur
/// longue passe sous l'intitulé.
class DetailInfoRow extends StatelessWidget {
  const DetailInfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.valueColor,
  });

  static const _longValue = 34;

  final IconData icon;
  final String label;
  final String value;

  /// Remplace la valeur, par exemple par une pastille d'état.
  final Widget? trailing;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final isLong = trailing == null && value.length > _longValue;
    final valueStyle = AppTextStyles.titleSmall.copyWith(color: valueColor);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 14),
          if (isLong)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTextStyles.bodyMedium),
                  const SizedBox(height: 2),
                  Text(value, style: valueStyle),
                ],
              ),
            )
          else
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                runSpacing: 2,
                children: [
                  Text(label, style: AppTextStyles.bodyMedium),
                  trailing ?? Text(value, style: valueStyle),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// État (Bon, Moyen, Actif…) précédé d'un point de couleur.
class DetailStateBadge extends StatelessWidget {
  const DetailStateBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(label, style: AppTextStyles.titleSmall),
      ],
    );
  }
}
