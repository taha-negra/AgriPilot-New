import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';

class PdgSensorsApi {
  PdgSensorsApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<PdgSensor>> getSensors() async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/pdg-sensors/sensors'),
    );
    final data = _decode(response.body);
    if (_ok(response)) {
      return _list(data['data']).map(PdgSensor.fromJson).toList();
    }
    throw PdgSensorsApiException(_message(data), response.statusCode);
  }

  Future<List<PdgReadingValue>> getLatestValues() async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/pdg-sensors/latest'),
    );
    final data = _decode(response.body);
    if (_ok(response)) {
      return _list(data['data']).map(PdgReadingValue.fromJson).toList();
    }
    throw PdgSensorsApiException(_message(data), response.statusCode);
  }

  Future<List<PdgReading>> getReadings({required int sensorId}) async {
    final uri = Uri.parse(
      '${AuthApi.baseUrl}/pdg-sensors/readings',
    ).replace(queryParameters: {'sensor_id': '$sensorId'});
    final response = await _client.get(uri);
    final data = _decode(response.body);
    if (_ok(response)) {
      return _list(data['data']).map(PdgReading.fromJson).toList();
    }
    throw PdgSensorsApiException(_message(data), response.statusCode);
  }

  Future<PdgHistoryResponse> getReadingValues({
    required int sensorId,
    required int readingId,
    required DateTime startDate,
    required DateTime endDate,
    int limit = 1000,
  }) async {
    final uri = Uri.parse('${AuthApi.baseUrl}/pdg-sensors/reading-values')
        .replace(
          queryParameters: {
            'sensor_id': '$sensorId',
            'reading_id': '$readingId',
            'start_date': startDate.toUtc().toIso8601String(),
            'end_date': endDate.toUtc().toIso8601String(),
            'limit': '$limit',
          },
        );
    final response = await _client.get(uri);
    final data = _decode(response.body);
    if (_ok(response)) {
      return PdgHistoryResponse.fromJson(data);
    }
    throw PdgSensorsApiException(_message(data), response.statusCode);
  }

  bool _ok(http.Response response) {
    return response.statusCode >= 200 && response.statusCode < 300;
  }

  Map<String, dynamic> _decode(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _list(Object? value) {
    if (value is List) {
      return value.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  String _message(Map<String, dynamic> data) {
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.join(', ');
    return 'Données capteurs indisponibles.';
  }
}

class PdgSensor {
  const PdgSensor({
    required this.id,
    required this.name,
    required this.type,
    required this.category,
    required this.farmName,
    required this.readingsCount,
    required this.latestTimestamp,
    required this.status,
    required this.readings,
  });

  final int id;
  final String name;
  final String type;
  final String category;
  final String farmName;
  final int readingsCount;
  final DateTime? latestTimestamp;
  final PdgSensorStatus status;
  final List<PdgReading> readings;

  factory PdgSensor.fromJson(Map<String, dynamic> json) {
    return PdgSensor(
      id: _asInt(json['id']) ?? 0,
      name: _asString(json['name'], fallback: 'Capteur'),
      type: _asString(json['type'], fallback: 'Type non renseigné'),
      category: _asString(json['category'], fallback: 'other'),
      farmName: _asString(json['farm_name'], fallback: 'ENA Meknes'),
      readingsCount: _asInt(json['readings_count']) ?? 0,
      latestTimestamp: _asDate(json['latest_timestamp']),
      status: PdgSensorStatus.fromJson(_asMap(json['status'])),
      readings: _asList(json['readings']).map(PdgReading.fromJson).toList(),
    );
  }
}

class PdgSensorStatus {
  const PdgSensorStatus({
    required this.code,
    required this.label,
    required this.ageHours,
  });

  final String code;
  final String label;
  final double? ageHours;

  factory PdgSensorStatus.fromJson(Map<String, dynamic> json) {
    return PdgSensorStatus(
      code: _asString(json['code'], fallback: 'inactive'),
      label: _asString(json['label'], fallback: 'Inactif'),
      ageHours: _asDouble(json['age_hours']),
    );
  }
}

class PdgReading {
  const PdgReading({
    required this.id,
    required this.label,
    required this.type,
    required this.unit,
    required this.value,
    required this.timestamp,
    required this.chartKind,
  });

  final int id;
  final String label;
  final String type;
  final String unit;
  final double? value;
  final DateTime? timestamp;
  final String chartKind;

  factory PdgReading.fromJson(Map<String, dynamic> json) {
    return PdgReading(
      id: _asInt(json['id']) ?? 0,
      label: _asString(json['label'], fallback: 'Mesure'),
      type: _asString(json['type']),
      unit: _asString(json['unit']),
      value: _asDouble(json['value']),
      timestamp: _asDate(json['timestamp']),
      chartKind: _asString(json['chart_kind'], fallback: 'line'),
    );
  }
}

class PdgReadingValue extends PdgReading {
  const PdgReadingValue({
    required super.id,
    required super.label,
    required super.type,
    required super.unit,
    required super.value,
    required super.timestamp,
    required super.chartKind,
    required this.sensorId,
    required this.sensorName,
  });

  final int sensorId;
  final String sensorName;

  factory PdgReadingValue.fromJson(Map<String, dynamic> json) {
    return PdgReadingValue(
      id: _asInt(json['id']) ?? 0,
      label: _asString(json['label'], fallback: 'Mesure'),
      type: _asString(json['type']),
      unit: _asString(json['unit']),
      value: _asDouble(json['value']),
      timestamp: _asDate(json['timestamp']),
      chartKind: _asString(json['chart_kind'], fallback: 'line'),
      sensorId: _asInt(json['sensor_id']) ?? 0,
      sensorName: _asString(json['sensor_name'], fallback: 'Capteur'),
    );
  }
}

class PdgHistoryResponse {
  const PdgHistoryResponse({required this.stats, required this.values});

  final PdgHistoryStats stats;
  final List<PdgReadingValue> values;

  factory PdgHistoryResponse.fromJson(Map<String, dynamic> json) {
    return PdgHistoryResponse(
      stats: PdgHistoryStats.fromJson(_asMap(json['stats'])),
      values: _asList(json['data']).map(PdgReadingValue.fromJson).toList(),
    );
  }
}

class PdgHistoryStats {
  const PdgHistoryStats({
    required this.min,
    required this.max,
    required this.average,
    required this.latest,
    required this.count,
    required this.firstTimestamp,
    required this.lastTimestamp,
  });

  final double? min;
  final double? max;
  final double? average;
  final double? latest;
  final int count;
  final DateTime? firstTimestamp;
  final DateTime? lastTimestamp;

  factory PdgHistoryStats.fromJson(Map<String, dynamic> json) {
    return PdgHistoryStats(
      min: _asDouble(json['min']),
      max: _asDouble(json['max']),
      average: _asDouble(json['average']),
      latest: _asDouble(json['latest']),
      count: _asInt(json['count']) ?? 0,
      firstTimestamp: _asDate(json['first_timestamp']),
      lastTimestamp: _asDate(json['last_timestamp']),
    );
  }
}

class PdgSensorsApiException implements Exception {
  const PdgSensorsApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  return <String, dynamic>{};
}

List<Map<String, dynamic>> _asList(Object? value) {
  if (value is List) return value.whereType<Map<String, dynamic>>().toList();
  return const [];
}

String _asString(Object? value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.replaceAll(',', '.'));
  return null;
}

DateTime? _asDate(Object? value) {
  final text = _asString(value);
  if (text.isEmpty) return null;
  return DateTime.tryParse(text);
}
