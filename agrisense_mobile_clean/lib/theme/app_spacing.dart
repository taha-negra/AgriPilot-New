import 'package:flutter/widgets.dart';

class AppSpacing {
  AppSpacing._();

  static const double none = 0;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 48;
  static const double gigantic = 64;

  static const double screenPadding = 20;

  /// Marges du contenu d'une page, sous l'en-tête.
  static const page = EdgeInsets.fromLTRB(20, 20, 20, 32);

  static const double cardPadding = 16;

  // Rayons : étiquette 4, blocs et commandes 6, feuille modale 12.
  static const double chipRadius = 4;
  static const double buttonRadius = 6;
  static const double inputRadius = 6;
  static const double avatarRadius = 6;
  static const double cardRadius = 6;
  static const double sheetRadius = 12;

  /// À partir de cette largeur, la navigation passe sur le côté.
  static const double wideLayout = 900;

  /// En dessous, l'écran est celui d'un téléphone tenu droit.
  static const double phoneLayout = 600;

  static bool isPhone(BuildContext context) =>
      MediaQuery.sizeOf(context).width < phoneLayout;

  /// Hauteur de l'en-tête, la même sur toutes les pages.
  static const double headerHeight = 60;

  /// Largeur d'une page de consultation : tableaux, listes, graphiques.
  static const double pageWidth = 1160;

  /// Largeur d'une page de saisie ou de lecture.
  static const double formWidth = 720;
}
