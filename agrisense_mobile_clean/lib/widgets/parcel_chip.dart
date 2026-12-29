import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Filtre par parcelle : vignette de la parcelle et nom.
class ParcelChip extends StatelessWidget {
  const ParcelChip({
    super.key,
    required this.leading,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// Premier choix de la rangée : aucune parcelle en particulier.
  const ParcelChip.all({super.key, required this.selected, required this.onTap})
    : leading = const Icon(Icons.grid_view_rounded, size: 20),
      label = 'Toutes les parcelles';

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.white : AppColors.primaryDark;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? AppColors.primaryDark : AppColors.white,
          foregroundColor: foreground,
          iconColor: foreground,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
        ),
        child: Row(children: [leading, const SizedBox(width: 10), Text(label)]),
      ),
    );
  }
}
