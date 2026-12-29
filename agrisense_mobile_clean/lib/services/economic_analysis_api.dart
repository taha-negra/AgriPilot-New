import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

class EconomicAnalysisApi {
  EconomicAnalysisApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<WorkforceSalaryDistribution> workforceSalaryDistribution(
    int exploitationId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/analyses/exploitation/$exploitationId/main-oeuvre/repartition-salaires',
      ),
    );
    final data = _handleObject(
      response,
      'Chargement de la répartition des salaires impossible.',
    );
    return WorkforceSalaryDistribution.fromJson(data);
  }

  Map<String, dynamic> _handleObject(http.Response response, String fallback) {
    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    throw EconomicAnalysisApiException(_messageFromObject(data, fallback));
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

class WorkforceSalaryDistribution {
  const WorkforceSalaryDistribution({
    required this.exploitationId,
    required this.workersCount,
    required this.monthlySalaryTotal,
    required this.monthlySocialContributionsTotal,
    required this.monthlyPayrollTotal,
    required this.categories,
  });

  final int exploitationId;
  final int workersCount;
  final double monthlySalaryTotal;
  final double monthlySocialContributionsTotal;
  final double monthlyPayrollTotal;
  final List<WorkforceSalaryCategory> categories;

  bool get isEmpty => workersCount == 0 || categories.isEmpty;

  factory WorkforceSalaryDistribution.fromJson(Map<String, dynamic> json) {
    final rows = json['categories'];
    return WorkforceSalaryDistribution(
      exploitationId: _asInt(json['idExploitation']),
      workersCount: _asInt(json['nombreSalaries']),
      monthlySalaryTotal: _asDouble(json['salaireMensuelTotal']),
      monthlySocialContributionsTotal: _asDouble(
        json['cotisationsMensuellesTotal'],
      ),
      monthlyPayrollTotal: _asDouble(json['masseSalarialeMensuelle']),
      categories: rows is List
          ? rows
                .whereType<Map>()
                .map(
                  (row) => WorkforceSalaryCategory.fromJson(
                    Map<String, dynamic>.from(row),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

class WorkforceSalaryCategory {
  const WorkforceSalaryCategory({
    required this.category,
    required this.label,
    required this.workersCount,
    required this.monthlySalary,
    required this.monthlySocialContributions,
    required this.monthlyTotalCost,
    required this.percentage,
    required this.averageHourlyCost,
  });

  final String category;
  final String label;
  final int workersCount;
  final double monthlySalary;
  final double monthlySocialContributions;
  final double monthlyTotalCost;
  final double percentage;
  final double? averageHourlyCost;

  factory WorkforceSalaryCategory.fromJson(Map<String, dynamic> json) {
    return WorkforceSalaryCategory(
      category: _text(json['categorie'], 'non_renseignee'),
      label: _text(json['libelle'], 'Catégorie non renseignée'),
      workersCount: _asInt(json['nombreSalaries']),
      monthlySalary: _asDouble(json['salaireMensuel']),
      monthlySocialContributions: _asDouble(json['cotisationsMensuelles']),
      monthlyTotalCost: _asDouble(json['coutMensuelTotal']),
      percentage: _asDouble(json['partPourcentage']),
      averageHourlyCost: _asNullableDouble(json['coutHoraireRetenuMoyen']),
    );
  }
}

class EconomicAnalysisApiException implements Exception {
  const EconomicAnalysisApiException(this.message);

  final String message;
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
