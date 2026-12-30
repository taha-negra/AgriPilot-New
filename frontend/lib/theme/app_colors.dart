import 'package:flutter/material.dart';

/// Couleurs d'ENA-AgriPilot.
///
/// Les teintes vives sont réservées aux cultures (voir `crop_colors.dart`).
/// L'interface reste sobre : vert cèdre, encre, fond gris clair. Le safran
/// signale ce qui demande une action, le bleu l'eau et l'information, la brique
/// les pertes et les erreurs.
class AppColors {
  // Vert cèdre
  static const primary = Color(0xFF1C5A49);
  static const primaryDark = Color(0xFF15382D);
  static const primaryLight = Color(0xFFE8F0ED);
  static const primaryMedium = Color(0xFF5E9482);

  // Menu latéral et bandeaux sur photo
  static const menu = primaryDark;
  static const menuSelected = Color(0xFF22503F);
  static const menuLine = Color(0xFF264B3D);
  static const menuText = Color(0xFFC3D3CB);
  static const menuGroup = Color(0xFF8FA99D);
  static const veil = Color(0xFF0F2E25);

  // Encre et neutres froids
  static const text = Color(0xFF18211D);
  static const textSecondary = Color(0xFF4D5953);
  static const muted = Color(0xFF66726C);
  static const disabled = Color(0xFFB4BBB7);
  static const border = Color(0xFFE2E6E4);
  static const surface = Color(0xFFF7F8F8);
  static const background = Color(0xFFF5F6F6);
  static const scaffoldBackground = background;

  static const fieldBorder = Color(0xFFC6CECA);
  static const fieldFill = surface;
  static const white = Color(0xFFFFFFFF);

  static const overlayDark = Color(0x1A000000);
  static const overlayLight = Color(0x0DFFFFFF);
  static const divider = border;

  // Pas de dégradé dans l'identité : ces listes gardent une teinte unie.
  static const gradientPrimary = [primaryDark, primaryDark];
  static const gradientAgritech = [primaryDark, primaryDark];
  static const gradientSunset = [earth, earth];

  // Sémantique
  static const success = Color(0xFF27694A);
  static const successLight = Color(0xFFE4F1EA);
  static const warning = Color(0xFF8A5A00);
  static const warningLight = Color(0xFFFCF1D9);
  static const warningBorder = Color(0xFFE9CB87);
  static const error = Color(0xFFA8321D);
  static const errorLight = Color(0xFFFBEAE6);
  static const errorBorder = Color(0xFFE3B3A8);
  static const info = Color(0xFF2F5F86);
  static const infoLight = Color(0xFFE8F0F7);
  static const infoBorder = Color(0xFFAFCDDF);

  // Terrain
  static const saffron = Color(0xFFE2A31B);
  static const earth = Color(0xFF8A5A33);
  static const earthLight = Color(0xFFF0E6DB);
  static const sky = Color(0xFF3485B0);
  static const skyLight = Color(0xFFDEECF4);
  static const wheat = saffron;
  static const wheatLight = warningLight;
  static const leaf = Color(0xFF3F7F55);
  static const field = Color(0xFFB9C77A);
  static const soil = Color(0xFF6E4B30);

  /// Postes de coût : ordre et teintes fixes dans tous les graphiques.
  /// Colonne d'une parcelle qui perd de l'argent.
  static const loss = Color(0xFFC98A7D);
  static const costInputs = Color(0xFF2F8558);
  static const costFuel = Color(0xFFC9821B);
  static const costEquipment = Color(0xFF2A78B0);
  static const costLabor = Color(0xFFA0508F);
  static const costOther = Color(0xFF7D8A84);

  /// Séries sans couleur propre, à utiliser dans cet ordre.
  static const series = [
    Color(0xFF2F8558),
    Color(0xFFC9821B),
    Color(0xFF2A78B0),
    Color(0xFFC24A33),
    Color(0xFF1E8F9A),
    Color(0xFF8A4FA8),
    Color(0xFF7A8F1E),
    Color(0xFFC2477F),
  ];
}
