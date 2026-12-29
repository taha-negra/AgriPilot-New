import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/french_text.dart';

import 'api_client.dart';
import 'auth_api.dart';

class OperationApi {
  OperationApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<Map<String, dynamic>>> findByParcelle(
    int parcelId, {
    String? origine,
  }) async {
    final uri = Uri.parse(
      '${AuthApi.baseUrl}/operations/parcelle/$parcelId',
    ).replace(queryParameters: origine != null ? {'origine': origine} : null);
    final response = await _client.get(uri);
    return _handleList(response, 'Chargement des opérations impossible');
  }

  Future<List<Map<String, dynamic>>> findRealizedByExploitation(
    int exploitationId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/operations/exploitation/$exploitationId/calendrier-reel',
      ),
    );
    return _handleList(
      response,
      "Chargement des opérations enregistrées impossible",
    );
  }

  Future<List<Map<String, dynamic>>> findRealizedHistoryByExploitation(
    int exploitationId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/operations/exploitation/$exploitationId/historique',
      ),
    );
    return _handleList(
      response,
      "Chargement de l'historique des opérations impossible",
    );
  }

  Future<Map<String, dynamic>> findOne(int operationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/operations/$operationId'),
    );
    return _handleObject(response, "Chargement de l’opération impossible");
  }

  Future<Map<String, dynamic>> createRealizedOperation({
    required int parcelId,
    required String category,
    required String detailedType,
    required DateTime operationDate,
    DateTime? endDate,
    required double durationHours,
    required bool multiDay,
    required int? numberOfDays,
    required double affectedArea,
    required String? remarks,
    required Map<String, dynamic> technicalDetails,
    List<Map<String, dynamic>> laborLines = const <Map<String, dynamic>>[],
    List<Map<String, dynamic>> intrantLines = const <Map<String, dynamic>>[],
    List<Map<String, dynamic>> equipmentLines = const <Map<String, dynamic>>[],
    int? plannedOperationId,
    int? permanentWorkers,
    double? permanentHours,
  }) async {
    final title = _operationTitle(category, detailedType);
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/operations'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_plan': null,
        'id_operation_planifiee': plannedOperationId,
        'id_parcelle': parcelId,
        'origine_operation': plannedOperationId == null
            ? 'realisation'
            : 'issue_planification',
        'categorie_operation': category,
        'type_detaille': detailedType,
        'type_operation': title,
        'date_operation': _apiDate(operationDate),
        'date_fin_reelle': endDate == null ? null : _apiDate(endDate),
        'duree_heures': durationHours,
        'duree_operation': durationHours.round(),
        'multi_jours': multiDay,
        'nombre_jours': multiDay ? numberOfDays : null,
        'surface_concernee': affectedArea,
        'remarques': _blankToNull(remarks),
        'nombre_personnes_permanentes': permanentWorkers,
        'heures_reelles_main_oeuvre_permanente': permanentHours,
        'details_techniques': technicalDetails,
        'main_oeuvre_lignes': laborLines,
        'equipements_lignes': equipmentLines,
        'intrants': intrantLines,
      }),
    );

    return _handleObject(response, "Enregistrement de l’opération impossible");
  }

  /// Une liste de coûts absente reste telle que le serveur la connaît.
  Future<Map<String, dynamic>> updateRealizedOperation({
    required int operationId,
    required int parcelId,
    required String category,
    required String detailedType,
    required DateTime operationDate,
    DateTime? endDate,
    required double durationHours,
    required bool multiDay,
    required int? numberOfDays,
    required double affectedArea,
    required String? remarks,
    required Map<String, dynamic> technicalDetails,
    List<Map<String, dynamic>>? laborLines,
    List<Map<String, dynamic>>? intrantLines,
    List<Map<String, dynamic>>? equipmentLines,
    String origin = 'realisation',
    int? plannedOperationId,
    int? permanentWorkers,
    double? permanentHours,
  }) async {
    final title = _operationTitle(category, detailedType);
    final response = await _client.put(
      Uri.parse('${AuthApi.baseUrl}/operations/$operationId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_parcelle': parcelId,
        'id_operation_planifiee': plannedOperationId,
        'origine_operation': origin,
        'categorie_operation': category,
        'type_detaille': detailedType,
        'type_operation': title,
        'date_operation': _apiDate(operationDate),
        'date_fin_reelle': endDate == null ? null : _apiDate(endDate),
        'duree_heures': durationHours,
        'duree_operation': durationHours.round(),
        'multi_jours': multiDay,
        'nombre_jours': multiDay ? numberOfDays : null,
        'surface_concernee': affectedArea,
        'remarques': _blankToNull(remarks),
        'nombre_personnes_permanentes': permanentWorkers,
        'heures_reelles_main_oeuvre_permanente': permanentHours,
        'details_techniques': technicalDetails,
        'main_oeuvre_lignes': ?laborLines,
        'equipements_lignes': ?equipmentLines,
        'intrants': ?intrantLines,
      }),
    );

    return _handleObject(response, "Modification de l’opération impossible");
  }

  Future<void> deleteOperation(int operationId) async {
    final response = await _client.delete(
      Uri.parse('${AuthApi.baseUrl}/operations/$operationId'),
    );
    _handleObject(response, "Suppression de l’opération impossible");
  }

  String _operationTitle(String category, String detailedType) {
    final detail = detailedType.trim();
    if (category == 'Autre') return detail;
    if (detail.isEmpty || detail == category) return category;
    return '$category - $detail';
  }

  Map<String, dynamic> _handleObject(
    http.Response response,
    String fallbackMessage,
  ) {
    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    if (message is String) {
      throw OperationApiException(message, response.statusCode);
    }
    if (message is List && message.isNotEmpty) {
      throw OperationApiException(message.join(', '), response.statusCode);
    }
    throw OperationApiException(fallbackMessage, response.statusCode);
  }

  List<Map<String, dynamic>> _handleList(
    http.Response response,
    String fallbackMessage,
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

    final data = _decodeObject(response.body);
    final message = data['message'];
    if (message is String) {
      throw OperationApiException(message, response.statusCode);
    }
    if (message is List && message.isNotEmpty) {
      throw OperationApiException(message.join(', '), response.statusCode);
    }
    throw OperationApiException(fallbackMessage, response.statusCode);
  }

  Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is List && decoded.isNotEmpty) {
      final first = decoded.first;
      if (first is Map<String, dynamic>) return first;
    }
    return <String, dynamic>{};
  }

  String _apiDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String? _blankToNull(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }
}

