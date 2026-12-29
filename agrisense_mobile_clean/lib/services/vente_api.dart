import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

class VenteApi {
  VenteApi({http.Client? client}) : _client = client ?? ApiClient();

  static const Duration _requestTimeout = Duration(seconds: 25);

  final http.Client _client;

  Future<List<ParcelSale>> findByParcel(int parcelId) async {
    final response = await _withTimeout(
      _client.get(Uri.parse('${AuthApi.baseUrl}/ventes/parcelle/$parcelId')),
      'Chargement des ventes trop long. Vérifiez la connexion puis réessayez.',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ParcelSale.fromJson)
          .toList();
    }
    throw VenteApiException(
      _message(response.body, 'Chargement des ventes impossible'),
      response.statusCode,
    );
  }

  Future<List<ParcelSale>> findByExploitation(int exploitationId) async {
    final response = await _withTimeout(
      _client.get(
        Uri.parse('${AuthApi.baseUrl}/ventes/exploitation/$exploitationId'),
      ),
      'Chargement des ventes trop long. Vérifiez la connexion puis réessayez.',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ParcelSale.fromJson)
          .toList();
    }
    throw VenteApiException(
      _message(response.body, 'Chargement des ventes impossible'),
      response.statusCode,
    );
  }

  Future<ParcelSalesSummary> summaryByParcel(int parcelId) async {
    final response = await _withTimeout(
      _client.get(
        Uri.parse('${AuthApi.baseUrl}/ventes/parcelle/$parcelId/resume'),
      ),
      'Chargement du résumé trop long. Vérifiez la connexion puis réessayez.',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return ParcelSalesSummary.fromJson(_decodeObject(response.body));
    }
    throw VenteApiException(
      _message(response.body, 'Chargement du résumé impossible'),
      response.statusCode,
    );
  }

  Future<ParcelSalesSummary> summaryByExploitation(int exploitationId) async {
    final response = await _withTimeout(
      _client.get(
        Uri.parse(
          '${AuthApi.baseUrl}/ventes/exploitation/$exploitationId/resume',
        ),
      ),
      'Chargement du résumé trop long. Vérifiez la connexion puis réessayez.',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return ParcelSalesSummary.fromJson(_decodeObject(response.body));
    }
    throw VenteApiException(
      _message(response.body, 'Chargement du résumé impossible'),
      response.statusCode,
    );
  }

  /// Enregistre une vente, ou corrige celle de [saleId]. Le serveur remet le
  /// stock du lot à jour dans les deux cas.
  Future<ParcelSale> saveSale({
    int? saleId,
    required int? lotId,
    required String saleDate,
    required double quantity,
    required String unit,
    String? otherUnitLabel,
    required double totalAmountMad,
    double? coutTransport,
    double? coutEmballage,
    double? coutCommission,
    double? coutManutention,
    double? autresChargesVente,
    String? buyer,
    String? salesChannel,
    String? otherSalesChannel,
    String? note,
  }) async {
    final body = jsonEncode({
      'id_lot_recolte': ?lotId,
      'date_vente': saleDate,
      'quantite_vendue': quantity,
      'unite_quantite': unit,
      'unite_autre_libelle': _blankToNull(otherUnitLabel),
      'montant_total_recu_mad': totalAmountMad,
      'cout_transport': coutTransport ?? 0,
      'cout_emballage': coutEmballage ?? 0,
      'cout_commission': coutCommission ?? 0,
      'cout_manutention': coutManutention ?? 0,
      'autres_charges_vente': autresChargesVente ?? 0,
      'acheteur': _blankToNull(buyer),
      'canal_vente': _blankToNull(salesChannel),
      'canal_vente_autre': _blankToNull(otherSalesChannel),
      'remarque': _blankToNull(note),
    });
    const headers = {'Content-Type': 'application/json'};
    final url = '${AuthApi.baseUrl}/ventes';
    final response = await _withTimeout(
      saleId == null
          ? _client.post(Uri.parse(url), headers: headers, body: body)
          : _client.put(
              Uri.parse('$url/$saleId'),
              headers: headers,
              body: body,
            ),
      'Le serveur met trop de temps à enregistrer la vente. Réessayez dans quelques secondes.',
    );

    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final saleJson = data['vente'];
      if (saleJson is Map<String, dynamic>) {
        return ParcelSale.fromJson(saleJson);
      }
      return ParcelSale.fromJson(data);
    }
    throw VenteApiException(
      _message(response.body, 'La vente n’a pas pu être enregistrée.'),
      response.statusCode,
    );
  }

  /// Supprime une vente : la quantité vendue revient dans son lot.
  Future<void> deleteSale(int saleId) async {
    final response = await _withTimeout(
      _client.delete(Uri.parse('${AuthApi.baseUrl}/ventes/$saleId')),
      'Le serveur met trop de temps à répondre. Réessayez dans quelques secondes.',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw VenteApiException(
      _message(response.body, 'La vente n’a pas pu être supprimée.'),
      response.statusCode,
    );
  }

  static Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is List && decoded.isNotEmpty) {
      final first = decoded.first;
      if (first is Map<String, dynamic>) return first;
    }
    return <String, dynamic>{};
  }

  static String _message(String body, String fallback) {
    final data = _decodeObject(body);
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.join(', ');
    return fallback;
  }

  Future<LotUnitCost> getLotUnitCost(int lotId) async {
    final response = await _withTimeout(
      _client.get(
        Uri.parse('${AuthApi.baseUrl}/ventes/lot-recolte/$lotId/cout-revient'),
      ),
      'Chargement du coût de revient trop long. Vérifiez la connexion puis réessayez.',
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return LotUnitCost.fromJson(_decodeObject(response.body));
    }
    throw VenteApiException(
      _message(response.body, 'Chargement du coût de revient impossible'),
      response.statusCode,
    );
  }

  static String? _blankToNull(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  static Future<http.Response> _withTimeout(
    Future<http.Response> request,
    String message,
  ) {
    return request.timeout(
      _requestTimeout,
      onTimeout: () => throw VenteApiException(message, 408),
    );
  }
}

