import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

/// Carte affichée sur l'accueil quand l'exploitation n'a pas encore de parcelle.
/// Propose un bouton pour ouvrir l'écran d'ajout.
class EmptyParcelsCard extends StatelessWidget {
  const EmptyParcelsCard({super.key, required this.onAddParcels});

  final VoidCallback onAddParcels;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primaryDark, width: 1.2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.map_outlined,
            color: AppColors.primaryDark,
            size: 28,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Aucune parcelle trouvée pour cette exploitation.',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleSmall.copyWith(
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Ajoutez vos parcelles pour afficher la carte, les cultures et les statuts techniques.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(height: 1.3),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.icon(
            onPressed: onAddParcels,
            icon: const Icon(Icons.add_location_alt_outlined, size: 18),
            label: const Text('Ajouter des parcelles'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: AppTextStyles.button.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
