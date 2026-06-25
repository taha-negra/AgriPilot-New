import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_decorations.dart';
import '../theme/app_spacing.dart';

/// Carte avec un dégradé vert agricole subtil.
/// Idéale pour les hero cards, résumés de stats, ou CTA importants.
class AgriGradientCard extends StatelessWidget {
  const AgriGradientCard({
    super.key,
    this.child,
    this.padding,
    this.margin,
    this.onTap,
    this.borderRadius,
    this.gradientColors,
  });

  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final double? borderRadius;
  final List<Color>? gradientColors;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? AppSpacing.cardRadius;
    final decoration = AppDecorations.gradientCard(
      colors: gradientColors ?? AppColors.gradientPrimary,
      radius: radius,
    );

    final content = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.cardPadding),
      child: child,
    );

    if (onTap != null) {
      return Padding(
        padding: margin ?? EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(radius),
            child: Ink(decoration: decoration, child: content),
          ),
        ),
      );
    }

    return Container(margin: margin, decoration: decoration, child: content);
  }
}
