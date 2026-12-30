import 'package:flutter/material.dart';

/// Onglets principaux, dans l'ordre de la barre du téléphone.
enum AppSection {
  home('Accueil', Icons.home_outlined, Icons.home),
  report('Bilan', Icons.insert_chart_outlined, Icons.insert_chart),
  crops('Cultures', Icons.grass_outlined, Icons.grass),
  weather('Météo', Icons.wb_sunny_outlined, Icons.wb_sunny),
  economy('Économie', Icons.payments_outlined, Icons.payments),
  assistant('Assistant', Icons.forum_outlined, Icons.forum);

  const AppSection(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;

  Iterable<AppModule> get modules =>
      AppModule.values.where((module) => module.section == this);
}

/// Pages rangées sous « Cultures » et « Économie ».
///
/// Sur ordinateur, le menu latéral les ouvre directement. Sur téléphone, on y
/// accède depuis les onglets du même nom.
enum AppModule {
  planning(
    'Planification',
    'Le calendrier des travaux, parcelle par parcelle',
    Icons.calendar_month_outlined,
    AppSection.crops,
  ),
  operations(
    'Opérations',
    'Enregistrer et retrouver ce qui a été fait au champ',
    Icons.task_alt_outlined,
    AppSection.crops,
  ),
  stocks(
    'Stocks',
    'Intrants, carburant et récoltes',
    Icons.inventory_2_outlined,
    AppSection.crops,
  ),
  sensors(
    'Capteurs',
    'Exemple de suivi du sol et du climat',
    Icons.sensors_outlined,
    AppSection.crops,
  ),
  workforce(
    'Main-d’œuvre',
    'Ouvriers permanents et saisonniers',
    Icons.groups_2_outlined,
    AppSection.crops,
  ),
  equipment(
    'Équipement',
    'Machines, outils et leur coût horaire',
    Icons.agriculture_outlined,
    AppSection.crops,
  ),
  margins(
    'Marges',
    'Ce que chaque parcelle rapporte',
    Icons.trending_up_outlined,
    AppSection.economy,
    needsParcel: true,
  ),
  costs(
    'Coûts',
    'Les charges, parcelle par parcelle',
    Icons.receipt_long_outlined,
    AppSection.economy,
    needsParcel: true,
  ),
  sales(
    'Ventes',
    'Vendre les lots issus du stock de récolte',
    Icons.storefront_outlined,
    AppSection.economy,
    needsParcel: true,
  ),
  salaries(
    'Salaires',
    'Répartition des salaires permanents entre les parcelles',
    Icons.payments_outlined,
    AppSection.economy,
  ),
  comparison(
    'Comparaison',
    'Recettes, charges et marges des parcelles côte à côte',
    Icons.compare_arrows_outlined,
    AppSection.economy,
    needsParcel: true,
  );

  const AppModule(
    this.label,
    this.description,
    this.icon,
    this.section, {
    this.needsParcel = false,
  });

  /// Même nom dans le menu, dans l'onglet et en titre de page.
  final String label;
  final String description;
  final IconData icon;
  final AppSection section;

  /// La page a besoin de la liste des parcelles pour s'ouvrir.
  final bool needsParcel;

  static const _routePrefix = 'module:';

  String get routeName => '$_routePrefix$name';

  static AppModule? fromRoute(String? routeName) {
    if (routeName == null || !routeName.startsWith(_routePrefix)) return null;
    return values.asNameMap()[routeName.substring(_routePrefix.length)];
  }
}
