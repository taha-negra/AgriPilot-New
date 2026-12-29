import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Une action d'[AgriRowMenu].
class AgriRowAction {
  const AgriRowAction(this.label, this.onPressed, {this.danger = false});

  final String label;
  final VoidCallback onPressed;

  /// Action qui retire ou désactive l'élément.
  final bool danger;
}

/// Actions secondaires d'une ligne, rangées derrière trois points.
class AgriRowMenu extends StatelessWidget {
  const AgriRowMenu(this.actions, {super.key});

  final List<AgriRowAction> actions;

  /// Bouton de bout de ligne sur téléphone : assez haut pour le doigt, sans
  /// prendre sur le texte.
  static final tightStyle = IconButton.styleFrom(
    minimumSize: const Size(40, 44),
    padding: EdgeInsets.zero,
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Autres actions',
      style: AppSpacing.isPhone(context) ? tightStyle : null,
      icon: const Icon(Icons.more_vert, size: 20),
      iconColor: AppColors.textSecondary,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        for (final action in actions)
          PopupMenuItem(
            value: action.onPressed,
            child: Text(
              action.label,
              style: action.danger
                  ? const TextStyle(color: AppColors.error)
                  : null,
            ),
          ),
      ],
    );
  }
}
