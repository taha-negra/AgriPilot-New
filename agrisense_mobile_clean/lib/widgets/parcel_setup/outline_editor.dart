import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';
import '../parcel_plan/parcel_geometry.dart';
import '../welcome/terrain_view.dart';
import 'outline_draft.dart';

/// Couche d'une carte qui montre un [OutlineDraft] et permet de le corriger :
/// glisser un coin le déplace, glisser le milieu d'un côté ajoute un coin.
///
/// Les gestes loin d'une poignée passent à la carte.
class OutlineEditor extends StatefulWidget {
  const OutlineEditor({
    super.key,
    required this.draft,
    required this.cursor,
    required this.onClose,
    this.neighbours = const [],
    this.spotlight = false,
    this.locked = false,
  });

  final OutlineDraft draft;

  /// Position de la souris, pour prévoir le prochain côté.
  final ValueListenable<LatLng?> cursor;

  /// Le premier coin a été touché : le contour peut se fermer.
  final VoidCallback onClose;

  /// Contours des parcelles voisines, dont les coins attirent ceux du tracé.
  final List<List<LatLng>> neighbours;

  /// Assombrit tout ce qui n'est pas la parcelle.
  final bool spotlight;

  /// Montre le contour sans permettre de le changer.
  final bool locked;

  /// Position à retenir pour un point de l'écran : le coin d'une parcelle
  /// voisine s'il est tout près, pour que deux parcelles partagent leur bord.
  static LatLng positionAt(
    MapCamera camera,
    Offset at,
    List<List<LatLng>> neighbours,
  ) {
    var nearest = _snapDistance;
    LatLng? corner;
    for (final outline in neighbours) {
      for (final point in outline) {
        final distance = (camera.latLngToScreenOffset(point) - at).distance;
        if (distance < nearest) {
          nearest = distance;
          corner = point;
        }
      }
    }
    return corner ?? camera.screenOffsetToLatLng(at);
  }

  static const _snapDistance = 12.0;

  @override
  State<OutlineEditor> createState() => _OutlineEditorState();
}

/// Un coin, ou le milieu du côté qui part de ce coin.
typedef _Handle = ({int index, bool isMiddle});

class _OutlineEditorState extends State<OutlineEditor> {
  late MapCamera _camera;

  _Handle? _held;
  int? _moving;
  Offset _start = Offset.zero;
  Offset _origin = Offset.zero;
  double _slop = 6;

  OutlineDraft get _draft => widget.draft;

  _Handle? _handleAt(PointerDownEvent event) {
    final reach = event.kind == PointerDeviceKind.mouse ? 14.0 : 22.0;
    final corners = _outlineOf(_draft.points, _camera);
    final at = event.localPosition;

    _Handle? found;
    var nearest = reach;
    for (final (index, corner) in corners.indexed) {
      final distance = (corner - at).distance;
      if (distance < nearest) {
        nearest = distance;
        found = (index: index, isMiddle: false);
      }
    }
    if (found != null || !_draft.isClosed) return found;
    for (final (index, middle) in _middlesOf(corners)) {
      final distance = (middle - at).distance;
      if (distance < nearest) {
        nearest = distance;
        found = (index: index, isMiddle: true);
      }
    }
    return found;
  }

  void _onDown(PointerDownEvent event) {
    final handle = _handleAt(event)!;
    final corners = _outlineOf(_draft.points, _camera);
    _held = handle;
    _moving = null;
    _start = event.localPosition;
    _slop = event.kind == PointerDeviceKind.mouse ? 2 : 6;
    _origin = handle.isMiddle
        ? _middle(corners, handle.index)
        : corners[handle.index];
  }

  void _onMove(Offset position) {
    final held = _held;
    if (held == null) return;
    final shift = position - _start;
    if (_moving == null) {
      if (shift.distance < _slop) return;
      if (held.isMiddle) {
        _moving = _draft.insertOn(
          held.index,
          _camera.screenOffsetToLatLng(_origin),
        );
      } else {
        _draft.startMove();
        _draft.select(held.index);
        _moving = held.index;
      }
    }
    final target = _origin + shift;
    _draft.move(
      _moving!,
      OutlineEditor.positionAt(
        _camera,
        Offset(
          target.dx.clamp(4, math.max(4, _camera.size.width - 4)),
          target.dy.clamp(4, math.max(4, _camera.size.height - 4)),
        ),
        widget.neighbours,
      ),
    );
  }

