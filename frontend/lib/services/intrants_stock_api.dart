import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

import '../utils/format_helpers.dart';
import '../utils/french_text.dart';

enum StockCategory {
  fertilizer('fertilisant', 'Fertilisants'),
  phyto('produit_phyto', 'Produits phyto'),
  seedPlant('semence', 'Semences & plants'),
  fuel('carburant', 'Carburants'),
  other('autre', 'Autres');

  const StockCategory(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static StockCategory fromApi(String value) {
    final normalized = value.trim().toLowerCase();
    return StockCategory.values.firstWhere(
      (category) => category.apiValue == normalized,
      orElse: () => StockCategory.other,
    );
  }
}

class IntrantsStockApi {
  IntrantsStockApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<IntrantStockItem>> findByExploitation(int exploitationId) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/stocks/intrants/exploitation/$exploitationId',
      ),
    );
    final data = _decodeObject(response.body);

    if (_isSuccess(response.statusCode)) {
      final rows = data['intrants'] is List ? data['intrants'] as List : [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(IntrantStockItem.fromJson)
          .toList();
    }

    throw IntrantsStockApiException(
      _messageFrom(data, 'Chargement des stocks impossible'),
      response.statusCode,
    );
  }

  Future<List<FertilizerReferenceGroup>> findFertilizerReferences() async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/stocks/fertilisants/references/grouped'),
    );
    final decoded = jsonDecode(response.body.isEmpty ? '[]' : response.body);

    if (_isSuccess(response.statusCode)) {
      final rows = decoded is List ? decoded : const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(FertilizerReferenceGroup.fromJson)
          .toList();
    }

    final data = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    throw IntrantsStockApiException(
      _messageFrom(data, 'Chargement des fertilisants impossible'),
      response.statusCode,
    );
  }

  Future<List<StockCultureOption>> findCultures() async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/cultures'),
    );
    final decoded = jsonDecode(response.body.isEmpty ? '[]' : response.body);

    if (_isSuccess(response.statusCode)) {
      final rows = decoded is List ? decoded : const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(StockCultureOption.fromJson)
          .toList();
    }

    return const [];
  }

  Future<IntrantMovementsResult> findMovements(IntrantStockItem item) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/stocks/intrants/${item.typeIntrant}/${item.idIntrant}/mouvements',
      ),
    );
    final data = _decodeObject(response.body);

    if (_isSuccess(response.statusCode)) {
      return IntrantMovementsResult.fromJson(data, fallback: item);
    }

    throw IntrantsStockApiException(
      _messageFrom(data, 'Chargement des mouvements impossible'),
      response.statusCode,
    );
  }

  Future<void> createPurchase({
    required int exploitationId,
    required StockCategory category,
    required String name,
    required double quantity,
    required String unit,
    required double totalPaid,
    required DateTime purchaseDate,
    String? supplier,
    String? alertThreshold,
    String? lot,
    String? conditionnement,
    DateTime? expirationDate,
    int? fertilizerReferenceId,
    String? typeDetail,
    String? composition,
    String? activeMatter,
    String? productForm,
    String? variety,
    String? associatedCulture,
    String? plantMaterialType,
    String? brand,
    String? fuelType,
    String? subType,
    String? quantityMode,
    double? bagCount,
    double? bagWeight,
  }) async {
    final endpoint = switch (category) {
      StockCategory.fertilizer => 'fertilisant',
      StockCategory.phyto => 'produit-phyto',
      StockCategory.seedPlant => 'semence-plant',
      StockCategory.fuel => 'carburant',
      StockCategory.other => 'autre',
    };
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/stocks/achats/$endpoint'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_exploitation': exploitationId,
        'categorie': category.apiValue,
        'nom_intrant': _blankToNull(name),
        'id_fertilisant_reference': fertilizerReferenceId,
        'type_detail': _blankToNull(typeDetail),
        'composition': _blankToNull(composition),
        'matiere_active': _blankToNull(activeMatter),
        'forme_produit': _blankToNull(productForm),
        'variete': _blankToNull(variety),
        'culture_associee': _blankToNull(associatedCulture),
        'type_materiel_vegetal': _blankToNull(plantMaterialType),
        'type_carburant': _blankToNull(fuelType),
        'sous_type': _blankToNull(subType),
        'marque': _blankToNull(brand),
        'date_achat': _apiDate(purchaseDate),
        'fournisseur': _blankToNull(supplier),
        'quantite': quantity,
        'mode_quantite': _blankToNull(quantityMode),
        'nombre_sacs': bagCount,
        'poids_sac_kg': bagWeight,
        'unite': unit,
        'seuil_alerte': _numberOrNull(alertThreshold),
        'lot': _blankToNull(lot),
        'conditionnement': _blankToNull(conditionnement),
        'date_expiration': expirationDate == null
            ? null
            : _apiDate(expirationDate),
        'prix_total_paye': totalPaid,
      }),
    );
    final data = _decodeObject(response.body);

    if (_isSuccess(response.statusCode)) return;

    throw IntrantsStockApiException(
      _messageFrom(data, "Enregistrement de l'achat impossible"),
      response.statusCode,
    );
  }

  bool _isSuccess(int statusCode) => statusCode >= 200 && statusCode < 300;

  Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }

  String _messageFrom(Map<String, dynamic> data, String fallback) {
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.join(', ');
    return fallback;
  }
}

