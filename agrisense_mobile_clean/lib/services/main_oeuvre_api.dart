import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_api.dart';

class MainOeuvreApi {
  MainOeuvreApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<WorkforcePerson>> findByExploitation(
    int exploitationId, {
    String? type,
    bool? active,
  }) async {
    final query = <String, String>{
      'id_exploitation': '$exploitationId',
      if (type != null && type.trim().isNotEmpty) 'type': type,
      if (active != null) 'actif': '$active',
    };
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/main-oeuvre',
      ).replace(queryParameters: query),
    );
    return _handleList(
      response,
      'Chargement de la main-d’œuvre impossible',
    ).map(WorkforcePerson.fromJson).toList();
  }

  Future<WorkforcePerson> create(Map<String, dynamic> payload) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/main-oeuvre'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    return WorkforcePerson.fromJson(
      _handleObject(response, 'Création de la main-d’œuvre impossible'),
    );
  }

  Future<WorkforcePerson> update(
    String cin,
    Map<String, dynamic> payload,
  ) async {
    final encodedCin = Uri.encodeComponent(cin);
    final response = await _client.put(
      Uri.parse('${AuthApi.baseUrl}/main-oeuvre/$encodedCin'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final object = _handleObject(response, 'Modification impossible');
    final row = object['main_oeuvre'];
    if (row is Map<String, dynamic>) {
      return WorkforcePerson.fromJson(row);
    }
    return WorkforcePerson.fromJson(object);
  }

  Future<WorkforcePerson> setActive(String cin, bool active) async {
    final encodedCin = Uri.encodeComponent(cin);
    final response = await _client.put(
      Uri.parse('${AuthApi.baseUrl}/main-oeuvre/$encodedCin/active'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'actif': active}),
    );
    return WorkforcePerson.fromJson(
      _handleObject(response, 'Changement de statut impossible'),
    );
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
    throw MainOeuvreApiException(_errorMessage(response, fallback));
  }

  Map<String, dynamic> _handleObject(http.Response response, String fallback) {
    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }
    throw MainOeuvreApiException(_messageFromObject(data, fallback));
  }

  String _errorMessage(http.Response response, String fallback) {
    return _messageFromObject(_decodeObject(response.body), fallback);
  }

  String _messageFromObject(Map<String, dynamic> data, String fallback) {
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.join(', ');
    return fallback;
  }

  Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }
}

class WorkforcePerson {
  const WorkforcePerson({
    required this.cin,
    required this.type,
    required this.category,
    required this.name,
    required this.firstName,
    required this.phone,
    required this.role,
    required this.functionOther,
    required this.startDate,
    required this.declaredCnss,
    required this.cnssNumber,
    required this.cnssAffiliationDate,
    required this.active,
    required this.hourlyCost,
    required this.monthlySalary,
    required this.monthlySocialContributions,
    required this.monthlyHours,
    required this.hourlyCostMode,
    required this.calculatedHourlyCost,
    required this.customHourlyCost,
    required this.retainedHourlyCost,
    required this.defaultPaymentMode,
    required this.defaultTariff,
    required this.usualTask,
    required this.remark,
    required this.photoUrl,
  });

  final String cin;
  final String type;
  final String? category;
  final String name;
  final String? firstName;
  final String? phone;
  final String? role;
  final String? functionOther;
  final String? startDate;
  final bool? declaredCnss;
  final String? cnssNumber;
  final String? cnssAffiliationDate;
  final bool active;
  final double? hourlyCost;
  final double? monthlySalary;
  final double? monthlySocialContributions;
  final double? monthlyHours;
  final String? hourlyCostMode;
  final double? calculatedHourlyCost;
  final double? customHourlyCost;
  final double? retainedHourlyCost;
  final String? defaultPaymentMode;
  final double? defaultTariff;
  final String? usualTask;
  final String? remark;
  final String? photoUrl;

  String get fullName {
    final parts = [
      name,
      firstName,
    ].whereType<String>().where((e) => e.isNotEmpty);
    return parts.join(' ').trim();
  }

  String get typeLabel {
    switch (type) {
      case 'permanent':
        return 'Permanent';
      case 'occasionnel_individuel':
        return 'Occasionnel';
      case 'equipe_saisonniere':
        return 'Équipe saisonnière';
      case 'prestataire':
        return 'Prestataire';
    }
    return type;
  }

  String get categoryLabel {
    return _workforceCategoryLabel(category);
  }

  String get paymentLabel {
    if (type == 'permanent') {
      return hourlyCost == null
          ? 'Coût horaire non renseigné'
          : '${_formatNumber(hourlyCost!)} MAD/h';
    }
    if (defaultPaymentMode == null || defaultTariff == null) {
      return 'Tarif habituel non renseigné';
    }
    return '${_paymentModeLabel(defaultPaymentMode!)} : ${_formatNumber(defaultTariff!)} ${_paymentUnit(defaultPaymentMode!)}';
  }

