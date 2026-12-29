import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Apparence d'une culture sur le plan : teinte du champ, teinte des rangs et
/// écart entre les rangs (serré pour les céréales, large pour le maraîchage).
@immutable
class CropStyle {
  const CropStyle(this.color, {this.rowSpacing = 6});

  final Color color;
  final double rowSpacing;

  Color get rowColor => Color.lerp(color, AppColors.primaryDark, 0.34)!;

  /// Encre lisible sur la teinte du champ.
  Color get inkColor =>
      color.computeLuminance() > 0.22 ? AppColors.text : AppColors.white;
}

/// Couleurs des cultures : les seules teintes vives de l'interface.
class CropColors {
  CropColors._();

  /// Parcelle sans culture renseignée.
  static const fallow = CropStyle(Color(0xFFA3AFA6), rowSpacing: 9);

  static const _styles = <String, CropStyle>{
    'tomate': CropStyle(Color(0xFFE0543A)),
    'pomme de terre': CropStyle(Color(0xFFE5BC78), rowSpacing: 7),
    'courgette': CropStyle(Color(0xFF9CC455), rowSpacing: 8),
    'courge': CropStyle(Color(0xFFE88B32), rowSpacing: 8),
    'oignon': CropStyle(Color(0xFFBF7CB4), rowSpacing: 4.5),
    'ail': CropStyle(Color(0xFFE6DFEA), rowSpacing: 4.5),
    'poivron': CropStyle(Color(0xFFD9762B)),
    'piment': CropStyle(Color(0xFFC93A2E)),
    'aubergine': CropStyle(Color(0xFF7B5AA6), rowSpacing: 7),
    'carotte': CropStyle(Color(0xFFEE9143), rowSpacing: 4.5),
    'concombre': CropStyle(Color(0xFF5FA264)),
    'pasteque': CropStyle(Color(0xFF4F9A6B), rowSpacing: 9),
    'melon': CropStyle(Color(0xFFEFB95F), rowSpacing: 9),
    'fraise': CropStyle(Color(0xFFD94862), rowSpacing: 5),
    'haricot': CropStyle(Color(0xFF7DB26A), rowSpacing: 5),
    'feve': CropStyle(Color(0xFF8FB07F), rowSpacing: 5),
    'pois': CropStyle(Color(0xFFA5C785), rowSpacing: 5),
    'lentille': CropStyle(Color(0xFFB59A5B), rowSpacing: 4),
    'mais': CropStyle(Color(0xFFF0C23E), rowSpacing: 5),
    'ble': CropStyle(Color(0xFFEBCB6B), rowSpacing: 3.5),
    'orge': CropStyle(Color(0xFFDDC98A), rowSpacing: 3.5),
    'luzerne': CropStyle(Color(0xFF6FAE7E), rowSpacing: 3.5),
    'betterave': CropStyle(Color(0xFFA83E63), rowSpacing: 5),
    'tournesol': CropStyle(Color(0xFFF2B52B), rowSpacing: 6),
    'olivier': CropStyle(Color(0xFF9DAA78), rowSpacing: 10),
    'amandier': CropStyle(Color(0xFFE9B9AE), rowSpacing: 10),
    'agrumes': CropStyle(Color(0xFFF2A03D), rowSpacing: 10),
    'vigne': CropStyle(Color(0xFF8C5C93), rowSpacing: 7),
  };

  static const _others = <CropStyle>[
    CropStyle(Color(0xFF6BB0AC)),
    CropStyle(Color(0xFFD2A24E), rowSpacing: 5),
    CropStyle(Color(0xFF8E9FD0), rowSpacing: 7),
    CropStyle(Color(0xFFCF8B74), rowSpacing: 5),
  ];

  static CropStyle of(String? crop) {
    final name = _normalize(crop);
    if (name.isEmpty || name.contains('non defini')) return fallow;
    for (final entry in _styles.entries) {
      // Début de mot seulement : « vignoble » n'est pas du blé.
      if (' $name'.contains(' ${entry.key}')) return entry.value;
    }
    // Teinte stable d'une visite à l'autre pour une culture non répertoriée.
    final sum = name.codeUnits.fold<int>(0, (total, unit) => total + unit);
    return _others[sum % _others.length];
  }

  static String _normalize(String? value) {
    const from = 'àâäéèêëîïôöùûüç';
    const to = 'aaaeeeeiioouuuc';
    var text = (value ?? '').trim().toLowerCase();
    for (var i = 0; i < from.length; i += 1) {
      text = text.replaceAll(from[i], to[i]);
    }
    return text;
  }
}
