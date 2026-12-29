import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

class EquipementApi {
  EquipementApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<MaterialReference>> findReferences() async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/equipements/referentiel'),
    );
    return _handleList(
      response,
      'Chargement du référentiel matériel impossible',
    ).map(MaterialReference.fromJson).toList();
  }

  Future<List<MaterialReference>> findCompatibleReferences(
    String category,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/equipements/referentiel/compatibles/${Uri.encodeComponent(category)}',
      ),
    );
    return _handleList(
      response,
      'Chargement des matériels compatibles impossible',
    ).map(MaterialReference.fromJson).toList();
  }

  Future<List<EquipmentItem>> findByExploitation(int exploitationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/equipements/exploitation/$exploitationId'),
    );
    return _handleList(
      response,
      'Chargement des équipements impossible',
    ).map(EquipmentItem.fromJson).toList();
  }

  Future<EquipmentItem> create(Map<String, dynamic> payload) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/equipements'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    return EquipmentItem.fromJson(
      _handleObject(response, 'Création de l’équipement impossible'),
    );
  }

  Future<EquipmentItem> update(int id, Map<String, dynamic> payload) async {
    final response = await _client.patch(
      Uri.parse('${AuthApi.baseUrl}/equipements/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _handleObject(
      response,
      'Modification de l’équipement impossible',
    );
    final row = data['equipement'];
    if (row is Map<String, dynamic>) return EquipmentItem.fromJson(row);
    return EquipmentItem.fromJson(data);
  }

  Future<void> setActive(int id, bool active) async {
    final response = await _client.patch(
      Uri.parse('${AuthApi.baseUrl}/equipements/$id/statut'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'actif': active}),
    );
    _handleObject(response, 'Changement de statut impossible');
  }

  List<Map<String, dynamic>> _handleList(
    http.Response response,
    String fallback,
  ) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
      return <Map<String, dynamic>>[];
    }
    throw EquipementApiException(_errorMessage(response, fallback));
  }

  Map<String, dynamic> _handleObject(http.Response response, String fallback) {
    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    throw EquipementApiException(_messageFromObject(data, fallback));
  }

  String _errorMessage(http.Response response, String fallback) {
    return _messageFromObject(_decodeObject(response.body), fallback);
  }

  Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
      return Map<String, dynamic>.from(decoded.first as Map);
    }
    return <String, dynamic>{};
  }

  String _messageFromObject(Map<String, dynamic> data, String fallback) {
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.join(', ');
    return fallback;
  }
}

class MaterialReference {
  const MaterialReference({
    required this.id,
    required this.name,
    required this.family,
    required this.motorized,
    required this.consumesFuel,
    required this.energyType,
    required this.materialType,
    required this.powerReference,
    required this.defaultLifeYears,
    required this.suggestedAnnualHours,
    required this.defaultResidualRate,
    required this.referenceConsumption,
    required this.referenceConsumptionLabel,
    required this.amortizationRatePct,
    required this.repairRatePct,
    required this.categories,
  });

  final int id;
  final String name;
  final String family;
  final bool motorized;
  final bool consumesFuel;
  final String? energyType;
  final String? materialType;
  final String? powerReference;
  final double defaultLifeYears;
  final double suggestedAnnualHours;
  final double defaultResidualRate;
  final double? referenceConsumption;
  final String? referenceConsumptionLabel;
  final double? amortizationRatePct;
  final double? repairRatePct;
  final List<String> categories;

  factory MaterialReference.fromJson(Map<String, dynamic> json) {
    final categoriesText = '${json['categories_operations_compatibles'] ?? ''}';
    return MaterialReference(
      id: _intValue(json['id_materiel_reference']) ?? 0,
      name: _cleanText(json['nom'], 'Matériel'),
      family: _cleanText(json['famille'], 'Autre'),
      motorized: json['est_motorise'] == true,
      consumesFuel: json['consomme_carburant_directement'] == true,
      energyType: _blankToNull(json['type_energie_possible']),
      materialType: _blankToNull(json['type_materiel']),
      powerReference: _blankToNull(json['puissance_reference_ch']),
      defaultLifeYears: _doubleValue(json['duree_vie_defaut_ans']) ?? 10,
      suggestedAnnualHours:
          _doubleValue(json['heures_annuelles_suggerees']) ?? 150,
      defaultResidualRate:
          _doubleValue(json['taux_valeur_residuelle_defaut']) ?? 0.33,
      referenceConsumption: _doubleValue(json['consommation_reference_l_h']),
      referenceConsumptionLabel: _blankToNull(
        json['consommation_reference_libelle'],
      ),
      amortizationRatePct: _doubleValue(
        json['taux_amortissement_reference_pct'],
      ),
      repairRatePct: _doubleValue(json['taux_reparation_reference_pct']),
      categories: categoriesText
          .split('|')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(),
    );
  }
}

