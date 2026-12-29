import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/material_visual.dart';

/// Dessin d'un matériel, choisi d'après son type et sa famille.
class MaterialIcon extends StatelessWidget {
  const MaterialIcon({
    super.key,
    required this.name,
    required this.family,
    this.size = 40,
  });

  final String name;
  final String family;
  final double size;

  @override
  Widget build(BuildContext context) {
    final visual = resolveMaterialVisual(referenceName: name, family: family);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.chipRadius),
      ),
      child: Icon(visual.icon, color: AppColors.primary, size: size * 0.55),
    );
  }
}
