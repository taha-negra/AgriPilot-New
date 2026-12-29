import 'package:flutter/material.dart';

import '../../services/equipement_api.dart';
import '../../utils/search_normalizer.dart';
import '../material_icon.dart';
import '../smart_selection_sheet.dart';

/// Familles dans l'ordre d'une campagne, les autres à la suite.
const _families = [
  'traction',
  'travail du sol',
  'semis',
  'fertilisation',
  'protection des cultures',
  'recolte',
  'fenaison',
  'manutention',
  'divers',
];

int _rank(String family) {
  final name = normalizeSearchText(family);
  final index = _families.indexWhere(name.contains);
  return index < 0 ? _families.length : index;
}

/// Ouvre le catalogue des types de matériel, rangé par famille.
Future<MaterialReference?> pickMaterial(
  BuildContext context, {
  required List<MaterialReference> materials,
  required MaterialReference? selected,
  bool Function(MaterialReference)? isRecommended,
}) {
  final sorted = [...materials]
    ..sort((a, b) {
      final byRank = _rank(a.family).compareTo(_rank(b.family));
      if (byRank != 0) return byRank;
      final byFamily = a.family.compareTo(b.family);
      return byFamily != 0 ? byFamily : a.name.compareTo(b.name);
    });
  return showSmartSelectionSheet<MaterialReference>(
    context,
    title: 'Type de matériel',
    selectedValue: selected,
    searchHint: 'Rechercher un matériel',
    emptyMessage: 'Aucun matériel trouvé. Prenez le type le plus proche.',
    options: [
      for (final material in sorted)
        SmartSelectionOption(
          value: material,
          title: material.name,
          leading: MaterialIcon(name: material.name, family: material.family),
          group: material.family,
          recommended: isRecommended?.call(material) ?? false,
          searchText: material.categories.join(' '),
        ),
    ],
  );
}
