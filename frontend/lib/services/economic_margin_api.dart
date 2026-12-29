import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

import '../utils/french_text.dart';

class EconomicMarginApi {
  EconomicMarginApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<EconomicParcelMargin>> marginsByParcel({
    required int exploitationId,
    int? year,
    int? month,
    int? parcelId,
    String? culture,
    bool campaignClosed = false,
  }) async {
    final params = <String, String>{
      'idExploitation': '$exploitationId',
      'campagneCloturee': '$campaignClosed',
      if (year != null) 'annee': '$year',
      if (month != null) 'mois': '$month',
      if (parcelId != null) 'idParcelle': '$parcelId',
      if (culture != null && culture.trim().isNotEmpty)
        'culture': culture.trim(),
    };
    final uri = Uri.parse(
      '${AuthApi.baseUrl}/gestion-economique/marges/parcelle',
    ).replace(queryParameters: params);
    final response = await _client.get(uri);
    final data = _handleList(response, 'Chargement des marges impossible.');
    return data.map(EconomicParcelMargin.fromJson).toList();
  }

  /// Marges de [year], ou de l'année d'avant si rien n'y est encore
  /// enregistré : début janvier, on ouvre sur la campagne qui vient de finir.
  Future<(int, List<EconomicParcelMargin>)> latestMargins({
    required int exploitationId,
    required int year,
    int? parcelId,
  }) async {
    Future<List<EconomicParcelMargin>> read(int year) => marginsByParcel(
      exploitationId: exploitationId,
      parcelId: parcelId,
      year: year,
    );
    final rows = await read(year);
    if (rows.any((row) => row.hasActivity)) return (year, rows);
    final previous = await read(year - 1);
    return previous.any((row) => row.hasActivity)
        ? (year - 1, previous)
        : (year, rows);
  }

  Future<List<EconomicParcelMargin>> parcelComparison({
    required int exploitationId,
    int? year,
    String? culture,
    bool campaignClosed = false,
  }) {
    return marginsByParcel(
      exploitationId: exploitationId,
      year: year,
      culture: culture,
      campaignClosed: campaignClosed,
    );
  }

  Future<EconomicMarginDetails> marginDetails({
    required int parcelId,
    int? year,
    bool campaignClosed = false,
  }) async {
    final uri =
        Uri.parse(
          '${AuthApi.baseUrl}/gestion-economique/parcelles/$parcelId/marge-details',
        ).replace(
          queryParameters: {
            if (year != null) 'annee': '$year',
            'campagneCloturee': '$campaignClosed',
          },
        );
    final response = await _client.get(uri);
    final data = _handleObject(
      response,
      'Chargement du détail de marge impossible.',
    );
    return EconomicMarginDetails.fromJson(data);
  }

  Future<EconomicFinalBilan> finalCampaignBilan({
    required int parcelId,
    int? parcelleCultureId,
  }) async {
    final uri =
        Uri.parse(
          '${AuthApi.baseUrl}/gestion-economique/parcelles/$parcelId/bilan-final',
        ).replace(
          queryParameters: {
            if (parcelleCultureId != null)
              'parcelleCultureId': '$parcelleCultureId',
          },
        );
    final response = await _client.get(uri);
    final data = _handleObject(
      response,
      'Chargement du bilan économique final impossible.',
    );
    return EconomicFinalBilan.fromJson(data);
  }

  Future<List<EconomicMarginYearHistory>> parcelHistory({
    required int parcelId,
  }) async {
    final uri = Uri.parse(
      '${AuthApi.baseUrl}/gestion-economique/parcelles/$parcelId/historique',
    );
    final response = await _client.get(uri);
    final data = _handleList(
      response,
      'Chargement de l’historique économique impossible.',
    );
    return data.map(EconomicMarginYearHistory.fromJson).toList();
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
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
      }
      return const <Map<String, dynamic>>[];
    }
    final data = _decodeObject(response.body);
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) {
      throw EconomicMarginApiException(message);
    }
    if (message is List && message.isNotEmpty) {
      throw EconomicMarginApiException(message.join(', '));
    }
    throw EconomicMarginApiException(fallback);
  }

  Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }

  Map<String, dynamic> _handleObject(http.Response response, String fallback) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return _decodeObject(response.body);
    }
    final data = _decodeObject(response.body);
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) {
      throw EconomicMarginApiException(message);
    }
    if (message is List && message.isNotEmpty) {
      throw EconomicMarginApiException(message.join(', '));
    }
    throw EconomicMarginApiException(fallback);
  }
}

