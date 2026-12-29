import 'dart:math' as math;
import 'dart:ui';

import 'package:latlong2/latlong.dart' show LatLng;

/// Géométrie des contours de parcelles.
class ParcelGeometry {
  ParcelGeometry._();

  static const _metersPerDegree = 111320.0;

  /// Met un contour à la taille d'une vignette, centré, sans le déformer.
  static List<Offset> fit(List<LatLng> contour, Size size) {
    if (contour.length < 3 || size.isEmpty) return const [];
    final outline = toMeters(contour, contour.first);
    final bounds = boundsOf(outline);
    final scale = math.min(
      size.width / math.max(1, bounds.width),
      size.height / math.max(1, bounds.height),
    );
    final shift = size.center(Offset.zero) - bounds.center * scale;
    return [for (final point in outline) point * scale + shift];
  }

  /// Positions en mètres autour de [origin], vers l'est et vers le sud.
  static List<Offset> toMeters(List<LatLng> contour, LatLng origin) {
    final perLongitude =
        _metersPerDegree * math.cos(origin.latitude * math.pi / 180);
    return [
      for (final point in contour)
        Offset(
          (point.longitude - origin.longitude) * perLongitude,
          (origin.latitude - point.latitude) * _metersPerDegree,
        ),
    ];
  }

  static Rect boundsOf(List<Offset> outline) {
    var left = outline.first.dx, right = left;
    var top = outline.first.dy, bottom = top;
    for (final point in outline) {
      left = math.min(left, point.dx);
      right = math.max(right, point.dx);
      top = math.min(top, point.dy);
      bottom = math.max(bottom, point.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  static double _signedArea(List<Offset> outline) {
    var total = 0.0;
    for (var i = 0; i < outline.length; i += 1) {
      final a = outline[i];
      final b = outline[(i + 1) % outline.length];
      total += a.dx * b.dy - b.dx * a.dy;
    }
    return total / 2;
  }

  static double areaOf(List<Offset> outline) => _signedArea(outline).abs();

  static Offset centroidOf(List<Offset> outline) {
    final area = _signedArea(outline);
    if (area.abs() < 1e-6) return boundsOf(outline).center;
    var x = 0.0, y = 0.0;
    for (var i = 0; i < outline.length; i += 1) {
      final a = outline[i];
      final b = outline[(i + 1) % outline.length];
      final cross = a.dx * b.dy - b.dx * a.dy;
      x += (a.dx + b.dx) * cross;
      y += (a.dy + b.dy) * cross;
    }
    return Offset(x / (6 * area), y / (6 * area));
  }

  /// Centre d'un contour, pour y poser une étiquette sur la carte.
  static LatLng centerOf(List<LatLng> contour) {
    final center = centroidOf([
      for (final point in contour) Offset(point.longitude, point.latitude),
    ]);
    return LatLng(center.dy, center.dx);
  }

  /// Direction des rangs : ils suivent le plus long côté, comme au champ.
  static double rowAngle(List<Offset> outline) {
    var longest = 0.0;
    var angle = 0.0;
    for (var i = 0; i < outline.length; i += 1) {
      final side = outline[(i + 1) % outline.length] - outline[i];
      if (side.distance > longest) {
        longest = side.distance;
        angle = side.direction;
      }
    }
    return angle;
  }

  static bool contains(List<Offset> outline, Offset point) {
    var inside = false;
    for (var i = 0, j = outline.length - 1; i < outline.length; j = i++) {
      final a = outline[i];
      final b = outline[j];
      if ((a.dy > point.dy) != (b.dy > point.dy) &&
          point.dx < (b.dx - a.dx) * (point.dy - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }

  static double perimeterOf(List<Offset> outline) {
    var total = 0.0;
    for (var i = 0; i < outline.length; i += 1) {
      total += (outline[(i + 1) % outline.length] - outline[i]).distance;
    }
    return total;
  }

  /// Côtés qui en croisent un autre. Le côté `i` va du coin `i` au suivant ; le
  /// dernier n'existe que si le contour est fermé.
  static Set<int> crossingSides(List<Offset> outline, {required bool closed}) {
    final count = closed ? outline.length : outline.length - 1;
    final crossing = <int>{};
    for (var i = 0; i < count; i += 1) {
      for (var j = i + 2; j < count; j += 1) {
        // Le dernier côté touche le premier par leur coin commun.
        if (closed && i == 0 && j == count - 1) continue;
        final crosses = _cross(
          outline[i],
          outline[i + 1],
          outline[j],
          outline[(j + 1) % outline.length],
        );
        if (crosses) crossing.addAll([i, j]);
      }
    }
    return crossing;
  }

  static bool _cross(Offset a, Offset b, Offset c, Offset d) {
    double side(Offset from, Offset to, Offset point) =>
        (to.dx - from.dx) * (point.dy - from.dy) -
        (to.dy - from.dy) * (point.dx - from.dx);
    return side(a, b, c) * side(a, b, d) < 0 &&
        side(c, d, a) * side(c, d, b) < 0;
  }

  /// Part de [outline] couverte par [other], entre 0 et 1. Estimée sur une
  /// grille de points : assez fin pour prévenir d'un recouvrement.
  static double overlapShare(List<Offset> outline, List<Offset> other) {
    if (outline.length < 3 || other.length < 3) return 0;
    final bounds = boundsOf(outline);
    if (!bounds.overlaps(boundsOf(other))) return 0;
    const steps = 24;
    var inside = 0, shared = 0;
    for (var column = 0; column < steps; column += 1) {
      for (var row = 0; row < steps; row += 1) {
        final point = Offset(
          bounds.left + (column + 0.5) / steps * bounds.width,
          bounds.top + (row + 0.5) / steps * bounds.height,
        );
        if (!contains(outline, point)) continue;
        inside += 1;
        if (contains(other, point)) shared += 1;
      }
    }
    return inside == 0 ? 0 : shared / inside;
  }

  static Path pathOf(List<Offset> outline) => Path()..addPolygon(outline, true);
}
