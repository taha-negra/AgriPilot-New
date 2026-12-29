import '../services/intrants_stock_api.dart';
import '../utils/json_read.dart';

/// Ce qu'une opération a coûté : main-d'œuvre, intrants et matériel.
class OperationCosts {
  const OperationCosts({
    this.labor = const [],
    this.intrants = const [],
    this.equipment = const [],
  });

  factory OperationCosts.fromJson(Map<String, dynamic>? operation) {
    List<Map<String, dynamic>> rows(String key) => [
      if (operation?[key] case final List<dynamic> list)
        for (final row in list.whereType<Map<dynamic, dynamic>>())
          Map<String, dynamic>.from(row),
    ];
    return OperationCosts(
      labor: rows('main_oeuvre_lignes')
          .where((row) => !_isRentalDriver(row))
          .map(LaborCost.fromJson)
          .where((line) => line.hours > 0 || line.totalPaid > 0)
          .toList(),
      intrants: rows(
        'intrants',
      ).map(IntrantCost.fromJson).where((line) => line.quantity > 0).toList(),
      equipment: rows(
        'equipements_lignes',
      ).map(EquipmentCost.fromJson).toList(),
    );
  }

  /// Le serveur range aussi le conducteur d'un matériel loué dans la
  /// main-d'œuvre. Il est déjà compté avec ce matériel.
  static bool _isRentalDriver(Map<String, dynamic> row) =>
      (readText(row['remarque']) ?? '').startsWith(
        'Genere automatiquement depuis la location',
      );

  final List<LaborCost> labor;
  final List<IntrantCost> intrants;
  final List<EquipmentCost> equipment;

  double get laborTotal => labor.fold(0, (sum, line) => sum + line.totalPaid);
  double get intrantTotal => intrants.fold(0, (sum, line) => sum + line.cost);
  double get equipmentTotal =>
      equipment.fold(0, (sum, line) => sum + line.total);
  double get total => laborTotal + intrantTotal + equipmentTotal;

  /// Quantité prise dans le stock de cet article.
  double takenFrom(IntrantStockItem item) {
    var taken = 0.0;
    for (final line in intrants) {
      if (line.type.toLowerCase() == item.category.apiValue &&
          line.id == item.idIntrant) {
        taken += line.quantity;
      }
    }
    if (item.category == StockCategory.fuel) {
      for (final line in equipment) {
        if (line.usesStockFuel && line.fuelStockId == item.idIntrant) {
          taken += line.fuelQuantity;
        }
      }
    }
    return taken;
  }
}

/// Main-d'œuvre payée pour une seule opération.
class LaborCost {
  const LaborCost({
    required this.hours,
    required this.totalPaid,
    this.people,
    this.note,
  });

  factory LaborCost.fromJson(Map<String, dynamic> json) => LaborCost(
    hours:
        readDouble(json['duree_heures_imputee']) ??
        readDouble(json['heures_totales_travaillees']) ??
        0,
    totalPaid:
        readDouble(json['cout_total']) ??
        readDouble(json['montant_total_paye']) ??
        0,
    people: readInt(json['nombre_ouvriers'] ?? json['nombre_personnes']),
    note: readText(json['remarque']),
  );

  /// Heures de toutes les personnes réunies.
  final double hours;
  final double totalPaid;
  final int? people;
  final String? note;

  double get hourlyCost => hours > 0 ? totalPaid / hours : 0;

  Map<String, dynamic> toPayload() => {
    'type_intervenant': 'occasionnelle_globale',
    'heures_totales_travaillees': hours,
    'montant_total_paye': totalPaid,
    'nombre_ouvriers': people,
    'remarque': note,
  };
}

/// Intrant sorti du stock pendant une opération.
class IntrantCost {
  const IntrantCost({
    required this.type,
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
  });

  factory IntrantCost.fromItem(IntrantStockItem item, double quantity) =>
      IntrantCost(
        type: item.typeIntrant,
        id: item.idIntrant,
        name: item.name,
        quantity: quantity,
        unit: item.unit,
        unitPrice: item.weightedUnitPrice,
      );

  factory IntrantCost.fromJson(Map<String, dynamic> json) => IntrantCost(
    type: readText(json['type_intrant']) ?? 'autre',
    id:
        readInt(
          json['id_semence'] ??
              json['id_fertilisant'] ??
              json['id_produit_phyto'] ??
              json['id_carburant'] ??
              json['id_article_autre'],
        ) ??
        0,
    name: readText(json['nom_intrant_snapshot']) ?? 'Intrant',
    quantity: readDouble(json['quantite_utilisee']) ?? 0,
    unit: readText(json['unite']) ?? 'unité',
    unitPrice: readDouble(json['prix_unitaire_pondere_snapshot']) ?? 0,
  );

  final String type;
  final int id;
  final String name;
  final double quantity;
  final String unit;
  final double unitPrice;

  double get cost => quantity * unitPrice;

  Map<String, dynamic> toPayload() {
    final kind = type.toLowerCase();
    return {
      'type_intrant': kind,
      'id_semence': kind == 'semence' ? id : null,
      'id_fertilisant': kind == 'fertilisant' ? id : null,
      'id_produit_phyto': kind == 'produit_phyto' ? id : null,
      'id_carburant': kind == 'carburant' ? id : null,
      'id_article_autre': kind == 'autre' ? id : null,
      'quantite_utilisee': quantity,
    };
  }
}

