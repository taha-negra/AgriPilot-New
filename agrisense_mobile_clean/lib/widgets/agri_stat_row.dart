import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_shadows.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Tuile de statistique individuelle affichant une valeur et un label.
class AgriStatTile extends StatelessWidget {
  const AgriStatTile({
    super.key,
    required this.value,
    required this.label,
    this.icon,
    this.iconColor,
    this.valueStyle,
    this.backgroundColor,
    this.onTap,
  });

  final String value;
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final TextStyle? valueStyle;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.white,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 20, color: iconColor ?? AppColors.primary),
          if (icon != null) const SizedBox(height: 10),
          Text(
            value,
            style:
                valueStyle ??
                AppTextStyles.headlineMedium.copyWith(
                  color: AppColors.text,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppTextStyles.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          child: child,
        ),
      );
    }
    return child;
  }
}

/// Rangée de 2 à 4 tuiles de stats, avec espacement cohérent.
class AgriStatRow extends StatelessWidget {
  const AgriStatRow({
    super.key,
    required this.children,
    this.spacing = AppSpacing.md,
  });

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _intersperse(children, SizedBox(width: spacing)),
    );
  }

  List<Widget> _intersperse(List<Widget> list, Widget separator) {
    if (list.length <= 1) return list;
    final result = <Widget>[list.first];
    for (var i = 1; i < list.length; i++) {
      result.add(separator);
      result.add(Expanded(child: list[i]));
    }
    return result;
  }
}
