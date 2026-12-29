import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../utils/french_text.dart';
import '../task_status.dart';

/// Parcelle dont le contour est connu, prête à être tracée sur la carte.
@immutable
class FarmPlanParcel {
  const FarmPlanParcel({
    required this.name,
    required this.points,
    this.crop,
    this.areaHa,
    this.task,
    this.taskStatus,
    this.margin,
  });

  final String name;
  final List<LatLng> points;
  final String? crop;
  final double? areaHa;

  /// Prochaine opération prévue.
  final String? task;
  final TaskStatus? taskStatus;

  /// Marge de la campagne, si elle a des ventes ou des dépenses.
  final double? margin;

  String get shortName => shortParcelName(name);
}

/// Surface par culture, de la plus grande à la plus petite.
class CropShare {
  const CropShare(this.crop, this.areaHa);

  final String crop;
  final double areaHa;

  static List<CropShare> of(Iterable<FarmPlanParcel> parcels) {
    final totals = <String, double>{};
    for (final parcel in parcels) {
      final crop = (parcel.crop ?? '').trim();
      final name = crop.isEmpty ? 'Sans culture' : crop;
      totals[name] = (totals[name] ?? 0) + math.max(0, parcel.areaHa ?? 0);
    }
    return [
      for (final entry in totals.entries) CropShare(entry.key, entry.value),
    ]..sort((a, b) => b.areaHa.compareTo(a.areaHa));
  }
}
