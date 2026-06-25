import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Barre d'en-tête unifiee utilisee par la plupart des ecrans secondaires.
///
/// Par defaut :
/// - Titre centre, taille 22, w900, couleur AppColors.text
/// - Bouton retour `Icons.arrow_back` a gauche
/// - Aucune action a droite (placeholder invisible de 48dp pour preserver le centrage)
///
/// Les variations (profil, titre a gauche, multi-ligne, etc.) sont configurables
/// via les parametres nommes.
class AgriAppBar extends StatelessWidget {
  const AgriAppBar({
    super.key,
    required this.title,
    this.showBack = true,
    this.onBack,
    this.leading,
    this.actions,
    this.trailing,
    this.centerTitle = true,
    this.useFixedSlots = false,
    this.allowMultiLine = false,
    this.fontSize = 22,
    this.fontWeight = FontWeight.w900,
    this.titleColor = AppColors.text,
    this.padding = const EdgeInsets.fromLTRB(8, 10, 14, 4),
  });

  final String title;
  final bool showBack;
  final VoidCallback? onBack;

  /// Remplace entierement le bouton retour si fourni.
  final Widget? leading;

  /// Actions a droite. Si null et [trailing] null, un placeholder invisible
  /// de 48dp est injecte pour preserver le centrage du titre.
  final List<Widget>? actions;

  /// Action unique a droite (alternative plus simple a [actions]).
  final Widget? trailing;

  final bool centerTitle;
  final bool useFixedSlots;
  final bool allowMultiLine;
  final double fontSize;
  final FontWeight fontWeight;
  final Color titleColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final backWidget =
        leading ??
        (showBack
            ? IconButton(
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back),
                color: AppColors.primaryDark,
                tooltip: 'Retour',
              )
            : const SizedBox(width: 48));

    final rightWidget = trailing != null
        ? SizedBox(width: 48, child: trailing)
        : (actions != null && actions!.isNotEmpty)
        ? Row(mainAxisSize: MainAxisSize.min, children: actions!)
        : const SizedBox(width: 48);

    final titleWidget = Text(
      title,
      textAlign: centerTitle ? TextAlign.center : TextAlign.start,
      maxLines: allowMultiLine ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: titleColor,
        fontSize: fontSize,
        fontWeight: fontWeight,
        letterSpacing: 0,
      ),
    );

    if (useFixedSlots) {
      return Padding(
        padding: padding,
        child: Row(
          children: [
            SizedBox(width: 48, child: backWidget),
            Expanded(child: titleWidget),
            rightWidget,
          ],
        ),
      );
    }

    return Padding(
      padding: padding,
      child: Row(
        children: [
          backWidget,
          Expanded(child: titleWidget),
          rightWidget,
        ],
      ),
    );
  }
}