/// Matériel de l'exploitation ou loué, avec son carburant et son conducteur.
class EquipmentCost {
  const EquipmentCost({
    required this.isRented,
    required this.id,
    required this.name,
    required this.family,
    required this.hours,
    this.hourlyCost = 0,
    this.billingMode,
    this.rate = 0,
    this.billedQuantity = 0,
    this.supplier,
    this.usesStockFuel = false,
    this.fuelQuantity = 0,
    this.fuelCost = 0,
    this.fuelStockId,
    this.isFuelEstimated = false,
    this.driverBillingMode,
    this.driverRate = 0,
    this.driverQuantity = 0,
  });

  factory EquipmentCost.fromJson(Map<String, dynamic> json) {
    final isRented = const [
      'loue',
      'location',
      'prestation',
    ].contains(readText(json['type_usage']));
    final hours = readDouble(json['duree_utilisation_heures']) ?? 0;
    final driverRate = readDouble(json['tarif_chauffeur_mad']) ?? 0;
    return EquipmentCost(
      isRented: isRented,
      id:
          readInt(
            isRented
                ? json['id_materiel_reference']
                : json['id_equipement_permanent'] ?? json['id_em'],
          ) ??
          0,
      name:
          readText(json['nom_materiel_snapshot']) ??
          readText(json['nom_interne']) ??
          (isRented ? 'Matériel loué' : 'Équipement'),
      family: readText(json['famille']) ?? '',
      hours: hours,
      hourlyCost: isRented || hours <= 0
          ? 0
          : (readDouble(json['cout_hors_carburant']) ?? 0) / hours,
      billingMode: isRented
          ? readText(json['mode_facturation']) ?? 'forfait'
          : null,
      rate: readDouble(json['tarif_unitaire_mad']) ?? 0,
      billedQuantity: readDouble(json['quantite_facturee']) ?? 0,
      supplier: readText(json['fournisseur_snapshot']),
      usesStockFuel: readText(json['origine_carburant']) == 'stock',
      fuelQuantity: readDouble(json['quantite_carburant_l']) ?? 0,
      fuelCost: readDouble(json['cout_carburant_mad']) ?? 0,
      fuelStockId: readInt(json['id_article_stock_carburant']),
      isFuelEstimated: readText(json['quantite_carburant_mode']) == 'estimee',
      driverBillingMode: isRented && driverRate > 0
          ? readText(json['mode_remuneration_chauffeur']) ?? 'heure'
          : null,
      driverRate: driverRate,
      driverQuantity: readDouble(json['nombre_jours_chauffeur']) ?? hours,
    );
  }

  final bool isRented;

  /// Équipement de l'exploitation, ou type de matériel loué.
  final int id;
  final String name;
  final String family;
  final double hours;
  final double hourlyCost;

  /// « heure », « jour », « hectare » ou « forfait ».
  final String? billingMode;
  final double rate;
  final double billedQuantity;
  final String? supplier;

  final bool usesStockFuel;
  final double fuelQuantity;
  final double fuelCost;
  final int? fuelStockId;
  final bool isFuelEstimated;

  /// Renseigné quand le conducteur du matériel loué est payé à part.
  final String? driverBillingMode;
  final double driverRate;
  final double driverQuantity;

  double get equipmentCost =>
      isRented ? rate * billedQuantity : hours * hourlyCost;

  double get driverCost => switch (driverBillingMode) {
    null => 0,
    'forfait' => driverRate,
    _ => driverRate * driverQuantity,
  };

  double get total => equipmentCost + fuelCost + driverCost;

  /// Les lignes venues d'un ancien import n'ont pas de type de matériel, ou un
  /// carburant hors stock : le serveur refuse de les recevoir à nouveau.
  bool get canBeResent => id > 0 && (usesStockFuel || fuelCost == 0);

  Map<String, dynamic> toPayload() => {
    'type_usage': isRented ? 'loue' : 'permanent',
    if (isRented) 'id_materiel_reference': id,
    if (!isRented) 'id_equipement_permanent': id,
    'nom_materiel_snapshot': name,
    'duree_utilisation_heures': hours > 0 ? hours : null,
    'quantite_carburant_mode': !usesStockFuel
        ? 'non_integree'
        : isFuelEstimated
        ? 'estimee'
        : 'reelle',
    'quantite_carburant_l': usesStockFuel ? fuelQuantity : null,
    'origine_carburant': usesStockFuel ? 'stock' : null,
    'id_article_stock_carburant': usesStockFuel ? fuelStockId : null,
    if (isRented) ...{
      'fournisseur_snapshot': supplier,
      'mode_facturation': billingMode,
      'tarif_unitaire_mad': rate,
      'quantite_facturee': billedQuantity,
      'carburant_inclus_location': !usesStockFuel,
      'operateur_inclus': driverBillingMode == null,
      'mode_remuneration_chauffeur': driverBillingMode,
      'tarif_chauffeur_mad': driverBillingMode == null ? null : driverRate,
      'nombre_jours_chauffeur': driverBillingMode == 'jour'
          ? driverQuantity
          : null,
    },
  };
}
