import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';

/// Selecteur d'onglet en forme de pillule horizontale.
///
/// L'onglet selectionne reçoit un fond vert plein + ombre portee colore,
/// avec une transition de 200 ms quand on change. Les onglets inactifs sont
/// transparents avec un texte gris.
///
/// Inspire des selecteurs Farming/Nursery et Regular/Shariah des maquettes.
class AgriTabSwitcher extends StatelessWidget {
  const AgriTabSwitcher({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i += 1)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: i == selectedIndex ? AppColors.primary : null,
                    borderRadius: BorderRadius.circular(36),
                    boxShadow: i == selectedIndex
                        ? [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: TextStyle(
                      color: i == selectedIndex
                          ? Colors.white
                          : AppColors.textSecondary,
                      fontWeight: i == selectedIndex
                          ? FontWeight.w800
                          : FontWeight.w600,
                      fontSize: 14,
                      letterSpacing: 0,
                    ),
                    child: Text(
                      options[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Variante elevee (ombre + bordure plus douce) pour l'utilisation dans les
/// headers ou sur les fonds colores.
class AgriTabSwitcherCard extends StatelessWidget {
  const AgriTabSwitcherCard({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(40),
        boxShadow: AppShadows.md,
      ),
      child: AgriTabSwitcher(
        options: options,
        selectedIndex: selectedIndex,
        onChanged: onChanged,
      ),
    );
  }
}
