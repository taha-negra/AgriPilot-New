import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_fonts.dart';

/// Échelle typographique : 12, 13, 14, 15, 18, 22, 28.
///
/// Les chiffres ont tous la même largeur : dans une colonne de montants, les
/// unités tombent les unes sous les autres.
class AppTextStyles {
  AppTextStyles._();

  static const _digits = [FontFeature.tabularFigures()];

  // ─── Titres ───
  static const displayLarge = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: -0.3,
    color: AppColors.text,
    fontFeatures: _digits,
  );
  static const displayMedium = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: 0,
    color: AppColors.text,
    fontFeatures: _digits,
  );
  static const headlineLarge = displayMedium;

  /// Titre de page.
  static const headlineMedium = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0,
    color: AppColors.text,
    fontFeatures: _digits,
  );

  /// Titre d'une partie de page.
  static const headlineSmall = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.text,
    fontFeatures: _digits,
  );

  // ─── Intitulés de lignes et de blocs ───
  static const titleLarge = headlineSmall;
  static const titleMedium = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0,
    color: AppColors.text,
    fontFeatures: _digits,
  );
  static const titleSmall = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: 0,
    color: AppColors.text,
    fontFeatures: _digits,
  );

  // ─── Textes courants ───
  static const bodyLarge = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFeatures: _digits,
  );
  static const bodyMedium = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFeatures: _digits,
  );
  static const bodySmall = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.45,
    letterSpacing: 0,
    color: AppColors.muted,
    fontFeatures: _digits,
  );

  // ─── Libellés ───
  static const labelLarge = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.textSecondary,
    fontFeatures: _digits,
  );
  static const labelMedium = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.muted,
    fontFeatures: _digits,
  );
  static const labelSmall = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.35,
    letterSpacing: 0,
    color: AppColors.muted,
    fontFeatures: _digits,
  );

  static const button = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: 0,
  );

  static const overline = labelSmall;

  /// Résultat chiffré mis en avant.
  static const figure = TextStyle(
    fontFamily: AppFonts.family,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: 0,
    color: AppColors.text,
    fontFeatures: _digits,
  );
}
