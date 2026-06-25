import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_shadows.dart';

class AppDecorations {
  AppDecorations._();

  // ─── Radius ───
  static const double radiusSmall = 12;
  static const double radiusMedium = 14;
  static const double radiusLarge = 16;

  // ─── Cards ───
  static BoxDecoration card({Color? color, double radius = radiusLarge}) {
    return BoxDecoration(
      color: color ?? Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.border),
      boxShadow: AppShadows.xs,
    );
  }

  static BoxDecoration cardFilled({Color? color, double radius = radiusLarge}) {
    return BoxDecoration(
      color: color ?? AppColors.surface,
      borderRadius: BorderRadius.circular(radius),
    );
  }

  static BoxDecoration inputField({
    Color? fillColor,
    double radius = radiusMedium,
  }) {
    return BoxDecoration(
      color: fillColor ?? Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.border),
    );
  }

  // ─── Semantic cards ───
  static BoxDecoration warningCard({double radius = radiusLarge}) {
    return BoxDecoration(
      color: AppColors.warningLight,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.warning.withAlpha(60)),
    );
  }

  static BoxDecoration errorCard({double radius = radiusLarge}) {
    return BoxDecoration(
      color: AppColors.errorLight,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.error.withAlpha(60)),
    );
  }

  static BoxDecoration successCard({double radius = radiusLarge}) {
    return BoxDecoration(
      color: AppColors.successLight,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.success.withAlpha(60)),
    );
  }

  static BoxDecoration infoCard({double radius = radiusLarge}) {
    return BoxDecoration(
      color: AppColors.infoLight,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.info.withAlpha(60)),
    );
  }

  // ─── Gradient & elevated cards ───
  static BoxDecoration gradientCard({
    List<Color> colors = AppColors.gradientPrimary,
    double radius = radiusLarge,
  }) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
      borderRadius: BorderRadius.circular(radius),
      boxShadow: AppShadows.md,
    );
  }

  static BoxDecoration elevatedCard({
    Color? color,
    double radius = radiusLarge,
    List<BoxShadow>? shadow,
  }) {
    return BoxDecoration(
      color: color ?? AppColors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.border),
      boxShadow: shadow ?? AppShadows.md,
    );
  }
}
