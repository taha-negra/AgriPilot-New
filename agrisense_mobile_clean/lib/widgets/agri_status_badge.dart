import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Niveaux semantiques d'un badge de statut.
enum AgriBadgeTone { success, info, warning, danger, neutral, primary }

/// Badge pillule colorée affichant un statut court, avec icône optionnelle.
///
/// Exemples d'usage :
/// ```dart
/// AgriStatusBadge(label: 'En cours', tone: AgriBadgeTone.info)
/// AgriStatusBadge(label: 'Réalisée', tone: AgriBadgeTone.success, icon: Icons.check_circle)
/// AgriStatusBadge(label: 'À faire', tone: AgriBadgeTone.warning)
/// AgriStatusBadge(label: 'Hors fenêtre', tone: AgriBadgeTone.danger)
/// ```
class AgriStatusBadge extends StatelessWidget {
  const AgriStatusBadge({
    super.key,
    required this.label,
    this.tone = AgriBadgeTone.neutral,
    this.icon,
    this.compact = false,
  });

  final String label;
  final AgriBadgeTone tone;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = _palette(tone);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: foreground, size: compact ? 12 : 14),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: compact ? 10 : 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }

  (Color, Color) _palette(AgriBadgeTone tone) {
    switch (tone) {
      case AgriBadgeTone.success:
        return (AppColors.successLight, AppColors.success);
      case AgriBadgeTone.info:
        return (AppColors.infoLight, AppColors.info);
      case AgriBadgeTone.warning:
        return (AppColors.warningLight, AppColors.warning);
      case AgriBadgeTone.danger:
        return (AppColors.errorLight, AppColors.error);
      case AgriBadgeTone.primary:
        return (AppColors.primaryLight, AppColors.primaryDark);
      case AgriBadgeTone.neutral:
        return (AppColors.surface, AppColors.muted);
    }
  }
}