class ParcelSale {
  const ParcelSale({
    required this.id,
    required this.product,
    required this.saleDate,
    required this.quantity,
    required this.unit,
    required this.totalAmountMad,
    required this.unitPriceMad,
    this.lotId,
    this.lotNumber,
    this.sourceParcel,
    this.buyer,
    this.salesChannel,
    this.otherSalesChannel,
    this.note,
    this.coutTransport,
    this.coutEmballage,
    this.coutCommission,
    this.coutManutention,
    this.autresChargesVente,
    this.totalChargesVente,
    this.coutTransportUnitaireMad,
    this.coutEmballageUnitaireMad,
    this.coutCommissionUnitaireMad,
    this.coutManutentionUnitaireMad,
    this.autresChargesVenteUnitaireMad,
    this.totalChargesVenteUnitaireMad,
    this.coutProductionUnitaireMad,
    this.coutRevientUnitaireMad,
    this.coutTotalUnitaireMad,
    this.margeBruteUnitaireMad,
    this.margeNetteUnitaireMad,
    this.montantNetRecuMad,
  });

  final int id;
  final String product;
  final String? saleDate;
  final double quantity;
  final String unit;
  final double totalAmountMad;
  final double unitPriceMad;
  final int? lotId;
  final String? lotNumber;
  final String? sourceParcel;
  final String? buyer;
  final String? salesChannel;

  /// Précision quand [salesChannel] vaut « autre ».
  final String? otherSalesChannel;
  final String? note;
  final double? coutTransport;
  final double? coutEmballage;
  final double? coutCommission;
  final double? coutManutention;
  final double? autresChargesVente;
  final double? totalChargesVente;
  final double? coutTransportUnitaireMad;
  final double? coutEmballageUnitaireMad;
  final double? coutCommissionUnitaireMad;
  final double? coutManutentionUnitaireMad;
  final double? autresChargesVenteUnitaireMad;
  final double? totalChargesVenteUnitaireMad;
  final double? coutProductionUnitaireMad;
  final double? coutRevientUnitaireMad;
  final double? coutTotalUnitaireMad;
  final double? margeBruteUnitaireMad;
  final double? margeNetteUnitaireMad;
  final double? montantNetRecuMad;

