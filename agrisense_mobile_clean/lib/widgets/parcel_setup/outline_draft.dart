import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../models/farm_parcel.dart';
import '../parcel_plan/parcel_geometry.dart';

/// Contour en cours de tracé : les coins posés, et de quoi revenir en arrière.
class OutlineDraft extends ChangeNotifier {
  OutlineDraft([List<LatLng> points = const []])
    : _points = List.of(points),
      _closed = points.length >= 3;

  /// Au-dessous, il s'agit d'un geste raté, pas d'une parcelle (50 m²).
  static const _smallestHa = 0.005;

  List<LatLng> _points;
  bool _closed;
  int? _selected;
  final _history = <(List<LatLng>, bool)>[];

  List<LatLng> get points => List.unmodifiable(_points);
  int get length => _points.length;
  bool get isEmpty => _points.isEmpty;
  bool get isClosed => _closed;
  bool get canClose => !_closed && _points.length >= 3;
  bool get canUndo => _history.isNotEmpty;

  /// Coin choisi, pour le supprimer.
  int? get selected => _selected;
  bool get canRemoveSelected =>
      _selected != null && (!_closed || _points.length > 3);

  double get areaHa => FarmParcel.polygonAreaHa(_points);

  /// Longueur du contour en mètres, fermé.
  double get perimeter {
    if (_points.length < 2) return 0;
    return ParcelGeometry.perimeterOf(
      ParcelGeometry.toMeters(_points, _points.first),
    );
  }

  /// Côtés qui en croisent un autre. Le côté `i` part du coin `i`.
  Set<int> get crossingSides {
    if (_points.length < 4) return const {};
    return ParcelGeometry.crossingSides(
      ParcelGeometry.toMeters(_points, _points.first),
      closed: _closed,
    );
  }

  bool get isTooSmall => _closed && areaHa < _smallestHa;
  bool get isValid => _closed && !isTooSmall && crossingSides.isEmpty;

  void _remember() => _history.add((List.of(_points), _closed));

  void add(LatLng point) {
    if (_closed) return;
    _remember();
    _points.add(point);
    _selected = null;
    notifyListeners();
  }

  void close() {
    if (!canClose) return;
    _remember();
    _closed = true;
    _selected = null;
    notifyListeners();
  }

  /// Ajoute un coin au milieu du côté [side] et renvoie son numéro.
  int insertOn(int side, LatLng point) {
    _remember();
    _points.insert(side + 1, point);
    _selected = side + 1;
    notifyListeners();
    return side + 1;
  }

  /// À appeler une fois au début d'un déplacement : il s'annule d'un coup.
  void startMove() => _remember();

  void move(int index, LatLng to) {
    _points[index] = to;
    notifyListeners();
  }

  void select(int? index) {
    if (_selected == index) return;
    _selected = index;
    notifyListeners();
  }

  void removeSelected() {
    final index = _selected;
    if (index == null || !canRemoveSelected) return;
    _remember();
    _points.removeAt(index);
    _selected = null;
    notifyListeners();
  }

  void undo() {
    if (_history.isEmpty) return;
    final (points, closed) = _history.removeLast();
    _points = points;
    _closed = closed;
    _selected = null;
    notifyListeners();
  }

  /// Efface tout. S'annule comme le reste.
  void clear() {
    if (_points.isEmpty) return;
    _remember();
    _points = [];
    _closed = false;
    _selected = null;
    notifyListeners();
  }

  /// Repart de [points], sans possibilité de revenir à l'ancien contour.
  void restart([List<LatLng> points = const []]) {
    _points = List.of(points);
    _closed = points.length >= 3;
    _selected = null;
    _history.clear();
    notifyListeners();
  }
}
