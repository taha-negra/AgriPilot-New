import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather_alert.dart';
import 'api_client.dart';
import 'auth_api.dart';

class HomeApi {
  HomeApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<Map<String, dynamic>?> latestWeather(int exploitationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/meteo/exploitation/$exploitationId/latest'),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      if (data.containsKey('message')) return null;
      return data;
    }

    throw HomeApiException('Chargement météo impossible', response.statusCode);
  }

  Future<Map<String, dynamic>?> importWeather(int exploitationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/meteo/import/$exploitationId'),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      final weather = data['meteo'];
      return weather is Map<String, dynamic> ? weather : null;
    }

    throw HomeApiException('Import météo impossible', response.statusCode);
  }

  Future<List<Map<String, dynamic>>> forecasts(int exploitationId) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/meteo/exploitation/$exploitationId/previsions',
      ),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return data.cast<Map<String, dynamic>>();
    }

    throw HomeApiException(
      'Chargement des prévisions impossible',
      response.statusCode,
    );
  }

  Future<List<WeatherAlert>> weatherAlerts(int exploitationId) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/meteo/exploitation/$exploitationId/alertes',
      ),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      final rows = data['alerts'] ?? data['alertes'];
      if (rows is! List) return const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(WeatherAlert.fromJson)
          .toList();
    }

    throw HomeApiException(
      'Chargement des alertes météo impossible',
      response.statusCode,
    );
  }

  Future<Map<String, dynamic>> dashboard(int exploitationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/dashboard/exploitation/$exploitationId'),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw HomeApiException(
      'Chargement accueil impossible',
      response.statusCode,
    );
  }

  Future<List<Map<String, dynamic>>> plannedOperationsToDo(
    int exploitationId,
  ) async {
    final response = await _client.get(
      Uri.parse(
        '${AuthApi.baseUrl}/plans/exploitation/$exploitationId/operations-a-faire',
      ),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return data.cast<Map<String, dynamic>>();
    }

    throw HomeApiException(
      'Chargement des opérations à faire impossible',
      response.statusCode,
    );
  }
}

class HomeApiException implements Exception {
  HomeApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}
