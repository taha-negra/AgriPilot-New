import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../parcel_plan/parcel_geometry.dart';
import '../satellite_photo.dart';

/// Champs voisins qui servent d'exemple sur les pages d'entrée. Ils
/// n'appartiennent à aucun compte.
const sampleFields = [
  [
    LatLng(33.80805, -5.36541),
    LatLng(33.80795, -5.36434),
    LatLng(33.80655, -5.36382),
    LatLng(33.80648, -5.36512),
  ],
  [
    LatLng(33.80676, -5.36629),
    LatLng(33.80694, -5.36538),
    LatLng(33.80591, -5.36522),
    LatLng(33.8059, -5.36616),
  ],
  [
    LatLng(33.80645, -5.3651),
    LatLng(33.80654, -5.36381),
    LatLng(33.80545, -5.36329),
    LatLng(33.80568, -5.36499),
  ],
  [
    LatLng(33.8071, -5.36399),
    LatLng(33.80701, -5.36281),
    LatLng(33.80625, -5.36237),
    LatLng(33.80621, -5.36355),
  ],
  [
    LatLng(33.8062, -5.36355),
    LatLng(33.80624, -5.36236),
    LatLng(33.80549, -5.36195),
    LatLng(33.8054, -5.36324),
  ],
];

/// Photo satellite sur laquelle les pages d'entrée posent leurs parcelles.
class TerrainView extends StatelessWidget {
  const TerrainView({
    super.key,
    required this.framing,
    required this.zone,
    required this.builder,
    this.showCredit = true,
    this.creditBottom = 8,
    this.creditOnLeft = false,
  });

  /// Contours à cadrer dans [zone].
  final Iterable<List<LatLng>> framing;
  final Rect Function(Size size) zone;
  final Widget Function(BuildContext context, SatelliteFrame frame) builder;

  /// À désactiver seulement si la page place elle-même un [EsriCredit].
  final bool showCredit;

  /// Plus haut quand la page recouvre le bas de la photo.
  final double creditBottom;

