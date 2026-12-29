import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'api_client.dart';
import 'auth_api.dart';
import '../theme/app_colors.dart';

class RecolteApi {
  RecolteApi({http.Client? client}) : _client = client ?? ApiClient();

  final http.Client _client;

  Future<List<Harvest>> findByParcel(int parcelId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/recoltes/parcelle/$parcelId'),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Harvest.fromJson)
          .toList();
    }
    throw RecolteApiException(
      _message(response.body, 'Chargement des récoltes impossible'),
      response.statusCode,
    );
  }

  Future<List<Harvest>> findByExploitation(int exploitationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/recoltes/exploitation/$exploitationId'),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Harvest.fromJson)
          .toList();
    }
    throw RecolteApiException(
      _message(response.body, 'Chargement des récoltes impossible'),
      response.statusCode,
    );
  }

  Future<Harvest> create({
    required int parcelId,
    required double quantity,
    required String unit,
    String? harvestMode,
    String? quality,
    required String date,
    String? note,
  }) async {
    final response = await _client.post(
      Uri.parse('${AuthApi.baseUrl}/recoltes'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'id_parcelle': parcelId,
        'quantite_recoltee': quantity,
        'unite_recolte': unit,
        'mode_recolte': _blankToNull(harvestMode),
        'qualite': _blankToNull(quality),
        'date_recolte': date,
        'remarque': _blankToNull(note),
      }),
    );

    final data = _decodeObject(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final recolteJson = data['recolte'];
      if (recolteJson is Map<String, dynamic>) {
        return Harvest.fromJson(recolteJson);
      }
      return Harvest.fromJson(data);
    }
    throw RecolteApiException(
      _message(response.body, 'Création de la récolte impossible'),
      response.statusCode,
    );
  }

  Future<List<HarvestLot>> findLotsByParcel(int parcelId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/lots-recolte/parcelle/$parcelId'),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(HarvestLot.fromJson)
          .toList();
    }
    throw RecolteApiException(
      _message(response.body, 'Chargement des lots impossible'),
      response.statusCode,
    );
  }

  Future<List<HarvestLot>> findLotsByExploitation(int exploitationId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/lots-recolte/exploitation/$exploitationId'),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final decoded = response.body.isEmpty
          ? <dynamic>[]
          : jsonDecode(response.body) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(HarvestLot.fromJson)
          .toList();
    }
    throw RecolteApiException(
      _message(response.body, 'Chargement des lots impossible'),
      response.statusCode,
    );
  }

  Future<HarvestLot> findLotById(int lotId) async {
    final response = await _client.get(
      Uri.parse('${AuthApi.baseUrl}/lots-recolte/$lotId'),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return HarvestLot.fromJson(_decodeObject(response.body));
    }
    throw RecolteApiException(
      _message(response.body, 'Chargement du lot impossible'),
      response.statusCode,
    );
  }

  static Map<String, dynamic> _decodeObject(String body) {
    if (body.isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is List && decoded.isNotEmpty) {
      final first = decoded.first;
      if (first is Map<String, dynamic>) return first;
    }
    return <String, dynamic>{};
  }

  static String _message(String body, String fallback) {
    final data = _decodeObject(body);
    final message = data['message'];
    if (message is String && message.trim().isNotEmpty) return message;
    if (message is List && message.isNotEmpty) return message.join(', ');
    return fallback;
  }

  static String? _blankToNull(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }
}

class Harvest {
  const Harvest({
    required this.id,
    required this.parcelId,
    required this.exploitationId,
    required this.culture,
    this.variety,
    required this.quantity,
    required this.unit,
    this.harvestMode,
    this.quality,
    required this.date,
    this.note,
    this.lotId,
    this.lotNumber,
    this.remainingQuantity,
    this.lotStatus,
  });

  final int id;
  final int parcelId;
  final int exploitationId;
  final String culture;
  final String? variety;
  final double quantity;
  final String unit;
  final String? harvestMode;
  final String? quality;
  final String date;
  final String? note;
  final int? lotId;
  final String? lotNumber;
  final double? remainingQuantity;
  final String? lotStatus;