class EconomicParcelMargin {
  const EconomicParcelMargin({
    required this.parcelId,
    required this.parcelName,
    required this.culture,
    required this.variety,
    required this.surface,
    required this.salesCount,
    required this.revenue,
    required this.directCosts,
    required this.chargesVente,
    required this.fixedCosts,
    required this.grossMargin,
    required this.completeMargin,
    required this.grossMarginPerHa,
    required this.completeMarginPerHa,
    required this.grossMarginRate,
    required this.completeMarginRate,
    required this.status,
    required this.campaignStatus,
    required this.message,
    required this.costBreakdown,
  });

  final int parcelId;
  final String parcelName;
  final String? culture;
  final String? variety;
  final double? surface;
  final int salesCount;
  final double revenue;
  final double directCosts;
  final double chargesVente;
  final double? fixedCosts;
  final double grossMargin;
  final double? completeMargin;
  final double? grossMarginPerHa;
  final double? completeMarginPerHa;
  final double? grossMarginRate;
  final double? completeMarginRate;
  final String status;
  final String campaignStatus;
  final String message;
  final EconomicMarginCostBreakdown costBreakdown;

  /// Des ventes ou des dépenses ont été enregistrées.
  bool get hasActivity => revenue != 0 || directCosts != 0;

  /// La campagne est clôturée : ces chiffres ne bougeront plus.
  bool get isFinal => campaignStatus.toUpperCase().startsWith('FINAL');

  /// Marge affichée : nette si elle est connue, brute sinon.
  double get margin => completeMargin ?? grossMargin;

  /// Charges retirées des recettes pour obtenir [margin] : toutes
  /// quand la marge nette est connue, sinon les seules charges directes.
  double get deductedCharges => completeMargin == null
      ? directCosts
      : directCosts + chargesVente + (fixedCosts ?? 0);

  factory EconomicParcelMargin.fromJson(Map<String, dynamic> json) {
    return EconomicParcelMargin(
      parcelId: _asInt(json['idParcelle']),
      parcelName: _text(json['nomParcelle'], 'Parcelle'),
      culture: _optionalText(json['culture']),
      variety: _optionalText(json['variete']),
      surface: _asNullableDouble(json['surface']),
      salesCount: _asInt(json['nombreVentes']),
      revenue: _asDouble(json['recettes']),
      directCosts: _asDouble(json['coutsDirects']),
      chargesVente: _asDouble(json['chargesVente']),
      fixedCosts: _asNullableDouble(json['coutsFixesImputes']),
      grossMargin: _asDouble(json['margeBrute']),
      completeMargin: _asNullableDouble(json['margeComplete']),
      grossMarginPerHa: _asNullableDouble(json['margeBruteParHa']),
      completeMarginPerHa: _asNullableDouble(json['margeCompleteParHa']),
      grossMarginRate: _asNullableDouble(json['tauxMargeBrute']),
      completeMarginRate: _asNullableDouble(json['tauxMargeComplete']),
      status: _text(json['statut'], 'PROVISOIRE'),
      campaignStatus: _text(json['statutCampagne'], 'PROVISOIRE'),
      message: _text(
        json['message'],
        "Marge provisoire calculée à partir des données enregistrées.",
      ),
      costBreakdown: EconomicMarginCostBreakdown.fromJson(
        json['detailCouts'] is Map
            ? Map<String, dynamic>.from(json['detailCouts'] as Map)
            : const <String, dynamic>{},
      ),
    );
  }
}

class EconomicMarginCostBreakdown {
  const EconomicMarginCostBreakdown({
    required this.intrants,
    required this.fuel,
    required this.equipment,
    required this.occasionalLabor,
    required this.others,
  });

  final double intrants;
  final double fuel;
  final double equipment;
  final double occasionalLabor;
  final double others;