  void _onUp() {
    final held = _held;
    final moved = _moving != null;
    _held = null;
    _moving = null;
    if (held == null || moved) return;
    if (held.isMiddle) {
      _draft.insertOn(held.index, _camera.screenOffsetToLatLng(_origin));
    } else if (held.index == 0 && _draft.canClose) {
      widget.onClose();
    } else {
      _draft.select(_draft.selected == held.index ? null : held.index);
    }
  }

  void _onCancel() {
    _held = null;
    _moving = null;
  }

  @override
  Widget build(BuildContext context) {
    _camera = MapCamera.of(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        _HandleRecognizer:
            GestureRecognizerFactoryWithHandlers<_HandleRecognizer>(
              () => _HandleRecognizer(debugOwner: this),
              (recognizer) => recognizer
                ..isOnHandle = ((event) =>
                    !widget.locked && _handleAt(event) != null)
                ..onDown = _onDown
                ..onMove = _onMove
                ..onUp = _onUp
                ..onCancel = _onCancel,
            ),
      },
      child: CustomPaint(
        size: Size.infinite,
        painter: _DraftPainter(
          draft: _draft,
          cursor: widget.cursor,
          camera: _camera,
          spotlight: widget.spotlight,
          locked: widget.locked,
          textScaler: MediaQuery.textScalerOf(context),
        ),
      ),
    );
  }
}

/// Prend la main dès qu'un doigt se pose sur une poignée : la carte ne bouge
/// pas en même temps.
class _HandleRecognizer extends OneSequenceGestureRecognizer {
  _HandleRecognizer({super.debugOwner});

  bool Function(PointerDownEvent event)? isOnHandle;
  void Function(PointerDownEvent event)? onDown;
  void Function(Offset position)? onMove;
  VoidCallback? onUp;
  VoidCallback? onCancel;

  int? _pointer;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null &&
      event.buttons == kPrimaryButton &&
      (isOnHandle?.call(event) ?? false) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    resolve(GestureDisposition.accepted);
    onDown?.call(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      onMove?.call(event.localPosition);
    } else if (event is PointerUpEvent) {
      onUp?.call();
    } else if (event is PointerCancelEvent) {
      onCancel?.call();
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _pointer = null;

  @override
  String get debugDescription => 'poignée de contour';
}

List<Offset> _outlineOf(List<LatLng> points, MapCamera camera) => [
  for (final point in points) camera.latLngToScreenOffset(point),
];

Offset _middle(List<Offset> corners, int side) =>
    (corners[side] + corners[(side + 1) % corners.length]) / 2;

/// Milieux des côtés assez longs à l'écran pour porter une poignée.
Iterable<(int, Offset)> _middlesOf(List<Offset> corners) sync* {
  for (var side = 0; side < corners.length; side += 1) {
    final end = corners[(side + 1) % corners.length];
    if ((end - corners[side]).distance >= 56) {
      yield (side, _middle(corners, side));
    }
  }
}

class _DraftPainter extends CustomPainter {
  _DraftPainter({
    required this.draft,
    required this.cursor,
    required this.camera,
    required this.spotlight,
    required this.locked,
    required this.textScaler,
  }) : super(repaint: Listenable.merge([draft, cursor]));

  final OutlineDraft draft;
  final ValueListenable<LatLng?> cursor;
  final MapCamera camera;
  final bool spotlight;
  final bool locked;
  final TextScaler textScaler;

  static const _wrong = Color(0xFFFF8A73);

  @override
  void paint(Canvas canvas, Size size) {
    final corners = _outlineOf(draft.points, camera);
    if (corners.isEmpty) return;
    final closed = draft.isClosed;

    if (corners.length >= 3) {
      final field = ParcelGeometry.pathOf(corners);
      if (spotlight && closed) {
        canvas.drawPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(Offset.zero & size)
            ..addPath(field, Offset.zero),
          Paint()..color = AppColors.veil.withValues(alpha: 0.4),
        );
      }
      canvas.drawPath(
        field,
        Paint()..color = AppColors.white.withValues(alpha: closed ? 0.1 : 0.16),
      );
    }

