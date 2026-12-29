import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/farm_parcel.dart';

/// Contour et culture connus d'une parcelle.
@immutable
class ParcelShape {
  const ParcelShape({required this.points, this.crop});

  final List<LatLng> points;
  final String? crop;
}

/// Contours des parcelles de l'exploitation ouverte.
///
/// L'accueil le remplit. Les autres écrans, qui ne reçoivent qu'un nom ou un
/// identifiant de parcelle, y retrouvent sa silhouette.
class ParcelShapeBook extends ChangeNotifier {
  ParcelShapeBook();

  static final instance = ParcelShapeBook();

  final _byId = <int, ParcelShape>{};
  final _byName = <String, ParcelShape>{};

  /// Remplace tout le contenu : deux exploitations ne se mélangent jamais.
  void replaceWith(Iterable<FarmParcel> parcels) {
    _byId.clear();
    _byName.clear();
    for (final parcel in parcels) {
      final shape = ParcelShape(
        points: parcel.points,
        crop: parcel.details.culture,
      );
      final id = parcel.backendId;
      if (id != null) _byId[id] = shape;
      _byName[_key(parcel.name)] = shape;
    }
    notifyListeners();
  }

  ParcelShape? find({int? id, String? name}) {
    return _byId[id] ?? (name == null ? null : _byName[_key(name)]);
  }

  static String _key(String name) => name.trim().toLowerCase();
}
