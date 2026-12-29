import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'agri_map_controls.dart';
import 'parcel_plan/parcel_geometry.dart';
import 'satellite_map_layers.dart';

/// Cadrage fixe d'une photo satellite : fait le lien entre les positions GPS
/// et les points de l'écran.
///
/// Pour les images qui ne se déplacent pas (vignettes, pages d'entrée). Les
/// cartes à manipuler utilisent `FlutterMap`.
@immutable
class SatelliteFrame {
  const SatelliteFrame._(this._origin, this.scale, this.size);

  /// Cadre [points] dans [zone], une partie de l'image de taille [size].
  factory SatelliteFrame.fit(
    Iterable<LatLng> points, {
    required Size size,
    required Rect zone,
    double maxScale = 1.5,
  }) {
    final bounds = ParcelGeometry.boundsOf([
      for (final point in points) _world(point),
    ]);
    final scale = math.min(
      maxScale,
      math.min(
        zone.width / math.max(1, bounds.width),
        zone.height / math.max(1, bounds.height),
      ),
    );
    return SatelliteFrame._(bounds.center - zone.center / scale, scale, size);
  }

  static const _tile = 256.0;

  /// Niveau de détail le plus fin des images. Les positions y sont exprimées.
  static const _closest = agriSatelliteNativeMaxZoom;
  static const _worldSize = _tile * (1 << _closest);

  final Offset _origin;

  /// Points d'écran pour un pixel de l'image la plus fine.
  final double scale;
  final Size size;

  static Offset _world(LatLng point) {
    final latitude = point.latitude * math.pi / 180;
    final y = math.log(math.tan(latitude) + 1 / math.cos(latitude));
    return Offset(
      (point.longitude + 180) / 360 * _worldSize,
      (1 - y / math.pi) / 2 * _worldSize,
    );
  }

  Offset toScreen(LatLng point) => (_world(point) - _origin) * scale;

  List<Offset> outline(List<LatLng> contour) => [
    for (final point in contour) toScreen(point),
  ];

  LatLng toLatLng(Offset position) {
    final world = position / scale + _origin;
    final y = math.pi * (1 - 2 * world.dy / _worldSize);
    final latitude = math.atan((math.exp(y) - math.exp(-y)) / 2);
    return LatLng(latitude * 180 / math.pi, world.dx / _worldSize * 360 - 180);
  }

  @override
  bool operator ==(Object other) =>
      other is SatelliteFrame &&
      other._origin == _origin &&
      other.scale == scale &&
      other.size == size;

  @override
  int get hashCode => Object.hash(_origin, scale, size);
}

/// Images satellite couvrant un [SatelliteFrame].
class SatellitePhoto extends StatelessWidget {
  const SatellitePhoto({super.key, required this.frame});

  final SatelliteFrame frame;

  @override
  Widget build(BuildContext context) {
    final density = MediaQuery.devicePixelRatioOf(context);
    // Le niveau le plus léger qui reste net sur cet écran.
    final zoom =
        (SatelliteFrame._closest +
                math.log(frame.scale * density) / math.ln2 -
                0.1)
            .ceil()
            .clamp(1, SatelliteFrame._closest);
    final span = SatelliteFrame._tile * (1 << (SatelliteFrame._closest - zoom));
    final side = span * frame.scale;
    final origin = frame._origin;
    final end = origin + frame.size.bottomRight(Offset.zero) / frame.scale;

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,
      children: [
        for (var x = origin.dx ~/ span; x <= end.dx ~/ span; x += 1)
          for (var y = origin.dy ~/ span; y <= end.dy ~/ span; y += 1)
            Positioned(
              left: (x * span - origin.dx) * frame.scale,
              top: (y * span - origin.dy) * frame.scale,
              // Un léger chevauchement évite les filets entre deux images.
              width: side + 0.6,
              height: side + 0.6,
              child: Image.network(
                satelliteImageUrl(x: x, y: y, zoom: zoom),
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
      ],
    );
  }
}

/// Surface d'un contour, en hectares.
double contourAreaHa(List<LatLng> contour) {
  if (contour.length < 3) return 0;
  final outline = ParcelGeometry.toMeters(contour, contour.first);
  return ParcelGeometry.areaOf(outline) / 10000;
}