class FertilizerReferenceGroup {
  const FertilizerReferenceGroup({required this.group, required this.items});

  final String group;
  final List<FertilizerReference> items;

  factory FertilizerReferenceGroup.fromJson(Map<String, dynamic> json) {
    final rows = json['items'] is List ? json['items'] as List : const [];
    return FertilizerReferenceGroup(
      group: _text(json['groupe'], 'Autre'),
      items: rows
          .whereType<Map<String, dynamic>>()
          .map(FertilizerReference.fromJson)
          .toList(),
    );
  }
}

class FertilizerReference {
  const FertilizerReference({
    required this.id,
    required this.name,
    required this.group,
    this.composition,
    this.aliases,
  });

  final int id;
  final String name;
  final String group;
  final String? composition;
  final String? aliases;

  bool get isOther => name.toLowerCase().contains('autre');

  factory FertilizerReference.fromJson(Map<String, dynamic> json) {
    return FertilizerReference(
      id: _intValue(json['id_fertilisant_reference']),
      name: _text(json['nom_affiche'], 'Fertilisant'),
      group: _text(json['groupe_affichage'], 'Autre'),
      composition: _nullableText(json['composition_affichable']),
      aliases: _nullableText(json['aliases']),
    );
  }
}

class StockCultureOption {
  const StockCultureOption({required this.name, this.variety});

  final String name;
  final String? variety;

  factory StockCultureOption.fromJson(Map<String, dynamic> json) {
    return StockCultureOption(
      name: _text(json['nom_culture'], 'Culture'),
      variety: _nullableText(json['variete']),
    );
  }
}

class IntrantStockItem {
  const IntrantStockItem({
    required this.idIntrant,
    required this.idStock,
    required this.typeIntrant,
    required this.categoryLabel,
    required this.name,
    required this.stockQuantity,
    required this.weightedUnitPrice,
    required this.alert,
    required this.unit,
    required this.alertThreshold,
    this.subType,
    this.composition,
    this.activeMatter,
    this.productForm,
    this.variety,
    this.associatedCulture,
    this.plantMaterialType,
    this.brand,
    this.conditionnement,
    this.lastPurchaseDate,
    this.nextExpirationDate,
  });

  final int idIntrant;
  final int idStock;
  final String typeIntrant;
  final String categoryLabel;
  final String name;
  final String? subType;
  final String? composition;
  final String? activeMatter;
  final String? productForm;
  final String? variety;
  final String? associatedCulture;
  final String? plantMaterialType;
  final String? brand;
  final String? conditionnement;
  final double stockQuantity;
  final double weightedUnitPrice;
  final bool alert;
  final String unit;
  final double alertThreshold;
  final DateTime? lastPurchaseDate;
  final DateTime? nextExpirationDate;

