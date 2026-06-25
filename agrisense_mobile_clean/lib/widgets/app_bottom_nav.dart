import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';

/// Barre de navigation inferieure stylisee.
///
/// - Carte blanche flottante avec ombre douce et coins arrondis
/// - Onglet actif : pill horizontale verte avec icone blanche + label
/// - Onglet inactif : icone seule grisee, taille reduite
/// - Tap : ripple + animation de l'indicateur (transition fluide)
///
/// Inspire des maquettes EcoFarm / FarmShop : focus visuel sur l'onglet actif.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, this.activeIndex = 0, this.onTap});

  final int activeIndex;
  final ValueChanged<int>? onTap;

  static const _items = <_NavItemData>[
    _NavItemData(Icons.home_rounded, 'Accueil'),
    _NavItemData(Icons.dashboard_customize_rounded, 'Bilan'),
    _NavItemData(Icons.agriculture_rounded, 'Cultures'),
    _NavItemData(Icons.wb_sunny_rounded, 'Météo'),
    _NavItemData(Icons.payments_rounded, 'Économie'),
    _NavItemData(Icons.smart_toy_rounded, 'Assistant'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppShadows.lg,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          for (var index = 0; index < _items.length; index += 1)
            Expanded(
              child: _NavSlot(
                data: _items[index],
                active: index == activeIndex,
                onTap: () => _handleTap(context, index),
              ),
            ),
        ],
      ),
    );
  }

  void _handleTap(BuildContext context, int index) {
    final handler = onTap;
    if (handler != null) {
      handler(index);
      return;
    }
    if (index == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${_items[index].label} sera ajouté prochainement'),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData(this.icon, this.label);
  final IconData icon;
  final String label;
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.data,
    required this.active,
    required this.onTap,
  });

  final _NavItemData data;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: data.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showLabel = active && constraints.maxWidth >= 68;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding: EdgeInsets.symmetric(
                  horizontal: showLabel ? 10 : 8,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  gradient: active
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.primary, AppColors.primaryDark],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      data.icon,
                      color: active ? Colors.white : AppColors.muted,
                      size: active ? 22 : 24,
                    ),
                    if (showLabel) ...[
                      const SizedBox(width: 5),
                      Flexible(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            data.label,
                            key: ValueKey(data.label),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