class OperationCost {
  const OperationCost({
    required this.id,
    required this.date,
    required this.name,
    this.parcelName,
    required this.laborCost,
    required this.equipmentCost,
    required this.intrantCost,
    required this.otherCost,
    required this.fuelCost,
    required this.totalCost,
  });

  final int id;
  final String date;
  final String name;
  final String? parcelName;
  final double laborCost;
  final double equipmentCost;
  final double intrantCost;
  final double otherCost;
  final double fuelCost;
  final double totalCost;

  factory OperationCost.fromJson(Map<String, dynamic> json) {
    final labor = _double(json['cout_main_oeuvre']) ?? 0;
    final equipment = _double(json['cout_equipement']) ?? 0;
    final intrants = _double(json['cout_intrants']) ?? 0;
    final others = _double(json['cout_autres']) ?? 0;
    final fuel =
        _double(json['cout_carburant_mad']) ??
        _double(json['cout_carburant']) ??
        0;
    final separatedTotal = labor + equipment + intrants + others + fuel;
    final backendTotal =
        _double(json['cout_total_operation']) ??
        _double(json['cout_operation']) ??
        _double(json['cout_total_calcule']) ??
        _double(json['cout_operation_enregistre']);
    final total = separatedTotal > 0 ? separatedTotal : backendTotal ?? 0;
    return OperationCost(
      id: int.tryParse('${json['id_operation'] ?? ''}') ?? 0,
      date: _text(json['date_operation'], ''),
      name: withAccents(
        _text(
          json['type_operation'] ?? json['categorie_operation'],
          'Opération',
        ),
      ),
      parcelName: _optionalText(json['nom_parcelle']),
      laborCost: labor,
      equipmentCost: equipment,
      intrantCost: intrants,
      otherCost: others,
      fuelCost: fuel,
      totalCost: total,
    );
  }

  static String? _optionalText(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    return text;
  }

  static String _text(dynamic value, String fallback) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return fallback;
    return text;
  }

  static double? _double(dynamic value) {
    if (value == null) return null;
    return double.tryParse('$value');
  }
}

class OperationApiException implements Exception {
  OperationApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}
