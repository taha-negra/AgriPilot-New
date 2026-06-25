import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Chip "info" sous forme de petit container arrondi avec icone + valeur.
///
/// Inspire des chips meteo "24 Km/h", "89% Humidite", "Rainy" des maquettes.
/// Fond semi-transparent par defaut, supporte un mode sombre pour fonds verts.
class AgriInfoChip extends StatelessWidget {
  const AgriInfoChip({
    super.key,
    required this.icon,
    required this.label,
    this.iconColor,
    this.onDark = false,
  });

  final IconData icon;
  final String label;
  final Color? iconColor;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final bg = onDark
        ? Colors.white.withValues(alpha: 0.16)
        : AppColors.surface;
    final textColor = onDark ? Colors.white : AppColors.text;
    final iconC = iconColor ?? (onDark ? Colors.white : AppColors.primaryDark);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: onDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.25))
            : Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconC, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: textColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}