  StockCategory get category => StockCategory.fromApi(typeIntrant);
  String get unitLabel =>
      unit.trim().isEmpty || unit == 'unite' ? 'unité' : unit;

  factory IntrantStockItem.fromJson(Map<String, dynamic> json) {
    return IntrantStockItem(
      idIntrant: _intValue(json['id_intrant']),
      idStock: _intValue(json['id_stock']),
      typeIntrant: '${json['type_intrant'] ?? ''}',
      categoryLabel: _text(json['categorie_label'], 'Articles'),
      name: _text(json['nom_intrant'], 'Article sans nom'),
      subType: _nullableText(json['sous_type'] ?? json['classe_article']),
      composition: _nullableText(json['composition']),
      activeMatter: _nullableText(json['matiere_active']),
      productForm: _nullableText(json['forme_produit']),
      variety: _nullableText(json['variete']),
      associatedCulture: _nullableText(json['culture_associee']),
      plantMaterialType: _nullableText(json['type_materiel_vegetal']),
      brand: _nullableText(json['marque']),
      conditionnement: _nullableText(json['conditionnement']),
      stockQuantity: _doubleValue(json['quantite_stock']),
      weightedUnitPrice: _doubleValue(json['prix_unitaire_pondere']),
      alert: json['en_alerte'] == true || '${json['en_alerte']}' == 'true',
      unit: _text(json['unite'], _defaultUnitFor('${json['type_intrant']}')),
      alertThreshold: _doubleValue(json['seuil_alerte']),
      lastPurchaseDate: _dateValue(json['dernier_achat']),
      nextExpirationDate: _dateValue(json['prochaine_expiration']),
    );
  }
}

class IntrantMovementsResult {
  const IntrantMovementsResult({required this.item, required this.movements});

  final IntrantStockItem item;
  final List<IntrantStockMovement> movements;

  factory IntrantMovementsResult.fromJson(
    Map<String, dynamic> json, {
    required IntrantStockItem fallback,
  }) {
    final intrant = json['intrant'] is Map<String, dynamic>
        ? json['intrant'] as Map<String, dynamic>
        : <String, dynamic>{};
    final movements = json['mouvements'] is List
        ? json['mouvements'] as List
        : const [];

    return IntrantMovementsResult(
      item: fallback.copyWith(
        stockQuantity: _doubleValue(
          intrant['quantite_stock'],
          fallback.stockQuantity,
        ),
        weightedUnitPrice: _doubleValue(
          intrant['prix_unitaire_pondere'],
          fallback.weightedUnitPrice,
        ),
      ),
      movements: movements
          .whereType<Map<String, dynamic>>()
          .map(IntrantStockMovement.fromJson)
          .toList(),
    );
  }
}

class IntrantStockMovement {
  const IntrantStockMovement({
    required this.id,
    required this.date,
    required this.type,
    required this.quantity,
    required this.unitPrice,
    this.unit,
    this.supplier,
    this.source,
    this.note,
    this.lot,
    this.conditionnement,
    this.expirationDate,
    this.operation,
    this.parcel,
  });

  final String id;
  final DateTime date;
  final String type;
  final double quantity;
  final double unitPrice;
  final String? unit;
  final String? supplier;
  final String? source;
  final String? note;
  final String? lot;
  final String? conditionnement;
  final DateTime? expirationDate;

  /// Travail qui a utilisé l'article, et la parcelle où il a eu lieu.
  final String? operation;
  final String? parcel;

  /// Une opération supprimée rend au stock ce qu'elle avait pris.
  bool get _isReturned => type.toLowerCase().contains('annulation');

  bool get isPositive {
    final normalized = type.toLowerCase();
    return normalized.contains('entree') ||
        normalized.contains('ajustement') ||
        _isReturned;
  }

