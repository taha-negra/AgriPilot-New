import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';

/// Tuile metric : icone colore dans un cercle + label + valeur en gras.
///
/// Inspire des grilles "Water Depth 72% / Plant Health 89% / Soil Quality 88%"
/// des maquettes EcoFarm.
///
/// S'utilise idealement dans un `GridView.count(crossAxisCount: 2)` ou une
/// `Row` de 4 elements en `Expanded`.
class AgriMetricTile extends StatelessWidget {
  const AgriMetricTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color,
    this.progress,
    this.compact = false,
  });

  /// Icone affichee dans la pastille
  final IconData icon;

  /// Texte du libellé (ex: "Humidité du sol")
  final String label;

  /// Valeur affichée en gras (ex: "78%", "+23°C")
  final String value;

  /// Couleur du cercle d'icône (par défaut, vert primaire)
  final Color? color;

  /// Si renseigné entre 0 et 1, affiche une mini barre de progression
  final double? progress;

  /// Mode compact réduit padding et taille de l'icône
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? AppColors.primary;
    final radius = compact ? 12.0 : 16.0;
    final iconSize = compact ? 18.0 : 22.0;
    final circleSize = compact ? 34.0 : 42.0;

    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: AppShadows.sm,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: circleSize,
            height: circleSize,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: accent, size: iconSize),
          ),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.muted,
                    fontSize: compact ? 10.5 : 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: compact ? 14 : 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (progress != null) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: accent.withValues(alpha: 0.12),
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
