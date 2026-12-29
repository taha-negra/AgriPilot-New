import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/dashboard_summary.dart';
import 'api_client.dart';
import 'auth_api.dart';

class DashboardService {
  DashboardService({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<DashboardSummary> summary(int exploitationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/dashboard/summary/$exploitationId'),
    );

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      final message = decoded['message'];
      if (message is String && message.trim().isNotEmpty) {
        throw DashboardServiceException(message, response.statusCode);
      }
      return DashboardSummary.fromJson(decoded);
    }

    throw DashboardServiceException(
      _message(response.body, 'Chargement du tableau de bord impossible'),
      response.statusCode,
    );
  }

  static String _message(String body, String fallback) {
    if (body.isEmpty) return fallback;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) return message;
        if (message is List && message.isNotEmpty) return message.join(', ');
      }
    } catch (_) {
      return fallback;
    }
    return fallback;
  }
}

class DashboardServiceException implements Exception {
  DashboardServiceException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}
