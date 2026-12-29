import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'api_client.dart';
import 'auth_api.dart';
import '../models/country.dart';

class PlaceSearchApi {
  PlaceSearchApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<PlaceSearchResult>> search(
    String query, {
    LatLng? near,
    int limit = 8,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.length < 2) return const [];

    final uri = Uri.parse('${AuthApi.baseUrl}/geo/search').replace(
      queryParameters: {
        'q': cleanQuery,
        'limit': '$limit',
        'pays': Country.current.code,
        if (near != null) 'lat': near.latitude.toStringAsFixed(6),
        if (near != null) 'lon': near.longitude.toStringAsFixed(6),
      },
    );

    final response = await _client.get(uri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw PlaceSearchApiException('Recherche de lieu impossible');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(PlaceSearchResult.fromJson)
        .where((place) => place.hasCoordinates)
        .toList();
  }
}

class PlaceSearchResult {
  const PlaceSearchResult({
    required this.label,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
    required this.type,
    required this.source,
  });

  final String label;
  final String? subtitle;
  final double latitude;
  final double longitude;
  final String? type;
  final String source;

  bool get hasCoordinates =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  LatLng get point => LatLng(latitude, longitude);

  factory PlaceSearchResult.fromJson(Map<String, dynamic> json) {
    return PlaceSearchResult(
      label: _text(json['label']) ?? 'Lieu sans nom',
      subtitle: _text(json['subtitle']),
      latitude: _number(json['latitude']) ?? 0,
      longitude: _number(json['longitude']) ?? 0,
      type: _text(json['type']),
      source: _text(json['source']) ?? 'Geo',
    );
  }

  static String? _text(Object? value) {
    if (value is! String) return null;
    final cleaned = value.trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  static double? _number(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class PlaceSearchApiException implements Exception {
  const PlaceSearchApiException(this.message);

  final String message;
}