  factory Harvest.fromJson(Map<String, dynamic> json) {
    return Harvest(
      id: int.tryParse('${json['id_recolte'] ?? ''}') ?? 0,
      parcelId: int.tryParse('${json['id_parcelle'] ?? ''}') ?? 0,
      exploitationId: int.tryParse('${json['id_exploitation'] ?? ''}') ?? 0,
      culture: _text(
        json['culture_snapshot'] ?? json['nom_culture'],
        'Culture',
      ),
      variety: _optionalText(json['variete_snapshot'] ?? json['variete']),
      quantity: _double(json['quantite_recoltee']) ?? 0,
      unit: _text(json['unite_recolte'], 'kg'),
      harvestMode: _optionalText(json['mode_recolte']),
      quality: _optionalText(json['qualite']),
      date: _text(json['date_recolte'], ''),
      note: _optionalText(json['remarque']),
      lotId: int.tryParse('${json['id_lot_recolte'] ?? ''}'),
      lotNumber: _optionalText(json['numero_lot']),
      remainingQuantity: _double(json['quantite_restante']),
      lotStatus: _optionalText(json['statut']),
    );
  }

  static String _text(dynamic value, String fallback) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return fallback;
    return text;
  }

  static String? _optionalText(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    return text;
  }

  static double? _double(dynamic value) {
    if (value == null) return null;
    return double.tryParse('$value');
  }
}

class HarvestLot {
  const HarvestLot({
    required this.id,
    required this.recolteId,
    required this.parcelId,
    required this.exploitationId,
    required this.lotNumber,
    this.parcelName,
    required this.culture,
    this.variety,
    required this.initialQuantity,
    required this.remainingQuantity,
    required this.unit,
    this.quality,
    required this.status,
    this.storageLocation,
    this.date,
    this.note,
  });

  final int id;
  final int recolteId;
  final int parcelId;
  final int exploitationId;
  final String lotNumber;
  final String? parcelName;
  final String culture;
  final String? variety;
  final double initialQuantity;
  final double remainingQuantity;
  final String unit;
  final String? quality;
  final String status;
  final String? storageLocation;
  final String? date;
  final String? note;

  factory HarvestLot.fromJson(Map<String, dynamic> json) {
    return HarvestLot(
      id: int.tryParse('${json['id_lot_recolte'] ?? ''}') ?? 0,
      recolteId: int.tryParse('${json['id_recolte'] ?? ''}') ?? 0,
      parcelId: int.tryParse('${json['id_parcelle'] ?? ''}') ?? 0,
      exploitationId: int.tryParse('${json['id_exploitation'] ?? ''}') ?? 0,
      lotNumber: _text(json['numero_lot'], 'LOT-000'),
      parcelName: _optionalText(json['nom_parcelle']),
      culture: _text(json['culture_snapshot'], 'Culture'),
      variety: _optionalText(json['variete_snapshot']),
      initialQuantity: _double(json['quantite_initiale']) ?? 0,
      remainingQuantity: _double(json['quantite_restante']) ?? 0,
      unit: _text(json['unite'], 'kg'),
      quality: _optionalText(json['qualite']),
      status: _text(json['statut'], 'disponible'),
      storageLocation: _optionalText(json['emplacement_stockage']),
      date: _optionalText(json['date_recolte']),
      note: _optionalText(json['remarque']),
    );
  }

  static String _text(dynamic value, String fallback) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return fallback;
    return text;
  }

  static String? _optionalText(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    return text;
  }

  static double? _double(dynamic value) {
    if (value == null) return null;
    return double.tryParse('$value');
  }

  String get statusLabel {
    switch (status) {
      case 'disponible':
        return 'Disponible';
      case 'partiellement_vendu':
        return 'Partiellement vendu';
      case 'epuise':
        return 'Épuisé';
      default:
        return status;
    }
  }

  Color get statusColor {
    switch (status) {
      case 'disponible':
        return AppColors.success;
      case 'partiellement_vendu':
        return AppColors.warning;
      case 'epuise':
        return AppColors.error;
      default:
        return AppColors.muted;
    }
  }
}

class RecolteApiException implements Exception {
  RecolteApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;
}