  double get total => intrants + fuel + equipment + occasionalLabor + others;

  factory EconomicMarginCostBreakdown.fromJson(Map<String, dynamic> json) {
    return EconomicMarginCostBreakdown(
      intrants: _asDouble(json['intrants']),
      fuel: _asDouble(json['carburant']),
      equipment: _asDouble(json['equipements']),
      occasionalLabor: _asDouble(json['mainOeuvreOccasionnelle']),
      others: _asDouble(json['autres']),
    );
  }
}

class EconomicMarginApiException implements Exception {
  const EconomicMarginApiException(this.message);

  final String message;
}

class EconomicMarginDetails {
  const EconomicMarginDetails({
    required this.parcelId,
    required this.parcelName,
    required this.culture,
    required this.variety,
    required this.surface,
    required this.year,
    required this.revenue,
    required this.directCosts,
    required this.fixedCosts,
    required this.grossMargin,
    required this.completeMargin,
    required this.status,
    required this.message,
    required this.chargeSummary,
    required this.sales,
    required this.costs,
  });

  final int parcelId;
  final String parcelName;
  final String? culture;
  final String? variety;
  final double? surface;
  final int? year;
  final double revenue;
  final double directCosts;
  final double? fixedCosts;
  final double grossMargin;
  final double? completeMargin;
  final String status;
  final String message;
  final EconomicMarginChargeSummary chargeSummary;
  final List<EconomicMarginSaleDetail> sales;
  final List<EconomicMarginCostDetail> costs;

