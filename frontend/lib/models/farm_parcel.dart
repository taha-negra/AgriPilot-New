import 'dart:convert';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../utils/json_read.dart';

class ParcelDetails {
  const ParcelDetails({
    this.culture,
    this.variety,
    this.soilType,
    this.irrigationMethod,
    this.previousCrop,
    this.sameCultureTreatment,
    this.sameCultureGroupCode,
  });

  final String? culture;
  final String? variety;
  final String? soilType;
  final String? irrigationMethod;
  final String? previousCrop;
  final String? sameCultureTreatment;
  final String? sameCultureGroupCode;

  /// Le sol et la culture précédente sont facultatifs.
  bool get isComplete =>
      _hasValue(culture) && _hasValue(variety) && _hasValue(irrigationMethod);

  ParcelDetails copyWith({
    String? culture,
    String? variety,
    String? soilType,
    String? irrigationMethod,
    String? previousCrop,
    String? sameCultureTreatment,
    String? sameCultureGroupCode,
  }) {
    return ParcelDetails(
      culture: culture ?? this.culture,
      variety: variety ?? this.variety,
      soilType: soilType ?? this.soilType,
      irrigationMethod: irrigationMethod ?? this.irrigationMethod,
      previousCrop: previousCrop ?? this.previousCrop,
      sameCultureTreatment: sameCultureTreatment ?? this.sameCultureTreatment,
      sameCultureGroupCode: sameCultureGroupCode ?? this.sameCultureGroupCode,
    );
  }

  static bool _hasValue(String? value) =>
      value != null && value.trim().isNotEmpty;
}

class FarmParcel {
  const FarmParcel({
    required this.id,
    required this.name,
    required this.points,
    required this.areaHa,
    required this.isSaved,
    this.backendId,
    this.parcelleCultureId,
    this.campaignLabel,
    this.campaignStatus,
    this.campaignClosureDate,
    this.closureDataStatus,
    this.details = const ParcelDetails(),
  });

  final String id;
  final int? backendId;
  final int? parcelleCultureId;
  final String name;
  final List<LatLng> points;
  final double areaHa;
  final bool isSaved;
  final String? campaignLabel;
  final String? campaignStatus;
  final String? campaignClosureDate;
  final String? closureDataStatus;
  final ParcelDetails details;

  bool get isCampaignClosed => campaignStatus == 'CLOTUREE';

  LatLng get center {
    final latitude =
        points.fold<double>(0, (total, point) => total + point.latitude) /
        points.length;
    final longitude =
        points.fold<double>(0, (total, point) => total + point.longitude) /
        points.length;
    return LatLng(latitude, longitude);
  }

  FarmParcel copyWith({
    String? id,
    String? name,
    List<LatLng>? points,
    double? areaHa,
    bool? isSaved,
    int? backendId,
    int? parcelleCultureId,
    String? campaignLabel,
    String? campaignStatus,
    String? campaignClosureDate,
    String? closureDataStatus,
    ParcelDetails? details,
  }) {
    return FarmParcel(
      id: id ?? this.id,
      backendId: backendId ?? this.backendId,
      parcelleCultureId: parcelleCultureId ?? this.parcelleCultureId,
      name: name ?? this.name,
      points: points ?? this.points,
      areaHa: areaHa ?? this.areaHa,
      isSaved: isSaved ?? this.isSaved,
      campaignLabel: campaignLabel ?? this.campaignLabel,
      campaignStatus: campaignStatus ?? this.campaignStatus,
      campaignClosureDate: campaignClosureDate ?? this.campaignClosureDate,
      closureDataStatus: closureDataStatus ?? this.closureDataStatus,
      details: details ?? this.details,
    );
  }

  Map<String, dynamic> toGeoJson() {
    final coordinates = points
        .map(
          (point) => [
            double.parse(point.longitude.toStringAsFixed(7)),
            double.parse(point.latitude.toStringAsFixed(7)),
          ],
        )
        .toList();
    coordinates.add(coordinates.first);
    return {
      'type': 'Polygon',
      'coordinates': [coordinates],
    };
  }