  factory WorkforcePerson.fromJson(Map<String, dynamic> json) {
    final hourlyRetained = _asDouble(json['cout_horaire_retenu_mad_h']);
    final hourlyDirect = _asDouble(
      json['cout_horaire_personnalise_mad_h'] ?? json['cout_horaire_direct'],
    );
    final hourlyCalculated = _asDouble(
      json['cout_horaire_calcule_mad_h'] ?? json['cout_horaire_calcule'],
    );
    final legacyCost = _asDouble(json['cout']);
    return WorkforcePerson(
      cin: '${json['cin'] ?? ''}',
      type: _text(json['type_main_oeuvre'] ?? json['type_mo'], 'permanent'),
      category: _nullable(json['categorie_main_oeuvre']),
      name: _text(json['nom'] ?? json['nom_mo'], 'Intervenant'),
      firstName: _nullable(json['prenom']),
      phone: _nullable(json['telephone']),
      role: _nullable(
        json['fonction'] ?? json['poste_ou_role'] ?? json['poste'],
      ),
      functionOther: _nullable(json['fonction_autre']),
      startDate: _nullable(json['date_debut'] ?? json['date_entree']),
      declaredCnss: _asBool(json['declare_cnss']),
      cnssNumber: _nullable(json['numero_cnss']),
      cnssAffiliationDate: _nullable(json['date_affiliation_cnss']),
      active: json['actif'] != false,
      hourlyCost:
          hourlyRetained ?? hourlyDirect ?? hourlyCalculated ?? legacyCost,
      monthlySalary: _asDouble(
        json['salaire_mensuel_mad'] ?? json['salaire_mensuel'],
      ),
      monthlySocialContributions: _asDouble(
        json['cotisations_sociales_mensuelles_mad'],
      ),
      monthlyHours: _asDouble(json['heures_mensuelles_reference']),
      hourlyCostMode: _nullable(json['mode_calcul_cout_horaire']),
      calculatedHourlyCost: hourlyCalculated,
      customHourlyCost: hourlyDirect,
      retainedHourlyCost: hourlyRetained,
      defaultPaymentMode: _nullable(
        json['mode_remuneration_defaut'] ?? json['type_mo'],
      ),
      defaultTariff: _asDouble(json['tarif_defaut']),
      usualTask: _nullable(json['tache_habituelle']),
      remark: _nullable(json['remarque']),
      photoUrl: _nullable(
        json['photo_url'] ??
            json['photoUrl'] ??
            json['image_url'] ??
            json['imageUrl'] ??
            json['avatar_url'] ??
            json['avatarUrl'],
      ),
    );
  }
}

class MainOeuvreApiException implements Exception {
  const MainOeuvreApiException(this.message);

  final String message;
}

double? _asDouble(dynamic value) {
  if (value == null || value == '') return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}

bool? _asBool(dynamic value) {
  if (value == null || value == '') return null;
  if (value is bool) return value;
  final text = '$value'.trim().toLowerCase();
  if (text == 'true' || text == '1' || text == 'oui') return true;
  if (text == 'false' || text == '0' || text == 'non') return false;
  return null;
}

String _text(dynamic value, String fallback) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? fallback : text;
}

String? _nullable(dynamic value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? null : text;
}

String _formatNumber(double value) {
  if (value.truncateToDouble() == value) return value.toStringAsFixed(0);
  return value
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'0+$'), '')
      .replaceAll(RegExp(r'\.$'), '');
}

String _paymentModeLabel(String mode) {
  switch (mode) {
    case 'horaire':
      return 'Horaire';
    case 'journalier':
    case 'journee':
      return 'Journalier';
    case 'forfaitaire':
    case 'forfait_global':
      return 'Forfait';
    case 'personne_heure':
      return 'Par personne / heure';
    case 'personne_jour':
      return 'Par personne / jour';
    case 'hectare':
      return 'Par hectare';
    case 'tonne':
      return 'Par tonne';
  }
  return mode;
}

String _paymentUnit(String mode) {
  switch (mode) {
    case 'horaire':
      return 'MAD/h';
    case 'journalier':
    case 'journee':
      return 'MAD/j';
    case 'personne_heure':
      return 'MAD/personne/h';
    case 'personne_jour':
      return 'MAD/personne/j';
    case 'hectare':
      return 'MAD/ha';
    case 'tonne':
      return 'MAD/t';
  }
  return 'MAD';
}

String _workforceCategoryLabel(String? category) {
  switch (category) {
    case 'ingenieurs_cadres':
      return 'Ingenieurs / Cadres';
    case 'techniciens':
      return 'Techniciens';
    case 'ouvriers_qualifies':
      return 'Ouvriers qualifies';
    case 'ouvriers_non_qualifies_saisonniers':
      return 'Ouvriers non qualifies / saisonniers';
    case 'autre':
      return 'Autre';
  }
  return 'Categorie non renseignee';
}
