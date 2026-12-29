import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'agri_section_header.dart';

/// Panneau blanc qui regroupe des lignes séparées par un filet.
///
/// Il remplace les piles de cartes : les éléments d'une même liste restent dans
/// un seul cadre.
class AgriPanel extends StatelessWidget {
  const AgriPanel({super.key, required this.children, this.dividerIndent = 0});

  final List<Widget> children;

  /// Retrait du filet, pour l'aligner sur le texte des lignes.
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i += 1) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: dividerIndent),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Entrée d'un menu de module : pictogramme, intitulé, explication.
class AgriMenuRow extends StatelessWidget {
  const AgriMenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  /// Retrait à donner au [AgriPanel] qui contient ces lignes.
  static const textIndent = 54.0;

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.titleSmall),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: AppTextStyles.bodySmall),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.muted, size: 22),
          ],
        ),
      ),
    );
  }
}

/// Ligne d'un [AgriPanel] : intitulé à gauche, valeur à droite.
///
/// Si les deux ne tiennent pas côte à côte, l'intitulé passe sur deux lignes et
/// la valeur reste à droite, alignée avec les autres.
class AgriValueRow extends StatelessWidget {
  const AgriValueRow(
    this.label,
    this.value, {
    super.key,
    this.valueColor,
    this.strong = false,
  });

  final String label;
  final String value;
  final Color? valueColor;

  /// Résultat du panneau, écrit plus gros que les autres lignes.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Table(
        columnWidths: {
          0: const FlexColumnWidth(),
          // L'intitulé garde sa place, mais un montant ne se coupe jamais.
          1: MinColumnWidth(
            const IntrinsicColumnWidth(),
            FractionColumnWidth(value.contains(' ') ? 0.6 : 0.8),
          ),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  label,
                  style: strong
                      ? AppTextStyles.titleMedium
                      : AppTextStyles.bodyMedium,
                ),
              ),
              Text(
                value,
                textAlign: TextAlign.end,
                style:
                    (strong
                            ? AppTextStyles.figure.copyWith(fontSize: 18)
                            : AppTextStyles.titleSmall)
                        .copyWith(color: valueColor),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Titre placé au-dessus d'un [AgriPanel], avec un total ou un compte à droite.
class AgriPanelTitle extends StatelessWidget {
  const AgriPanelTitle(this.title, {super.key, this.detail});

  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) =>
      AgriSectionHeader(title: title, detail: detail);
}