  /// D'où vient l'article, ou à quoi il a servi. Les notes écrites par le
  /// serveur lui-même n'apprennent rien.
  String? get origin {
    final parts = [
      if (supplier != null)
        supplier!
      else if (operation != null) ...[
        operation!,
        ?parcel,
      ] else if (note != null && !_automaticNote.hasMatch(note!))
        note!,
      ?conditionnement,
      if (lot != null) 'lot $lot',
    ];
    return parts.isEmpty ? null : withAccents(parts.join(', '));
  }

  static final _automaticNote = RegExp('automatique|reconstruit');

  String get typeLabel {
    final normalized = type.toLowerCase();
    if (_isReturned) return 'Retour en stock';
    if (normalized.contains('utilisation')) return 'Utilisation';
    if (normalized.contains('perte')) return 'Perte';
    if (normalized.contains('transfert')) return 'Transfert';
    if (normalized.contains('ajustement')) return 'Ajustement';
    if (normalized.contains('sortie')) return 'Utilisation';
    return 'Achat';
  }

  double get totalPrice => quantity * unitPrice;

  factory IntrantStockMovement.fromJson(Map<String, dynamic> json) {
    return IntrantStockMovement(
      id: '${json['id_mouvement'] ?? ''}',
      date: _dateValue(json['date_mouvement']) ?? DateTime.now(),
      type: _text(json['type_mouvement'], 'mouvement'),
      quantity: _doubleValue(json['quantite']),
      unitPrice: _doubleValue(json['prix_unitaire']),
      unit: _nullableText(json['unite']),
      supplier: _nullableText(json['fournisseur']),
      source: _nullableText(json['source_module'] ?? json['source']),
      note: _nullableText(json['note']),
      lot: _nullableText(json['lot']),
      conditionnement: _nullableText(json['conditionnement']),
      expirationDate: _dateValue(json['date_expiration']),
      operation: _nullableText(json['nom_operation']),
      parcel: _nullableText(json['nom_parcelle']),
    );
  }
}

extension IntrantStockItemCopy on IntrantStockItem {
  IntrantStockItem copyWith({
    double? stockQuantity,
    double? weightedUnitPrice,
  }) {
    return IntrantStockItem(
      idIntrant: idIntrant,
      idStock: idStock,
      typeIntrant: typeIntrant,
      categoryLabel: categoryLabel,
      name: name,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      weightedUnitPrice: weightedUnitPrice ?? this.weightedUnitPrice,
      alert: alert,
      unit: unit,
      alertThreshold: alertThreshold,
      subType: subType,
      composition: composition,
      activeMatter: activeMatter,
      productForm: productForm,
      variety: variety,
      associatedCulture: associatedCulture,
      plantMaterialType: plantMaterialType,
      brand: brand,
      conditionnement: conditionnement,
      lastPurchaseDate: lastPurchaseDate,
      nextExpirationDate: nextExpirationDate,
    );
  }
}

class IntrantsStockApiException implements Exception {
  const IntrantsStockApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}

String _apiDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

String formatStockDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

String formatStockNumber(double value) => formatQuantity(value);

int _intValue(dynamic value, [int fallback = 0]) {
  return int.tryParse('${value ?? ''}') ?? fallback;
}

double _doubleValue(dynamic value, [double fallback = 0]) {
  return double.tryParse('${value ?? ''}') ?? fallback;
}

double? _numberOrNull(String? value) {
  final text = value?.trim().replaceAll(',', '.');
  if (text == null || text.isEmpty) return null;
  return double.tryParse(text);
}

String _text(dynamic value, String fallback) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return fallback;
  return text;
}

String? _nullableText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return text;
}

DateTime? _dateValue(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.length < 10) return null;
  return DateTime.tryParse(text.substring(0, 10));
}

String? _blankToNull(String? value) {
  final text = value?.trim();
  if (text == null || text.isEmpty) return null;
  return text;
}

String _defaultUnitFor(String category) {
  return switch (StockCategory.fromApi(category)) {
    StockCategory.phyto => 'L',
    StockCategory.fuel => 'L',
    StockCategory.other => 'unite',
    _ => 'kg',
  };
}
