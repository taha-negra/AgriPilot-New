import '../services/equipement_api.dart';
import '../services/intrants_stock_api.dart';
import 'search_normalizer.dart';

/// Catégorie sous laquelle une opération est enregistrée.
String operationCategory(String value) {
  final text = normalizeSearchText(value);
  if (text.contains('recolte') || text.contains('arrachage')) return 'Recolte';
  if (text.contains('phyto') || text.contains('traitement')) {
    return 'Traitement phytosanitaire';
  }
  return value.trim().isEmpty ? 'Autre' : value.trim();
}

/// Ce qu'on utilise d'habitude pour une catégorie d'opération.
class _Usual {
  const _Usual(
    this.operations, {
    this.stock,
    this.articles = '',
    this.gear = '',
  });

  final List<String> operations;
  final StockCategory? stock;

  /// Mots qui désignent les articles et les machines habituels.
  final String articles;
  final String gear;
}

const _usual = [
  _Usual(['preparation'], gear: 'sol charrue herse tracteur'),
  _Usual(
    ['semis', 'plant'],
    stock: StockCategory.seedPlant,
    articles: 'semence plant tubercule',
    gear: 'semoir planteuse tracteur',
  ),
  _Usual(
    ['fertil'],
    stock: StockCategory.fertilizer,
    articles: 'engrais npk uree dap',
    gear: 'epandeur tracteur',
  ),
  _Usual(
    ['phyto', 'traitement'],
    stock: StockCategory.phyto,
    articles: 'fongicide insecticide herbicide',
    gear: 'pulverisateur atomiseur tracteur',
  ),
  _Usual(
    ['irrig'],
    stock: StockCategory.fuel,
    articles: 'gasoil diesel',
    gear: 'motopompe',
  ),
  _Usual(
    ['recolte'],
    articles: 'caisse sac emballage ficelle',
    gear: 'arracheuse remorque recolte tracteur',
  ),
];

Iterable<_Usual> _usualFor(String category) {
  final text = normalizeSearchText(operationCategory(category));
  return _usual.where((usual) => usual.operations.any(text.contains));
}

bool _hasOneOf(String words, String text) => words
    .split(' ')
    .where((word) => word.isNotEmpty)
    .any(normalizeSearchText(text).contains);

/// Cet article sert d'habitude à cette opération.
bool isUsualIntrant(IntrantStockItem item, String category) =>
    _usualFor(category).any(
      (usual) =>
          item.category == usual.stock ||
          _hasOneOf(
            usual.articles,
            [item.name, item.subType, item.composition].nonNulls.join(' '),
          ),
    );

bool _isUsualGear(List<String> categories, String gear, String category) {
  final operation = normalizeSearchText(operationCategory(category));
  return categories
          .map(normalizeSearchText)
          .where((text) => text.isNotEmpty)
          .any(
            (text) => text.contains(operation) || operation.contains(text),
          ) ||
      _usualFor(category).any((usual) => _hasOneOf(usual.gear, gear));
}

bool isUsualEquipment(EquipmentItem item, String category) => _isUsualGear(
  item.categories,
  '${item.family} ${item.referenceName}',
  category,
);

bool isUsualMaterial(MaterialReference material, String category) =>
    _isUsualGear(
      material.categories,
      '${material.family} ${material.name}',
      category,
    );

/// Ce carburant convient au moteur.
bool suitsEngine(IntrantStockItem fuel, String? engine) {
  final expected = normalizeSearchText(engine ?? '');
  final name = normalizeSearchText(fuel.name);
  if (expected.contains('essence')) return name.contains('essence');
  if (expected.contains('diesel') || expected.contains('gasoil')) {
    return name.contains('diesel') || name.contains('gasoil');
  }
  return true;
}