  bool containsPoint(LatLng point) {
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final pi = points[i];
      final pj = points[j];
      final intersects =
          ((pi.latitude > point.latitude) != (pj.latitude > point.latitude)) &&
          (point.longitude <
              (pj.longitude - pi.longitude) *
                      (point.latitude - pi.latitude) /
                      (pj.latitude - pi.latitude) +
                  pi.longitude);
      if (intersects) inside = !inside;
    }
    return inside;
  }

  static FarmParcel? fromBackend(Map<String, dynamic> json) {
    final rawPolygon = json['coordonnees_polygone'];
    final polygon = rawPolygon is String
        ? _decodePolygon(rawPolygon)
        : rawPolygon;
    if (polygon is! Map<String, dynamic>) return null;
    final coordinates = polygon['coordinates'];
    if (coordinates is! List || coordinates.isEmpty) return null;
    final ring = coordinates.first;
    if (ring is! List) return null;

    final points = <LatLng>[];
    for (final item in ring) {
      if (item is! List || item.length < 2) continue;
      final longitude = double.tryParse('${item[0]}');
      final latitude = double.tryParse('${item[1]}');
      if (latitude == null || longitude == null) continue;
      points.add(LatLng(latitude, longitude));
    }
    if (points.length > 1 &&
        points.first.latitude == points.last.latitude &&
        points.first.longitude == points.last.longitude) {
      points.removeLast();
    }
    if (points.length < 3) return null;

    return FarmParcel(
      id: '${json['id_parcelle']}',
      backendId: int.tryParse('${json['id_parcelle']}'),
      parcelleCultureId: int.tryParse('${json['id_parcelle_culture'] ?? ''}'),
      name: '${json['nom_parcelle'] ?? 'Parcelle'}',
      points: points,
      areaHa: double.tryParse('${json['superficie_parcelle'] ?? ''}') ?? 0,
      isSaved: true,
      campaignLabel: _stringOrNull(json['campagne']),
      campaignStatus: _stringOrNull(json['statut_campagne']),
      campaignClosureDate: _dateText(json['date_cloture']),
      closureDataStatus: _stringOrNull(json['statut_donnees_cloture']),
      details: ParcelDetails(
        culture: _stringOrNull(json['nom_culture']),
        variety: _stringOrNull(json['variete']),
        soilType: _stringOrNull(json['type_sol']),
        irrigationMethod: _stringOrNull(json['methode_irrigation']),
        previousCrop: _stringOrNull(json['precedent_cultural']),
        sameCultureTreatment: _stringOrNull(
          json['mode_traitement_meme_culture'],
        ),
        sameCultureGroupCode: _stringOrNull(
          json['groupe_traitement_meme_culture'],
        ),
      ),
    );
  }

  static double polygonAreaHa(List<LatLng> points) {
    if (points.length < 3) return 0;

    const earthRadius = 6378137.0;
    var total = 0.0;
    for (var index = 0; index < points.length; index += 1) {
      final current = points[index];
      final next = points[(index + 1) % points.length];
      final lon1 = _radians(current.longitude);
      final lon2 = _radians(next.longitude);
      final lat1 = _radians(current.latitude);
      final lat2 = _radians(next.latitude);
      total += (lon2 - lon1) * (2 + math.sin(lat1) + math.sin(lat2));
    }

    final squareMeters = (total * earthRadius * earthRadius / 2).abs();
    return squareMeters / 10000;
  }

  static double _radians(double degrees) => degrees * math.pi / 180;

  static dynamic _decodePolygon(String value) {
    try {
      return jsonDecode(value);
    } catch (_) {
      return null;
    }
  }

  static String? _stringOrNull(dynamic value) {
    final text = '${value ?? ''}'.trim();
    return text.isEmpty || text == 'null' ? null : text;
  }

  static String? _dateText(dynamic value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty || text == 'null') return null;
    return text.length >= 10 ? text.substring(0, 10) : text;
  }
}

/// Une campagne d'une parcelle : ce qui y a poussé, et quand.
class ParcelCampaign {
  const ParcelCampaign({
    required this.id,
    this.culture,
    this.variety,
    this.start,
    this.end,
    this.closedOn,
    this.isClosed = false,
  });

  final int id;
  final String? culture;
  final String? variety;
  final DateTime? start;
  final DateTime? end;
  final DateTime? closedOn;
  final bool isClosed;

  factory ParcelCampaign.fromJson(Map<String, dynamic> json) => ParcelCampaign(
    id: readInt(json['id_parcelle_culture']) ?? 0,
    culture: readText(json['nom_culture']),
    variety: readText(json['variete']),
    start: readDate(json['date_debut']),
    end: readDate(json['date_fin']),
    closedOn: readDate(json['date_cloture']),
    isClosed: readText(json['statut_campagne']) == 'CLOTUREE',
  );
}