  factory EconomicMarginDetails.fromJson(Map<String, dynamic> json) {
    return EconomicMarginDetails(
      parcelId: _asInt(json['idParcelle']),
      parcelName: _text(json['nomParcelle'], 'Parcelle'),
      culture: _optionalText(json['culture']),
      variety: _optionalText(json['variete']),
      surface: _asNullableDouble(json['surface']),
      year: json['annee'] == null ? null : _asInt(json['annee']),
      revenue: _asDouble(json['recettesTotales']),
      directCosts: _asDouble(json['chargesTotales']),
      fixedCosts: _asNullableDouble(json['coutsFixesImputes']),
      grossMargin: _asDouble(json['margeBrute']),
      completeMargin: _asNullableDouble(json['margeComplete']),
      status: _text(json['statut'], 'PROVISOIRE'),
      message: _text(
        json['message'],
        'Les résultats sont provisoires et peuvent évoluer.',
      ),
      chargeSummary: EconomicMarginChargeSummary.fromJson(
        json['syntheseCharges'] is Map
            ? Map<String, dynamic>.from(json['syntheseCharges'] as Map)
            : const <String, dynamic>{},
      ),
      sales: (json['ventes'] is List ? json['ventes'] as List : const [])
          .whereType<Map>()
          .map(
            (row) => EconomicMarginSaleDetail.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList(),
      costs: (json['couts'] is List ? json['couts'] as List : const [])
          .whereType<Map>()
          .map(
            (row) => EconomicMarginCostDetail.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList(),
    );
  }
}

class EconomicFinalBilan {
  const EconomicFinalBilan({
    required this.parcelId,
    required this.parcelleCultureId,
    required this.parcelName,
    required this.culture,
    required this.variety,
    required this.campaign,
    required this.surface,
    required this.dateDebut,
    required this.dateFin,
    required this.dateCloture,
    required this.closureDataStatus,
    required this.summary,
    required this.chargeSummary,
    required this.production,
    required this.sales,
    required this.costs,
    required this.warnings,
    required this.message,
  });

  final int parcelId;
  final int parcelleCultureId;
  final String parcelName;
  final String? culture;
  final String? variety;
  final String? campaign;
  final double? surface;
  final String? dateDebut;
  final String? dateFin;
  final String? dateCloture;
  final String? closureDataStatus;
  final EconomicFinalBilanSummary summary;
  final EconomicFinalBilanCharges chargeSummary;
  final EconomicFinalBilanProduction production;
  final List<EconomicMarginSaleDetail> sales;
  final List<EconomicMarginCostDetail> costs;
  final List<String> warnings;
  final String message;

  factory EconomicFinalBilan.fromJson(Map<String, dynamic> json) {
    return EconomicFinalBilan(
      parcelId: _asInt(json['idParcelle']),
      parcelleCultureId: _asInt(json['idParcelleCulture']),
      parcelName: _text(json['nomParcelle'], 'Parcelle'),
      culture: _optionalText(json['culture']),
      variety: _optionalText(json['variete']),
      campaign: _optionalText(json['campagne']),
      surface: _asNullableDouble(json['surface']),
      dateDebut: _optionalText(json['dateDebut']),
      dateFin: _optionalText(json['dateFin']),
      dateCloture: _optionalText(json['dateCloture']),
      closureDataStatus: _optionalText(json['statutDonneesCloture']),
      summary: EconomicFinalBilanSummary.fromJson(
        json['synthese'] is Map
            ? Map<String, dynamic>.from(json['synthese'] as Map)
            : const <String, dynamic>{},
      ),
      chargeSummary: EconomicFinalBilanCharges.fromJson(
        json['syntheseCharges'] is Map
            ? Map<String, dynamic>.from(json['syntheseCharges'] as Map)
            : const <String, dynamic>{},
      ),
      production: EconomicFinalBilanProduction.fromJson(
        json['production'] is Map
            ? Map<String, dynamic>.from(json['production'] as Map)
            : const <String, dynamic>{},
      ),
      sales: (json['ventes'] is List ? json['ventes'] as List : const [])
          .whereType<Map>()
          .map(
            (row) => EconomicMarginSaleDetail.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList(),
      costs: (json['couts'] is List ? json['couts'] as List : const [])
          .whereType<Map>()
          .map(
            (row) => EconomicMarginCostDetail.fromJson(
              Map<String, dynamic>.from(row),
            ),
          )
          .toList(),
      warnings:
          (json['avertissements'] is List
                  ? json['avertissements'] as List
                  : const [])
              .map((value) => '$value'.trim())
              .where((value) => value.isNotEmpty)
              .toList(),
      message: _text(
        json['message'],
        'Bilan économique final calculé après clôture de la campagne.',
      ),
    );
  }
}

class EconomicFinalBilanSummary {
  const EconomicFinalBilanSummary({
    required this.revenue,
    required this.directCosts,
    required this.salesCharges,
    required this.fixedCosts,
    required this.totalCost,
    required this.grossMargin,
    required this.marginAfterSalesCharges,
    required this.completeMargin,
    required this.grossMarginRate,
    required this.marginAfterSalesChargesRate,
    required this.completeMarginRate,
    required this.revenuePerHa,
    required this.totalCostPerHa,
    required this.completeMarginPerHa,
    required this.salesCount,
    required this.operationsCount,
  });

  final double revenue;
  final double directCosts;
  final double salesCharges;
  final double? fixedCosts;
  final double? totalCost;
  final double grossMargin;
  final double marginAfterSalesCharges;
  final double? completeMargin;
  final double? grossMarginRate;
  final double? marginAfterSalesChargesRate;
  final double? completeMarginRate;
  final double? revenuePerHa;
  final double? totalCostPerHa;
  final double? completeMarginPerHa;
  final int salesCount;
  final int operationsCount;

  factory EconomicFinalBilanSummary.fromJson(Map<String, dynamic> json) {
    return EconomicFinalBilanSummary(
      revenue: _asDouble(json['recettesTotales']),
      directCosts: _asDouble(json['coutsDirects']),
      salesCharges: _asDouble(json['chargesVente']),
      fixedCosts: _asNullableDouble(json['coutsFixesImputes']),
      totalCost: _asNullableDouble(json['coutTotal']),
      grossMargin: _asDouble(json['margeBrute']),
      marginAfterSalesCharges: _asDouble(json['margeApresChargesVente']),
      completeMargin: _asNullableDouble(json['margeComplete']),
      grossMarginRate: _asNullableDouble(json['tauxMargeBrute']),
      marginAfterSalesChargesRate: _asNullableDouble(
        json['tauxMargeApresChargesVente'],
      ),
      completeMarginRate: _asNullableDouble(json['tauxMargeComplete']),
      revenuePerHa: _asNullableDouble(json['recetteParHa']),
      totalCostPerHa: _asNullableDouble(json['coutTotalParHa']),
      completeMarginPerHa: _asNullableDouble(json['margeCompleteParHa']),
      salesCount: _asInt(json['nombreVentes']),
      operationsCount: _asInt(json['nombreOperations']),
    );
  }
}

class EconomicFinalBilanCharges {
  const EconomicFinalBilanCharges({
    required this.intrants,
    required this.equipment,
    required this.fuel,
    required this.occasionalLabor,
    required this.permanentLabor,
    required this.others,
    required this.salesCharges,
  });

  final double intrants;
  final double equipment;
  final double fuel;
  final double occasionalLabor;
  final double? permanentLabor;
  final double others;
  final double salesCharges;

  double get directTotal =>
      intrants + equipment + fuel + occasionalLabor + others;

  factory EconomicFinalBilanCharges.fromJson(Map<String, dynamic> json) {
    return EconomicFinalBilanCharges(
      intrants: _asDouble(json['intrants']),
      equipment: _asDouble(json['equipements']),
      fuel: _asDouble(json['carburant']),
      occasionalLabor: _asDouble(json['mainOeuvreOccasionnelle']),
      permanentLabor: _asNullableDouble(json['mainOeuvrePermanenteImputee']),
      others: _asDouble(json['autres']),
      salesCharges: _asDouble(json['chargesVente']),
    );
  }
}

class EconomicFinalBilanProduction {
  const EconomicFinalBilanProduction({
    required this.harvestCount,
    required this.lotCount,
    required this.salesCount,
    required this.unit,
    required this.harvestedQuantity,
    required this.initialLotQuantity,
    required this.soldQuantity,
    required this.remainingQuantity,
    required this.revenue,
    required this.averageSalePrice,
  });

  final int harvestCount;
  final int lotCount;
  final int salesCount;
  final String? unit;
  final double? harvestedQuantity;
  final double? initialLotQuantity;
  final double? soldQuantity;
  final double? remainingQuantity;
  final double revenue;
  final double? averageSalePrice;

  factory EconomicFinalBilanProduction.fromJson(Map<String, dynamic> json) {
    return EconomicFinalBilanProduction(
      harvestCount: _asInt(json['nombreRecoltes']),
      lotCount: _asInt(json['nombreLots']),
      salesCount: _asInt(json['nombreVentes']),
      unit: _optionalText(json['unite']),
      harvestedQuantity: _asNullableDouble(json['quantiteRecoltee']),
      initialLotQuantity: _asNullableDouble(json['quantiteLotsInitiale']),
      soldQuantity: _asNullableDouble(json['quantiteVendue']),
      remainingQuantity: _asNullableDouble(json['quantiteRestante']),
      revenue: _asDouble(json['recettes']),
      averageSalePrice: _asNullableDouble(json['prixVenteMoyen']),
    );
  }
}

class EconomicMarginChargeSummary {
  const EconomicMarginChargeSummary({
    required this.intrants,
    required this.equipment,
    required this.fuel,
    required this.occasionalLabor,
    required this.permanentLabor,
    required this.others,
  });

  final double intrants;
  final double equipment;
  final double fuel;
  final double occasionalLabor;
  final double? permanentLabor;
  final double others;

  double get directTotal =>
      intrants + equipment + fuel + occasionalLabor + others;

  factory EconomicMarginChargeSummary.fromJson(Map<String, dynamic> json) {
    return EconomicMarginChargeSummary(
      intrants: _asDouble(json['intrants']),
      equipment: _asDouble(json['equipements']),
      fuel: _asDouble(json['carburant']),
      occasionalLabor: _asDouble(json['mainOeuvreOccasionnelle']),
      permanentLabor: _asNullableDouble(json['mainOeuvrePermanenteImputee']),
      others: _asDouble(json['autres']),
    );
  }
}

class EconomicMarginSaleDetail {
  const EconomicMarginSaleDetail({
    required this.date,
    required this.product,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    required this.totalAmount,
    this.chargesVente,
    this.chargesVenteUnitaire,
    this.coutRevientUnitaire,
    this.coutTotalUnitaire,
    this.margeBruteUnitaire,
    this.margeNetteUnitaire,
    this.montantNet,
    required this.client,
  });

  final String? date;
  final String product;
  final double quantity;
  final String unit;
  final double unitPrice;
  final double totalAmount;
  final double? chargesVente;
  final double? chargesVenteUnitaire;
  final double? coutRevientUnitaire;
  final double? coutTotalUnitaire;
  final double? margeBruteUnitaire;
  final double? margeNetteUnitaire;
  final double? montantNet;
  final String? client;

  factory EconomicMarginSaleDetail.fromJson(Map<String, dynamic> json) {
    return EconomicMarginSaleDetail(
      date: _optionalText(json['date']),
      product: _text(json['produit'], 'Produit'),
      quantity: _asDouble(json['quantite']),
      unit: _text(json['unite'], 'kg'),
      unitPrice: _asDouble(json['prixUnitaire']),
      totalAmount: _asDouble(json['montantTotal']),
      chargesVente: _asNullableDouble(json['chargesVente']),
      chargesVenteUnitaire: _asNullableDouble(json['chargesVenteUnitaire']),
      coutRevientUnitaire: _asNullableDouble(json['coutRevientUnitaire']),
      coutTotalUnitaire: _asNullableDouble(json['coutTotalUnitaire']),
      margeBruteUnitaire: _asNullableDouble(json['margeBruteUnitaire']),
      margeNetteUnitaire: _asNullableDouble(json['margeNetteUnitaire']),
      montantNet: _asNullableDouble(json['montantNet']),
      client: _optionalText(json['client']),
    );
  }
}

class EconomicMarginCostDetail {
  const EconomicMarginCostDetail({
    required this.date,
    required this.operation,
    required this.inputCost,
    required this.equipmentCost,
    required this.fuelCost,
    required this.laborCost,
    required this.otherCost,
    required this.totalCost,
  });

  final String? date;
  final String operation;
  final double inputCost;
  final double equipmentCost;
  final double fuelCost;
  final double laborCost;
  final double otherCost;
  final double totalCost;

  factory EconomicMarginCostDetail.fromJson(Map<String, dynamic> json) {
    return EconomicMarginCostDetail(
      date: _optionalText(json['date']),
      operation: withAccents(_text(json['operation'], 'Opération')),
      inputCost: _asDouble(json['coutIntrants']),
      equipmentCost: _asDouble(json['coutEquipements']),
      fuelCost: _asDouble(json['coutCarburant']),
      laborCost: _asDouble(json['coutMainOeuvre']),
      otherCost: _asDouble(json['autres']),
      totalCost: _asDouble(json['coutTotal']),
    );
  }
}

class EconomicMarginYearHistory {
  const EconomicMarginYearHistory({
    required this.year,
    required this.revenue,
    required this.directCharges,
    required this.fixedCosts,
    required this.charges,
    required this.grossMargin,
    required this.completeMargin,
    required this.margin,
    required this.status,
    required this.message,
  });

  final int year;
  final double revenue;
  final double directCharges;
  final double? fixedCosts;
  final double charges;
  final double grossMargin;
  final double? completeMargin;
  final double margin;
  final String status;
  final String message;

  factory EconomicMarginYearHistory.fromJson(Map<String, dynamic> json) {
    return EconomicMarginYearHistory(
      year: _asInt(json['annee']),
      revenue: _asDouble(json['recettes']),
      directCharges: _asDouble(json['chargesDirectes']),
      fixedCosts: _asNullableDouble(json['coutsFixesImputes']),
      charges: _asDouble(json['charges']),
      grossMargin: _asDouble(json['margeBrute']),
      completeMargin: _asNullableDouble(json['margeComplete']),
      margin: _asDouble(json['marge']),
      status: _text(json['statut'], 'PROVISOIRE'),
      message: _text(
        json['message'],
        'Les résultats sont provisoires et peuvent évoluer.',
      ),
    );
  }
}

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}') ?? 0;
}

double _asDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}') ?? 0;
}

double? _asNullableDouble(dynamic value) {
  if (value == null || value == '') return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

String _text(dynamic value, String fallback) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? fallback : text;
}

String? _optionalText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? null : text;
}
