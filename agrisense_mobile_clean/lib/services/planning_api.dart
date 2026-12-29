import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

class PlanningApi {
  PlanningApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<Map<String, dynamic>> generateTechnicalPlan({
    required int parcelId,
    required String j0Date,
    required String situationCulture,
    String? squashSubtype,
    bool preview = false,
  }) async {
    final body = <String, dynamic>{
      'id_parcelle': parcelId,
      'date_j0_choisie': j0Date,
      'situation_culture': situationCulture,
    };
    if (squashSubtype != null && squashSubtype.trim().isNotEmpty) {
      body['sous_type_courge'] = squashSubtype;
    }
    if (preview) {
      body['preview'] = true;
    }

    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/plans/proposer-itineraire'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return _handleObject(response, 'Génération du plan impossible');
  }

  Future<Map<String, dynamic>> suggestOptimalStartDate({
    required int parcelId,
    required String j0Date,
    String situationCulture = 'a_planifier',
    String? squashSubtype,
  }) async {
    final body = <String, dynamic>{
      'id_parcelle': parcelId,
      'date_j0_choisie': j0Date,
      'situation_culture': situationCulture,
    };
    if (squashSubtype != null && squashSubtype.trim().isNotEmpty) {
      body['sous_type_courge'] = squashSubtype;
    }

    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/plans/date-optimale'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return _handleObject(response, 'Calcul de la date optimale impossible');
  }

  Future<Map<String, dynamic>?> findActiveGeneratedPlanByParcel(
    int parcelId,
  ) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/plans/parcelle/$parcelId/actif'),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty || response.body == 'null') return null;
      return _decodeObject(response.body);
    }
    throw PlanningApiException(
      'Chargement du calendrier actif impossible',
      response.statusCode,
    );
  }

  Future<List<Map<String, dynamic>>> findOperationsToDo(
    int exploitationId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/plans/exploitation/$exploitationId/operations-a-faire',
      ),
    );
    return _handleList(
      response,
      'Chargement des opérations à faire impossible',
    );
  }

  Future<Map<String, dynamic>> executionContextForPlannedOperation(
    int operationId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/plans/operations/$operationId/contexte-execution',
      ),
    );
    return _handleObject(
      response,
      "Chargement du contexte d'exécution impossible",
    );
  }

  Future<Map<String, dynamic>> createPlan({
    required int parcelleCultureId,
    required String operationDate,
  }) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/plans'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_parcelle_culture': parcelleCultureId,
        'date_demande': _today(),
        'date_operation': operationDate,
        'etat': 'planifie',
      }),
    );
    return _handleObject(response, 'Création du plan impossible');
  }

  Future<Map<String, dynamic>> updatePlan({
    required int planId,
    required int parcelleCultureId,
    required String operationDate,
  }) async {
    final response = await _client.put(
      Uri.parse('${AuthApi.baseUrl}/plans/$planId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_parcelle_culture': parcelleCultureId,
        'date_operation': operationDate,
        'etat': 'planifie',
      }),
    );
    return _handleObject(response, 'Modification du plan impossible');
  }

  Future<void> deletePlan(int planId) async {
    final response = await _client.delete(
      Uri.parse('${AuthApi.baseUrl}/plans/$planId'),
    );
    _handleObject(response, 'Suppression du plan impossible');
  }

  Future<Map<String, dynamic>> createManualPlanning({
    required int parcelId,
  }) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/plans/creer-itineraire-manuel'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'id_parcelle': parcelId}),
    );
    return _handleObject(response, 'Création du planning manuel impossible');
  }

  Future<List<Map<String, dynamic>>> suggestedOperationsForPlan(
    int planId,
  ) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/plans/$planId/options-operations-ajout'),
    );
    return _handleList(
      response,
      'Chargement des opérations suggérées impossible',
    );
  }

  Future<Map<String, dynamic>> addPlannedOperation({
    required int planId,
    required Map<String, dynamic> payload,
  }) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/plans/$planId/operations'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    return _handleObject(response, "Ajout de l'opération impossible");
  }

  Future<Map<String, dynamic>> updatePlannedOperation({
    required int operationId,
    required Map<String, dynamic> payload,
  }) async {
    final response = await _client.patch(
      Uri.parse('${AuthApi.baseUrl}/plans/operations/$operationId/dates'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    return _handleObject(response, "Modification de l'opération impossible");
  }

  Future<void> retirePlannedOperation(int operationId) async {
    final response = await _client.patch(
      Uri.parse('${AuthApi.baseUrl}/plans/operations/$operationId/retirer'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(<String, dynamic>{}),
    );
    _handleObject(response, "Retrait de l'opération impossible");
  }

  Future<Map<String, dynamic>> resetPlannedOperation(int operationId) async {
    final response = await _client.patch(
      Uri.parse(
        '${AuthApi.baseUrl}/plans/operations/$operationId/reinitialiser',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(<String, dynamic>{}),
    );
    return _handleObject(
      response,
      "Réinitialisation de l'opération impossible",
    );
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
      throw PlanningApiException(message, response.statusCode);
    }
    throw PlanningApiException(fallbackMessage, response.statusCode);
  }

  List<Map<String, dynamic>> _handleList(
    http.Response response,
    String fallbackMessage,
  ) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return <Map<String, dynamic>>[];
      final decoded = jsonDecode(response.body);
      if (decoded is List) {
        return decoded.whereType<Map<String, dynamic>>().toList();
      }
      return <Map<String, dynamic>>[];
    }

    final data = _decodeObject(response.body);
    final message = data['message'];
    if (message is String) {
      throw PlanningApiException(message, response.statusCode);
    }
    throw PlanningApiException(fallbackMessage, response.statusCode);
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

  String _today() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }
}

class PlanningApiException implements Exception {
  PlanningApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}
