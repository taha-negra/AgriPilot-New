import '../utils/json_read.dart';

/// Parcelle sur laquelle on enregistre une opération.
class OperationParcel {
  const OperationParcel({
    required this.id,
    required this.name,
    this.area,
    this.crop,
    this.variety,
    this.isCampaignClosed = false,
  });

  factory OperationParcel.fromJson(Map<String, dynamic> json) =>
      OperationParcel(
        id: readInt(json['id_parcelle']) ?? 0,
        name: readText(json['nom_parcelle']) ?? 'Parcelle',
        area: readDouble(json['superficie_parcelle']),
        crop: readText(json['culture'] ?? json['nom_culture']),
        variety: readText(json['variete']),
        isCampaignClosed: readText(json['statut_campagne']) == 'CLOTUREE',
      );

  final int id;
  final String name;
  final double? area;
  final String? crop;
  final String? variety;
  final bool isCampaignClosed;

  String get cropLabel => [crop, variety].nonNulls.join(', ');
}