  factory ParcelSale.fromJson(Map<String, dynamic> json) {
    final unit = _text(
      json['unite_effective'] ??
          json['unite_autre_libelle'] ??
          json['unite_quantite'],
      'kg',
    );
    final totalChargesUnit = _double(
      json['total_charges_vente_unitaire_mad'] ??
          json['total_charges_vente_unitaire_effectif_mad'],
    );
    final coutTotal = _double(json['cout_total_unitaire_mad']);
    final coutProduction =
        _double(json['cout_production_unitaire_mad']) ??
        (coutTotal != null && totalChargesUnit != null
            ? coutTotal - totalChargesUnit
            : null);
    final coutRevient = _double(json['cout_revient_unitaire_mad']) ?? coutTotal;
    return ParcelSale(
      id: int.tryParse('${json['id_vente'] ?? ''}') ?? 0,
      product: _text(
        json['produit_vendu'] ?? json['produit_vendu_snapshot'],
        'Produit',
      ),
      saleDate: _optionalText(json['date_vente']),
      quantity: _double(json['quantite_vendue']) ?? 0,
      unit: unit,
      totalAmountMad:
          _double(
            json['montant_total_effectif'] ?? json['montant_total_recu_mad'],
          ) ??
          0,
      unitPriceMad:
          _double(
            json['prix_unitaire_effectif'] ??
                json['prix_unitaire_calcule_mad'] ??
                json['prix_unitaire'],
          ) ??
          0,
      lotId: int.tryParse('${json['id_lot_recolte'] ?? ''}'),
      lotNumber: _optionalText(json['numero_lot']),
      sourceParcel: _optionalText(json['nom_parcelle']),
      buyer: _optionalText(json['acheteur'] ?? json['nom_client']),
      salesChannel: _optionalText(json['canal_vente']),
      otherSalesChannel: _optionalText(json['canal_vente_autre']),
      note: _optionalText(json['remarque']),
      coutTransport: _double(json['cout_transport']),
      coutEmballage: _double(json['cout_emballage']),
      coutCommission: _double(json['cout_commission']),
      coutManutention: _double(json['cout_manutention']),
      autresChargesVente: _double(json['autres_charges_vente']),
      totalChargesVente: _double(json['total_charges_vente']),
      coutTransportUnitaireMad: _double(
        json['cout_transport_unitaire_mad'] ??
            json['cout_transport_unitaire_effectif_mad'],
      ),
      coutEmballageUnitaireMad: _double(
        json['cout_emballage_unitaire_mad'] ??
            json['cout_emballage_unitaire_effectif_mad'],
      ),
      coutCommissionUnitaireMad: _double(
        json['cout_commission_unitaire_mad'] ??
            json['cout_commission_unitaire_effectif_mad'],
      ),
      coutManutentionUnitaireMad: _double(
        json['cout_manutention_unitaire_mad'] ??
            json['cout_manutention_unitaire_effectif_mad'],
      ),
      autresChargesVenteUnitaireMad: _double(
        json['autres_charges_vente_unitaire_mad'] ??
            json['autres_charges_vente_unitaire_effectif_mad'],
      ),
      totalChargesVenteUnitaireMad: totalChargesUnit,
      coutProductionUnitaireMad: coutProduction,
      coutRevientUnitaireMad: coutRevient,
      coutTotalUnitaireMad: coutTotal ?? coutRevient,
      margeBruteUnitaireMad: _double(json['marge_brute_unitaire_mad']),
      margeNetteUnitaireMad: _double(json['marge_nette_unitaire_mad']),
      montantNetRecuMad: _double(json['montant_net_recu_mad']),
    );
  }

  static String _text(dynamic value, String fallback) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return fallback;
    return text;
  }

  static String? _optionalText(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    return text;
  }

  static double? _double(dynamic value) {
    if (value == null) return null;
    return double.tryParse('$value');
  }
}

class ParcelSalesSummary {
  const ParcelSalesSummary({
    required this.salesCount,
    required this.totalAmountMad,
    required this.isTotalQuantityAvailable,
    this.totalQuantity,
    this.unit,
  });

  final int salesCount;
  final double totalAmountMad;
  final bool isTotalQuantityAvailable;
  final double? totalQuantity;
  final String? unit;

  factory ParcelSalesSummary.fromJson(Map<String, dynamic> json) {
    return ParcelSalesSummary(
      salesCount: int.tryParse('${json['nombre_ventes'] ?? ''}') ?? 0,
      totalAmountMad:
          double.tryParse('${json['montant_total_recu_mad'] ?? ''}') ?? 0,
      isTotalQuantityAvailable:
          '${json['quantite_totale_calculable'] ?? ''}' == 'true',
      totalQuantity: double.tryParse('${json['quantite_totale_vendue'] ?? ''}'),
      unit: ParcelSale._optionalText(json['unite_quantite']),
    );
  }
}

