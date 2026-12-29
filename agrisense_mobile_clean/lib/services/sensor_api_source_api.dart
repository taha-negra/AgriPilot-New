import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

class SensorApiSourceApi {
  SensorApiSourceApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<SensorApiSource>> findAll({
    required int exploitationId,
    required int userId,
  }) async {
    final uri = Uri.parse('${AuthApi.baseUrl}/sensor-api-sources').replace(
      queryParameters: {
        'exploitation_id': '$exploitationId',
        'user_id': '$userId',
      },
    );
    final response = await _client.get(uri);
    final data = _decode(response.body);
    if (_ok(response)) {
      return _list(data).map(SensorApiSource.fromJson).toList();
    }
    throw SensorApiSourceApiException(_message(data), response.statusCode);
  }

  Future<SensorApiSource> create(Map<String, dynamic> payload) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/sensor-api-sources'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decode(response.body);
    if (_ok(response)) return SensorApiSource.fromJson(_map(data));
    throw SensorApiSourceApiException(_message(data), response.statusCode);
  }

  Future<SensorApiSource> update(int id, Map<String, dynamic> payload) async {
    final response = await _client.patch(
      Uri.parse('${AuthApi.baseUrl}/sensor-api-sources/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decode(response.body);
    if (_ok(response)) return SensorApiSource.fromJson(_map(data));
    throw SensorApiSourceApiException(_message(data), response.statusCode);
  }

  Future<void> delete(int id) async {
    final response = await _client.delete(
      Uri.parse('${AuthApi.baseUrl}/sensor-api-sources/$id'),
    );
    final data = _decode(response.body);
    if (_ok(response)) return;
    throw SensorApiSourceApiException(_message(data), response.statusCode);
  }

  Future<SensorConnectionTestResult> testConnection(
    Map<String, dynamic> payload,
  ) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/sensor-api-sources/test-connection'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(payload),
    );
    final data = _decode(response.body);
    if (_ok(response)) {
      return SensorConnectionTestResult.fromJson(_map(data));
    }
    throw SensorApiSourceApiException(_message(data), response.statusCode);
  }

  Future<List<SensorDataItem>> sensors(int sourceId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/sensor-api-sources/$sourceId/sensors'),
    );
    final data = _decode(response.body);
    if (_ok(response)) {
      return _list(_map(data)['data']).map(SensorDataItem.fromJson).toList();
    }
    throw SensorApiSourceApiException(_message(data), response.statusCode);
  }

  Future<SensorSyncResult> syncLatest(int sourceId) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/sensor-api-sources/$sourceId/sync-latest'),
    );
    final data = _decode(response.body);
    if (_ok(response)) return SensorSyncResult.fromJson(_map(data));
    throw SensorApiSourceApiException(_message(data), response.statusCode);
  }

  static bool _ok(http.Response response) =>
      response.statusCode >= 200 && response.statusCode < 300;

  static dynamic _decode(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    try {
      return jsonDecode(body);
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Map<String, dynamic> _map(dynamic value) =>
      value is Map<String, dynamic> ? value : <String, dynamic>{};

  static List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<Map<String, dynamic>>().toList();
  }

  static String _message(dynamic data) {
    final map = _map(data);
    final message = map['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.join(', ');
    return 'Opération capteurs impossible';
  }
}

class SensorApiSource {
  const SensorApiSource({
    required this.id,
    required this.exploitationId,
    required this.sourceName,
    required this.providerName,
    required this.baseUrl,
    required this.farmExternalId,
    required this.farmParamName,
    required this.authType,
    required this.authHeaderName,
    required this.hasApiKey,
    required this.apiKeyMasked,
    required this.latestEndpoint,
    required this.sensorsEndpoint,
    required this.readingsEndpoint,
    required this.readingValuesEndpoint,
    required this.isActive,
    required this.lastTestStatus,
    required this.lastTestMessage,
    required this.lastTestAt,
  });

  final int id;
  final int exploitationId;
  final String sourceName;
  final String providerName;
  final String baseUrl;
  final String farmExternalId;
  final String farmParamName;
  final String authType;
  final String authHeaderName;
  final bool hasApiKey;
  final String apiKeyMasked;
  final String latestEndpoint;
  final String sensorsEndpoint;
  final String readingsEndpoint;
  final String readingValuesEndpoint;
  final bool isActive;
  final String lastTestStatus;
  final String lastTestMessage;
  final DateTime? lastTestAt;

  factory SensorApiSource.fromJson(Map<String, dynamic> json) {
    return SensorApiSource(
      id: _int(json['id']),
      exploitationId: _int(json['exploitation_id']),
      sourceName: _text(json['source_name'], 'Source API capteurs'),
      providerName: _text(json['provider_name'], 'Fournisseur IoT'),
      baseUrl: _text(json['base_url'], ''),
      farmExternalId: _text(json['farm_external_id'], ''),
      farmParamName: _text(json['farm_param_name'], 'farm_id'),
      authType: _text(json['auth_type'], 'api_key_header'),
      authHeaderName: _text(json['auth_header_name'], 'x-api-key'),
      hasApiKey: json['has_api_key'] == true,
      apiKeyMasked: _text(json['api_key_masked'], ''),
      latestEndpoint: _text(json['latest_endpoint'], '/latest'),
      sensorsEndpoint: _text(json['sensors_endpoint'], '/sensors'),
      readingsEndpoint: _text(json['readings_endpoint'], '/readings'),
      readingValuesEndpoint: _text(
        json['reading_values_endpoint'],
        '/reading-values',
      ),
      isActive: json['is_active'] != false,
      lastTestStatus: _text(json['last_test_status'], ''),
      lastTestMessage: _text(json['last_test_message'], ''),
      lastTestAt: _date(json['last_test_at']),
    );
  }
}

class SensorConnectionTestResult {
  const SensorConnectionTestResult({
    required this.success,
    required this.status,
    required this.message,
    this.source,
  });

  final bool success;
  final String status;
  final String message;
  final SensorApiSource? source;

  factory SensorConnectionTestResult.fromJson(Map<String, dynamic> json) {
    final sourceJson = json['source'];
    return SensorConnectionTestResult(
      success: json['success'] == true,
      status: _text(json['status'], ''),
      message: _text(json['message'], ''),
      source: sourceJson is Map<String, dynamic>
          ? SensorApiSource.fromJson(sourceJson)
          : null,
    );
  }
}

class SensorDataItem {
  const SensorDataItem({
    required this.id,
    required this.externalSensorId,
    required this.sensorName,
    required this.sensorType,
    required this.location,
    required this.readingLabel,
    required this.readingType,
    required this.value,
    required this.unit,
    required this.measuredAt,
    required this.status,
  });

  final String id;
  final String externalSensorId;
  final String sensorName;
  final String sensorType;
  final String location;
  final String readingLabel;
  final String readingType;
  final double? value;
  final String unit;
  final DateTime? measuredAt;
  final String status;

  String get displayValue {
    final current = value;
    if (current == null) return 'Aucune donnée';
    final formatted = current % 1 == 0
        ? current.toInt().toString()
        : current.toStringAsFixed(2);
    return unit.isEmpty ? formatted : '$formatted $unit';
  }

  factory SensorDataItem.fromJson(Map<String, dynamic> json) {
    return SensorDataItem(
      id: _text(json['id'], ''),
      externalSensorId: _text(json['external_sensor_id'], ''),
      sensorName: _text(json['sensor_name'], 'Capteur'),
      sensorType: _text(json['sensor_type'], ''),
      location: _text(json['location'], ''),
      readingLabel: _text(json['reading_label'], 'Mesure'),
      readingType: _text(json['reading_type'], ''),
      value: _doubleOrNull(json['value']),
      unit: _text(json['unit'], ''),
      measuredAt: _date(json['measured_at']),
      status: _text(json['status'], 'donnees_absentes'),
    );
  }
}

class SensorSyncResult {
  const SensorSyncResult({
    required this.success,
    required this.message,
    required this.sensorsProcessed,
    required this.valuesInserted,
  });

  final bool success;
  final String message;
  final int sensorsProcessed;
  final int valuesInserted;

  factory SensorSyncResult.fromJson(Map<String, dynamic> json) {
    return SensorSyncResult(
      success: json['success'] == true,
      message: _text(json['message'], ''),
      sensorsProcessed: _int(json['sensors_processed']),
      valuesInserted: _int(json['values_inserted']),
    );
  }
}

class SensorApiSourceApiException implements Exception {
  const SensorApiSourceApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}

int _int(dynamic value) => int.tryParse('${value ?? ''}') ?? 0;

double? _doubleOrNull(dynamic value) => double.tryParse('${value ?? ''}');

String _text(dynamic value, String fallback) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return fallback;
  return text;
}

DateTime? _date(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return DateTime.tryParse(text);
}
