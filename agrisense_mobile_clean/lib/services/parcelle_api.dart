import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/farm_parcel.dart';
import 'auth_api.dart';

class ParcelleApi {
  ParcelleApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<Map<String, dynamic>>> findByExploitation(
    int exploitationId,
  ) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/parcelles/exploitation/$exploitationId'),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return data.cast<Map<String, dynamic>>();
    }

    throw ParcelleApiException(
      'Chargement des parcelles impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> createParcelle({
    required int exploitationId,
    required String name,
    required double area,
    required Map<String, dynamic> polygon,
    String? soilType,
    String? irrigationMethod,
  }) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/parcelles'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_exploitation': exploitationId,
        'nom_parcelle': name,
        'superficie_parcelle': area,
        'type_sol': soilType,
        'methode_irrigation': irrigationMethod,
        'coordonnees_polygone': polygon,
      }),
    );

    final data = _decodeObject(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    if (message is String) {
      throw ParcelleApiException(message, response.statusCode);
    }
    throw ParcelleApiException(
      'Creation de la parcelle impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> updateParcelle({
    required int parcelId,
    required int exploitationId,
    required String name,
    required double area,
    Map<String, dynamic>? polygon,
    String? soilType,
    String? irrigationMethod,
  }) async {
    final payload = <String, dynamic>{
      'id_exploitation': exploitationId,
      'nom_parcelle': name,
      'superficie_parcelle': area,
      'type_sol': soilType,
      'methode_irrigation': irrigationMethod,
    };
    if (polygon != null) {
      payload['coordonnees_polygone'] = polygon;
    }

    final response = await _client.put(
      Uri.parse('${AuthApi.baseUrl}/parcelles/$parcelId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );

    final data = _decodeObject(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    if (message is String) {
      throw ParcelleApiException(message, response.statusCode);
    }
    throw ParcelleApiException(
      'Modification de la parcelle impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> createCulture({
    required String culture,
    required String variety,
  }) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/cultures'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'nom_culture': culture, 'variete': variety}),
    );

    final data = _decodeObject(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    throw ParcelleApiException(
      'Creation de la culture impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> linkParcelleCulture({
    required int parcelId,
    required int cultureId,
    String? previousCrop,
    String? sameCultureTreatment,
    String? sameCultureGroupCode,
  }) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/parcelle-cultures'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_parcelle': parcelId,
        'id_culture': cultureId,
        'id_itineraire': null,
        'date_debut': null,
        'date_fin': null,
        'precedent_cultural': _blankToNull(previousCrop),
        'mode_traitement_meme_culture': _blankToNull(sameCultureTreatment),
        'groupe_traitement_meme_culture': _blankToNull(sameCultureGroupCode),
      }),
    );

    final data = _decodeObject(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    throw ParcelleApiException(
      'Liaison parcelle-culture impossible',
      response.statusCode,
    );
  }

  Future<List<Map<String, dynamic>>> findParcelleCultures(int parcelId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/parcelle-cultures/parcelle/$parcelId'),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return data.cast<Map<String, dynamic>>();
    }

    throw ParcelleApiException(
      'Chargement de la culture de la parcelle impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> updateParcelleCulture({
    required int parcelleCultureId,
    required int parcelId,
    required int cultureId,
    int? itineraryId,
    String? startDate,
    String? endDate,
    String? previousCrop,
    String? sameCultureTreatment,
    String? sameCultureGroupCode,
  }) async {
    final response = await _client.put(
      Uri.parse('${AuthApi.baseUrl}/parcelle-cultures/$parcelleCultureId'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_parcelle': parcelId,
        'id_culture': cultureId,
        'id_itineraire': itineraryId,
        'date_debut': startDate,
        'date_fin': endDate,
        'precedent_cultural': _blankToNull(previousCrop),
        'mode_traitement_meme_culture': _blankToNull(sameCultureTreatment),
        'groupe_traitement_meme_culture': _blankToNull(sameCultureGroupCode),
      }),
    );

    final data = _decodeObject(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    if (message is String) {
      throw ParcelleApiException(message, response.statusCode);
    }
    throw ParcelleApiException(
      'Modification de la culture de la parcelle impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> campaignClosureDiagnostic(
    int parcelleCultureId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/parcelle-cultures/$parcelleCultureId/diagnostic-cloture',
      ),
    );

    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    throw ParcelleApiException(
      message is String ? message : 'Diagnostic de cloture impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> closeCampaign({
    required int parcelleCultureId,
    String? closedBy,
    String? comment,
  }) async {
    final response = await _client.post(
      Uri.parse(
        '${AuthApi.baseUrl}/parcelle-cultures/$parcelleCultureId/cloturer',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'cloturee_par': _blankToNull(closedBy),
        'commentaire_cloture': _blankToNull(comment),
      }),
    );

    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    throw ParcelleApiException(
      message is String ? message : 'Cloture de campagne impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> reopenCampaign({
    required int parcelleCultureId,
    String? comment,
  }) async {
    final response = await _client.post(
      Uri.parse(
        '${AuthApi.baseUrl}/parcelle-cultures/$parcelleCultureId/reouvrir',
      ),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'commentaire_reouverture': _blankToNull(comment)}),
    );

    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    throw ParcelleApiException(
      message is String ? message : 'Reouverture de campagne impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> recalculateCampaignResults(
    int parcelleCultureId,
  ) async {
    final response = await _client.post(
      Uri.parse(
        '${AuthApi.baseUrl}/parcelle-cultures/$parcelleCultureId/recalculer-resultats',
      ),
    );

    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    final message = data['message'];
    throw ParcelleApiException(
      message is String ? message : 'Recalcul des resultats impossible',
      response.statusCode,
    );
  }

  Future<void> createCompleteParcelle({
    required int exploitationId,
    required FarmParcel parcel,
  }) async {
    if (parcel.points.length < 3) {
      throw ParcelleApiException(
        'Une parcelle doit contenir au moins 3 points GPS',
        400,
      );
    }

    final createdParcel = await createParcelle(
      exploitationId: exploitationId,
      name: parcel.name,
      area: parcel.areaHa,
      polygon: parcel.toGeoJson(),
      soilType: parcel.details.soilType,
      irrigationMethod: parcel.details.irrigationMethod,
    );
    final parcelId = int.tryParse('${createdParcel['id_parcelle']}');
    if (parcelId == null) {
      throw ParcelleApiException('Parcelle créée sans identifiant', 500);
    }

    final culture = parcel.details.culture?.trim();
    final variety = parcel.details.variety?.trim();
    if (culture == null ||
        culture.isEmpty ||
        variety == null ||
        variety.isEmpty) {
      return;
    }

    final createdCulture = await createCulture(
      culture: culture,
      variety: variety,
    );
    final cultureId = int.tryParse('${createdCulture['id_culture']}');
    if (cultureId == null) {
      throw ParcelleApiException('Culture créée sans identifiant', 500);
    }

    await linkParcelleCulture(
      parcelId: parcelId,
      cultureId: cultureId,
      previousCrop: parcel.details.previousCrop,
      sameCultureTreatment: parcel.details.sameCultureTreatment,
      sameCultureGroupCode: parcel.details.sameCultureGroupCode,
    );
  }

  Future<void> saveCompleteParcelle({
    required int exploitationId,
    required FarmParcel parcel,
  }) async {
    final backendId = parcel.backendId;
    if (backendId == null) {
      await createCompleteParcelle(
        exploitationId: exploitationId,
        parcel: parcel,
      );
      return;
    }

    await updateParcelle(
      parcelId: backendId,
      exploitationId: exploitationId,
      name: parcel.name,
      area: parcel.areaHa,
      polygon: parcel.points.length >= 3 ? parcel.toGeoJson() : null,
      soilType: parcel.details.soilType,
      irrigationMethod: parcel.details.irrigationMethod,
    );

    final culture = parcel.details.culture?.trim();
    final variety = parcel.details.variety?.trim();
    if (culture == null ||
        culture.isEmpty ||
        variety == null ||
        variety.isEmpty) {
      return;
    }

    await _saveCurrentCulture(
      parcelId: backendId,
      culture: culture,
      variety: variety,
      previousCrop: parcel.details.previousCrop,
      sameCultureTreatment: parcel.details.sameCultureTreatment,
      sameCultureGroupCode: parcel.details.sameCultureGroupCode,
    );
  }

  Future<void> _saveCurrentCulture({
    required int parcelId,
    required String culture,
    required String variety,
    String? previousCrop,
    String? sameCultureTreatment,
    String? sameCultureGroupCode,
  }) async {
    final existingRows = await findParcelleCultures(parcelId);
    final current = existingRows.isEmpty ? null : existingRows.first;

    if (current != null &&
        '${current['nom_culture'] ?? ''}'.trim() == culture &&
        '${current['variete'] ?? ''}'.trim() == variety &&
        '${current['precedent_cultural'] ?? ''}'.trim() ==
            (previousCrop ?? '').trim() &&
        '${current['mode_traitement_meme_culture'] ?? ''}'.trim() ==
            (sameCultureTreatment ?? '').trim() &&
        '${current['groupe_traitement_meme_culture'] ?? ''}'.trim() ==
            (sameCultureGroupCode ?? '').trim()) {
      return;
    }

    final createdCulture = await createCulture(
      culture: culture,
      variety: variety,
    );
    final cultureId = int.tryParse('${createdCulture['id_culture']}');
    if (cultureId == null) {
      throw ParcelleApiException('Culture créée sans identifiant', 500);
    }

    final currentRow = current;
    final parcelleCultureId = currentRow == null
        ? null
        : int.tryParse('${currentRow['id_parcelle_culture'] ?? ''}');
    if (currentRow == null || parcelleCultureId == null) {
      await linkParcelleCulture(
        parcelId: parcelId,
        cultureId: cultureId,
        previousCrop: previousCrop,
        sameCultureTreatment: sameCultureTreatment,
        sameCultureGroupCode: sameCultureGroupCode,
      );
      return;
    }

    await updateParcelleCulture(
      parcelleCultureId: parcelleCultureId,
      parcelId: parcelId,
      cultureId: cultureId,
      itineraryId: int.tryParse('${currentRow['id_itineraire'] ?? ''}'),
      startDate: _dateText(currentRow['date_debut']),
      endDate: _dateText(currentRow['date_fin']),
      previousCrop: previousCrop,
      sameCultureTreatment: sameCultureTreatment,
      sameCultureGroupCode: sameCultureGroupCode,
    );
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

  String? _dateText(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    return text.length >= 10 ? text.substring(0, 10) : text;
  }

  String? _blankToNull(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }
}

class ParcelleApiException implements Exception {
  ParcelleApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}