class EquipmentItem {
  const EquipmentItem({
    required this.id,
    required this.referenceId,
    required this.internalName,
    required this.referenceName,
    required this.customType,
    required this.family,
    required this.active,
    required this.motorized,
    required this.consumesFuel,
    required this.fuelType,
    required this.purchasePrice,
    required this.annualMaintenance,
    required this.lifeYears,
    required this.annualHours,
    required this.residualRate,
    required this.residualValue,
    required this.hourlyDepreciation,
    required this.hourlyMaintenance,
    required this.hourlyCostWithoutFuel,
    required this.consumptionLH,
    required this.acquisitionYear,
    required this.acquisitionState,
    required this.manufacturingYear,
    required this.usedHoursBeforePurchase,
    required this.usedRepairIncreasePct,
    required this.reconditioningCost,
    required this.currentState,
    required this.categories,
    this.brand,
    this.model,
    this.power,
    this.remark,
  });

  final int id;
  final int? referenceId;
  final String internalName;
  final String referenceName;
  final String? customType;
  final String family;
  final bool active;
  final bool motorized;
  final bool consumesFuel;
  final String? fuelType;

  /// Carburant tel qu'on le lit : la base garde « diesel ».
  String? get fuelLabel => switch (fuelType?.toLowerCase()) {
    null => null,
    'diesel' || 'gasoil' => 'Gasoil',
    'essence' => 'Essence',
    'autre' => 'Autre',
    _ => fuelType,
  };
  final double purchasePrice;
  final double annualMaintenance;
  final double lifeYears;
  final double annualHours;
  final double residualRate;
  final double residualValue;
  final double hourlyDepreciation;
  final double hourlyMaintenance;
  final double hourlyCostWithoutFuel;
  final double? consumptionLH;
  final int? acquisitionYear;
  final String acquisitionState;
  final int? manufacturingYear;
  final double? usedHoursBeforePurchase;
  final double? usedRepairIncreasePct;
  final double reconditioningCost;
  final String currentState;
  final List<String> categories;
  final String? brand;
  final String? model;

  /// Puissance en chevaux.
  final double? power;
  final String? remark;

  factory EquipmentItem.fromJson(Map<String, dynamic> json) {
    final categoriesText = '${json['categories_operations_compatibles'] ?? ''}';
    return EquipmentItem(
      id: _intValue(json['id_em']) ?? 0,
      referenceId: _intValue(json['id_materiel_reference']),
      internalName: _cleanText(
        json['nom_interne'] ?? json['type_em'] ?? json['nom_reference'],
        'Équipement',
      ),
      referenceName: _cleanText(
        json['nom_reference'] ?? json['type_em'],
        'Matériel',
      ),
      customType: _blankToNull(json['type_em']),
      family: _cleanText(json['famille'], 'Autre'),
      active: json['actif'] != false,
      motorized: json['est_motorise'] == true,
      consumesFuel: json['consomme_carburant_directement'] == true,
      fuelType: _blankToNull(json['type_carburant']),
      purchasePrice: _doubleValue(json['prix_achat_mad']) ?? 0,
      annualMaintenance: _doubleValue(json['cout_annuel_entretien_mad']) ?? 0,
      lifeYears: _doubleValue(json['duree_vie_retenue_ans']) ?? 0,
      annualHours: _doubleValue(json['heures_annuelles_retenues']) ?? 0,
      residualRate: _doubleValue(json['taux_valeur_residuelle_applique']) ?? 0,
      residualValue: _doubleValue(json['valeur_residuelle_estimee_mad']) ?? 0,
      hourlyDepreciation:
          _doubleValue(json['amortissement_horaire_mad_h']) ?? 0,
      hourlyMaintenance: _doubleValue(json['entretien_horaire_mad_h']) ?? 0,
      hourlyCostWithoutFuel:
          _doubleValue(json['cout_horaire_hors_carburant_mad_h']) ??
          _doubleValue(json['cout_utilisation']) ??
          0,
      consumptionLH: _doubleValue(json['consommation_moyenne_l_h']),
      acquisitionYear: _intValue(json['annee_acquisition']),
      acquisitionState: _cleanText(json['etat_acquisition'], 'neuf'),
      manufacturingYear: _intValue(json['annee_fabrication']),
      usedHoursBeforePurchase: _doubleValue(
        json['heures_utilisation_avant_achat'],
      ),
      usedRepairIncreasePct: _doubleValue(
        json['majoration_reparation_occasion_pct'],
      ),
      reconditioningCost:
          _doubleValue(json['cout_remise_etat_initiale_mad']) ?? 0,
      currentState: _cleanText(json['etat_actuel'] ?? json['etat'], 'bon'),
      brand: _blankToNull(json['marque']),
      model: _blankToNull(json['modele']),
      power: _doubleValue(json['puissance_ch']),
      remark: _blankToNull(json['remarque']),
      categories: categoriesText
          .split('|')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(),
    );
  }
}

class EquipementApiException implements Exception {
  EquipementApiException(this.message);

  final String message;
}

String _cleanText(dynamic value, String fallback) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? fallback : text;
}

String? _blankToNull(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return text;
}

int? _intValue(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse('$value');
}

double? _doubleValue(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value'.replaceAll(',', '.'));
}