  /// À gauche quand une parcelle occupe le coin droit.
  final bool creditOnLeft;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Parcelles agricoles vues par satellite',
      child: ClipRect(
        child: ColoredBox(
          color: AppColors.veil,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              if (size.isEmpty) return const SizedBox.shrink();
              final frame = SatelliteFrame.fit(
                framing.expand((contour) => contour),
                size: size,
                zone: zone(size),
              );
              return Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(child: SatellitePhoto(frame: frame)),
                  builder(context, frame),
                  if (showCredit)
                    Positioned(
                      left: creditOnLeft ? 20 : null,
                      right: creditOnLeft ? null : 10,
                      bottom: creditBottom,
                      child: const EsriCredit(),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Le fournisseur des images demande à être cité.
class EsriCredit extends StatelessWidget {
  const EsriCredit({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Text(
        'Images Esri',
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.white.withValues(alpha: 0.8),
          fontSize: 11,
        ),
      ),
    );
  }
}

/// Zone de cadrage en fractions de l'image.
Rect Function(Size) zoneOf(
  double left,
  double top,
  double right,
  double bottom,
) =>
    (size) => Rect.fromLTRB(
      size.width * left,
      size.height * top,
      size.width * right,
      size.height * bottom,
    );

/// État d'une parcelle à un instant de l'animation.
class TerrainField {
  const TerrainField(this.outline, {this.drawn = 1, this.light = 1, this.tint});

  final List<Offset> outline;

  /// Part du contour déjà tracée.
  final double drawn;

  /// 0 : sous le voile. 1 : en pleine lumière.
  final double light;
  final Color? tint;
}

/// Voile sombre, percé là où une parcelle est éclairée, et contours blancs.
class TerrainPainter extends CustomPainter {
  const TerrainPainter({required this.veil, this.fields = const []});

  final double veil;
  final List<TerrainField> fields;

  @override
  void paint(Canvas canvas, Size size) {
    final shapes = [
      for (final field in fields) ParcelGeometry.pathOf(field.outline),
    ];
    final around = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    for (final shape in shapes) {
      around.addPath(shape, Offset.zero);
    }
    canvas.drawPath(around, _fill(AppColors.veil, veil));

    for (final (index, field) in fields.indexed) {
      final shape = shapes[index];
      if (field.light < 1) {
        canvas.drawPath(shape, _fill(AppColors.veil, veil * (1 - field.light)));
      }
      if (field.light > 0) {
        canvas.drawPath(shape, _fill(AppColors.white, 0.07 * field.light));
      }
      if (field.tint case final tint?) {
        canvas.drawPath(shape, Paint()..color = tint);
      }
      if (field.drawn > 0) {
        canvas.drawPath(
          field.drawn >= 1 ? shape : _start(shape, field.drawn),
          terrainLine(2),
        );
      }
    }
  }

  static Paint _fill(Color color, double opacity) =>
      Paint()..color = color.withValues(alpha: opacity.clamp(0, 1));

  static Path _start(Path path, double part) {
    final result = Path();
    for (final metric in path.computeMetrics()) {
      result.addPath(metric.extractPath(0, metric.length * part), Offset.zero);
    }
    return result;
  }

  @override
  bool shouldRepaint(TerrainPainter oldDelegate) => true;
}

Paint terrainLine(double width, [double opacity = 1]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round
  ..color = AppColors.white.withValues(alpha: opacity);

/// Coin d'un contour, comme dans l'outil de dessin de l'application.
void paintTerrainCorner(Canvas canvas, Offset at, {double side = 9}) {
  final corner = Rect.fromCenter(center: at, width: side, height: side);
  canvas
    ..drawRect(corner, Paint()..color = AppColors.white)
    ..drawRect(
      corner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.veil,
    );
}

/// Texte posé au milieu d'une parcelle.
class TerrainLabel extends StatelessWidget {
  const TerrainLabel({
    super.key,
    required this.outline,
    required this.text,
    this.opacity = 1,
    this.chip = false,
    this.rise = 0,
  });

  final List<Offset> outline;
  final String text;
  final double opacity;

  /// Étiquette blanche, pour les mots. Les surfaces s'écrivent sur la photo.
  final bool chip;

  /// Décalage vers le bas pendant que le texte arrive.
  final double rise;

  /// Largeur du champ à la hauteur [y].
  double _widthAt(double y) {
    final crossings = <double>[];
    for (final (index, from) in outline.indexed) {
      final to = outline[(index + 1) % outline.length];
      if ((from.dy <= y) == (to.dy <= y)) continue;
      crossings.add(
        from.dx + (to.dx - from.dx) * (y - from.dy) / (to.dy - from.dy),
      );
    }
    if (crossings.length < 2) return double.infinity;
    return crossings.reduce(math.max) - crossings.reduce(math.min);
  }

  @override
  Widget build(BuildContext context) {
    final center = ParcelGeometry.centroidOf(outline);
    final compact = MediaQuery.sizeOf(context).width < 600;
    final chipStyle = AppTextStyles.labelSmall.copyWith(
      color: AppColors.text,
      fontSize: compact ? 11 : 13,
      height: compact ? 1.2 : null,
    );
    final label = chip
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 5 : 8,
                vertical: compact ? 2 : 3,
              ),
              child: compact
                  ? _FieldText(
                      text,
                      style: chipStyle,
                      width: _widthAt(center.dy) - 14,
                    )
                  : Text(text, style: chipStyle),
            ),
          )
        : Text(
            text,
            style: AppTextStyles.titleMedium.copyWith(
              color: AppColors.white,
              fontSize: compact ? 12 : 15,
              shadows: const [Shadow(color: Color(0xB3000000), blurRadius: 6)],
            ),
          );
    return Positioned(
      left: center.dx,
      top: center.dy + rise,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: IgnorePointer(
          child: Opacity(
            opacity: opacity.clamp(0, 1),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: compact ? 1.1 : 1.3,
              child: label,
            ),
          ),
        ),
      ),
    );
  }
}

/// Texte replié entre deux mots quand son champ est étroit, jamais au milieu
/// d'un mot.
class _FieldText extends StatelessWidget {
  const _FieldText(this.text, {required this.style, required this.width});

  final String text;
  final TextStyle style;
  final double width;

  @override
  Widget build(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final longestWord = painter.minIntrinsicWidth.ceilToDouble() + 1;
    painter.dispose();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(width, longestWord)),
      child: Text(
        text,
        style: style,
        textAlign: TextAlign.center,
        textWidthBasis: TextWidthBasis.longestLine,
      ),
    );
  }
}

/// Avancement d'une étape dans une animation, entre 0 et 1.
double stepOf(double time, {required double from, required double lasting}) =>
    Curves.easeOut.transform(math.max(0, math.min(1, (time - from) / lasting)));
