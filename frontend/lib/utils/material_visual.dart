import 'package:flutter/material.dart';

/// Couple icone + couleur permettant de representer visuellement un materiel
/// agricole sans dependre d'une image distante.
class MaterialVisual {
  const MaterialVisual({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
}

/// Renvoie un visuel adapte au nom + famille du materiel.
///
/// La selection se fait d'abord par nom precis (catalogue connu), puis par
/// famille en fallback. Les couleurs sont reglees pour rester coherentes avec
/// la charte ENA-AgriPilot (degrades de vert + accents thematiques).
MaterialVisual resolveMaterialVisual({
  required String referenceName,
  required String family,
}) {
  final name = referenceName.toLowerCase();
  final fam = family.toLowerCase();

  // ----- Catalogue specifique (28 entrees) -----
  if (name.contains('tracteur')) {
    if (name.contains('150')) return _v(Icons.agriculture, _darkGreen);
    if (name.contains('80')) return _v(Icons.agriculture, _green);
    return _v(Icons.agriculture, _lightGreen);
  }
  if (name.contains('motoculteur')) {
    return _v(Icons.precision_manufacturing, _greenBlue);
  }
  if (name.contains('motopompe')) {
    if (name.contains('essence')) return _v(Icons.water_drop, _amber);
    return _v(Icons.water_drop, _blue);
  }

  // Travail du sol
  if (name.contains('charrue') && name.contains('disque')) {
    return _v(Icons.dataset, _brown);
  }
  if (name.contains('charrue')) return _v(Icons.terrain, _brown);
  if (name.contains('cover-crop') || name.contains('déchaumeur')) {
    return _v(Icons.layers, _brown);
  }
  if (name.contains('herse')) return _v(Icons.grid_on, _brown);
  if (name.contains('rotavator') || name.contains('fraise rotative')) {
    return _v(Icons.cyclone, _orangeBrown);
  }
  if (name.contains('cultivateur') || name.contains('chisel')) {
    return _v(Icons.linear_scale, _brown);
  }
  if (name.contains('sous-soleuse')) return _v(Icons.swap_vert, _darkBrown);
  if (name.contains('billonneur')) return _v(Icons.stacked_line_chart, _brown);
  if (name.contains('rouleau')) return _v(Icons.album, _greyBrown);

  // Semis & fertilisation
  if (name.contains('semoir')) return _v(Icons.grass, _green);
  if (name.contains('planteuse')) return _v(Icons.eco, _green);
  if (name.contains('repiq')) return _v(Icons.eco, _lightGreen);
  if (name.contains('épandeur') || name.contains('epandeur')) {
    return _v(Icons.scatter_plot, _amber);
  }

  // Traitement
  if (name.contains('pulvérisateur') || name.contains('pulverisateur')) {
    return _v(Icons.water_drop, _blue);
  }
  if (name.contains('atomiseur')) return _v(Icons.air, _blue);

  // Recolte
  if (name.contains('moissonneuse')) return _v(Icons.grain, _amber);
  if (name.contains('arracheuse')) return _v(Icons.spa, _amber);

  // Transport / entretien
  if (name.contains('remorque')) return _v(Icons.local_shipping, _greyGreen);
  if (name.contains('gyrobroyeur') || name.contains('broyeur')) {
    return _v(Icons.cut, _greyGreen);
  }

  // ----- Fallback par famille -----
  if (fam.contains('tracteur')) return _v(Icons.agriculture, _green);
  if (fam.contains('travail du sol')) return _v(Icons.terrain, _brown);
  if (fam.contains('semis') || fam.contains('fertilis')) {
    return _v(Icons.grass, _green);
  }
  if (fam.contains('traitement')) return _v(Icons.water_drop, _blue);
  if (fam.contains('récolte') || fam.contains('recolte')) {
    return _v(Icons.grain, _amber);
  }
  if (fam.contains('transport') || fam.contains('entretien')) {
    return _v(Icons.local_shipping, _greyGreen);
  }

  // Defaut generique
  return _v(Icons.precision_manufacturing, _green);
}

// ----- Palette -----
const _lightGreen = Color(0xFF12A36F);
const _green = Color(0xFF0E8A5C);
const _darkGreen = Color(0xFF076445);
const _greenBlue = Color(0xFF0E8E7E);
const _greyGreen = Color(0xFF6B8E73);
const _blue = Color(0xFF2E7FB3);
const _amber = Color(0xFFD08C29);
const _orangeBrown = Color(0xFFA46B2C);
const _brown = Color(0xFF7A5A3A);
const _darkBrown = Color(0xFF5A4126);
const _greyBrown = Color(0xFF8E7656);

MaterialVisual _v(IconData icon, Color bg) {
  return MaterialVisual(icon: icon, background: bg, foreground: Colors.white);
}