class LotUnitCost {
  const LotUnitCost({
    required this.idLotRecolte,
    this.idProduit,
    this.coutProductionUnitaire,
    this.coutRevientUnitaire,
    required this.quantiteProduite,
    required this.coutProductionTotal,
    this.coutOperationsTotal,
    this.coutMainOeuvrePermanenteImputee,
    required this.uniteProduction,
    this.prixVenteMoyen,
    required this.chargesVenteUnitaireMoyenne,
    this.margeNetteUnitaireSuggestion,
    this.superficieParcelleHa,
    this.coutTransportUnitaireMoyen,
    this.coutEmballageUnitaireMoyen,
    this.coutCommissionUnitaireMoyen,
    this.coutManutentionUnitaireMoyen,
    this.autresChargesUnitaireMoyen,
  });

  final int idLotRecolte;
  final int? idProduit;
  final double? coutProductionUnitaire;
  final double? coutRevientUnitaire;
  final double quantiteProduite;
  final double coutProductionTotal;
  final double? coutOperationsTotal;
  final double? coutMainOeuvrePermanenteImputee;
  final String? uniteProduction;
  final double? prixVenteMoyen;
  final double chargesVenteUnitaireMoyenne;
  final double? margeNetteUnitaireSuggestion;
  final double? superficieParcelleHa;
  final double? coutTransportUnitaireMoyen;
  final double? coutEmballageUnitaireMoyen;
  final double? coutCommissionUnitaireMoyen;
  final double? coutManutentionUnitaireMoyen;
  final double? autresChargesUnitaireMoyen;

  factory LotUnitCost.fromJson(Map<String, dynamic> json) {
    final unite = '${json['unite_production'] ?? ''}'.trim();
    final productionUnit =
        double.tryParse('${json['cout_production_unitaire'] ?? ''}') ??
        double.tryParse('${json['cout_production_unitaire_mad'] ?? ''}') ??
        double.tryParse('${json['cout_revient_unitaire'] ?? ''}');
    return LotUnitCost(
      idLotRecolte: int.tryParse('${json['id_lot_recolte'] ?? ''}') ?? 0,
      idProduit: int.tryParse('${json['id_produit'] ?? ''}'),
      coutProductionUnitaire: productionUnit,
      coutRevientUnitaire: double.tryParse(
        '${json['cout_revient_unitaire'] ?? ''}',
      ),
      quantiteProduite:
          double.tryParse('${json['quantite_produite'] ?? ''}') ?? 0,
      coutProductionTotal:
          double.tryParse('${json['cout_production_total'] ?? ''}') ?? 0,
      coutOperationsTotal: double.tryParse(
        '${json['cout_operations_total'] ?? ''}',
      ),
      coutMainOeuvrePermanenteImputee: double.tryParse(
        '${json['cout_main_oeuvre_permanente_imputee'] ?? ''}',
      ),
      uniteProduction: unite.isEmpty || unite == 'null' ? null : unite,
      prixVenteMoyen: double.tryParse('${json['prix_vente_moyen'] ?? ''}'),
      chargesVenteUnitaireMoyenne:
          double.tryParse('${json['charges_vente_unitaire_moyenne'] ?? ''}') ??
          0,
      margeNetteUnitaireSuggestion: double.tryParse(
        '${json['marge_nette_unitaire_suggestion'] ?? ''}',
      ),
      superficieParcelleHa: double.tryParse(
        '${json['superficie_parcelle_ha'] ?? ''}',
      ),
      coutTransportUnitaireMoyen: double.tryParse(
        '${json['cout_transport_unitaire_moyen'] ?? ''}',
      ),
      coutEmballageUnitaireMoyen: double.tryParse(
        '${json['cout_emballage_unitaire_moyen'] ?? ''}',
      ),
      coutCommissionUnitaireMoyen: double.tryParse(
        '${json['cout_commission_unitaire_moyen'] ?? ''}',
      ),
      coutManutentionUnitaireMoyen: double.tryParse(
        '${json['cout_manutention_unitaire_moyen'] ?? ''}',
      ),
      autresChargesUnitaireMoyen: double.tryParse(
        '${json['autres_charges_unitaire_moyen'] ?? ''}',
      ),
    );
  }
}

class VenteApiException implements Exception {
  VenteApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}