    final crossing = draft.crossingSides;
    final sides = closed ? corners.length : corners.length - 1;
    for (var side = 0; side < sides; side += 1) {
      final end = corners[(side + 1) % corners.length];
      _line(
        canvas,
        corners[side],
        end,
        color: crossing.contains(side) ? _wrong : AppColors.white,
      );
    }

    if (!closed) {
      final at = cursor.value;
      if (at != null) {
        final next = camera.latLngToScreenOffset(at);
        _dashes(canvas, corners.last, next, 0.9);
        if (corners.length >= 2) _dashes(canvas, next, corners.first, 0.5);
      } else if (corners.length >= 3) {
        _dashes(canvas, corners.last, corners.first, 0.6);
      }
    } else {
      _lengths(canvas, corners);
      if (locked) return;
      for (final (_, middle) in _middlesOf(corners)) {
        canvas
          ..drawCircle(middle, 6, Paint()..color = AppColors.veil)
          ..drawCircle(middle, 4.5, Paint()..color = AppColors.white);
      }
    }

    if (draft.canClose) {
      // Le premier coin s'élargit : c'est lui qu'il faut toucher pour finir.
      canvas
        ..drawCircle(
          corners.first,
          15,
          Paint()..color = AppColors.white.withValues(alpha: 0.3),
        )
        ..drawCircle(corners.first, 15, terrainLine(1.5));
    }
    for (final (index, corner) in corners.indexed) {
      paintTerrainCorner(
        canvas,
        corner,
        side: index == draft.selected ? 17 : 13,
      );
      if (index == draft.selected) {
        canvas.drawRect(
          Rect.fromCenter(center: corner, width: 9, height: 9),
          Paint()..color = AppColors.primary,
        );
      }
    }
  }

  /// Un trait sombre dessous garde le contour lisible sur un sol clair.
  void _line(Canvas canvas, Offset from, Offset to, {required Color color}) {
    canvas
      ..drawLine(
        from,
        to,
        Paint()
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = AppColors.veil.withValues(alpha: 0.45),
      )
      ..drawLine(from, to, terrainLine(2.5)..color = color);
  }

  void _dashes(Canvas canvas, Offset from, Offset to, double opacity) {
    final length = (to - from).distance;
    if (length < 1) return;
    final direction = (to - from) / length;
    for (var at = 0.0; at < length; at += 12) {
      canvas.drawLine(
        from + direction * at,
        from + direction * math.min(at + 6, length),
        terrainLine(2, opacity),
      );
    }
  }

  /// Longueur de chaque côté, écrite à l'extérieur de la parcelle.
  void _lengths(Canvas canvas, List<Offset> corners) {
    final points = draft.points;
    final meters = ParcelGeometry.toMeters(points, points.first);
    final center = ParcelGeometry.centroidOf(corners);
    for (final (side, middle) in _middlesOf(corners)) {
      final next = (side + 1) % corners.length;
      final span = corners[next] - corners[side];
      if (span.distance < 84) continue;
      final length = (meters[next] - meters[side]).distance;
      final label = TextPainter(
        text: TextSpan(
          text: '${formatNumber(length, decimals: 0)}\u00a0m',
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.white,
            shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 5)],
          ),
        ),
        textDirection: TextDirection.ltr,
        textScaler: textScaler.clamp(maxScaleFactor: 1.3),
      )..layout();
      var outward = Offset(-span.dy, span.dx) / span.distance;
      if ((middle + outward - center).distance < (middle - center).distance) {
        outward = -outward;
      }
      final at =
          middle +
          outward *
              (12 +
                  label.width / 2 * outward.dx.abs() +
                  label.height / 2 * outward.dy.abs());
      label
        ..paint(canvas, at - Offset(label.width / 2, label.height / 2))
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_DraftPainter oldDelegate) =>
      oldDelegate.draft != draft ||
      oldDelegate.camera != camera ||
      oldDelegate.spotlight != spotlight ||
      oldDelegate.locked != locked ||
      oldDelegate.textScaler != textScaler;
}
