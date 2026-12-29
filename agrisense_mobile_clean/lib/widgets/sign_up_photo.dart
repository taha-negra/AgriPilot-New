import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'auth_layout.dart';
import 'parcel_plan/parcel_geometry.dart';
import 'welcome/terrain_view.dart';

/// Photo de l'inscription : chaque champ bien rempli trace un côté de la
/// parcelle, où s'écrit le nom de la personne. Au dernier, elle s'éclaire et
/// ses voisines apparaissent.
class SignUpPhoto extends StatelessWidget {
  const SignUpPhoto({
    super.key,
    required this.wide,
    required this.sides,
    required this.owner,
  });

  final bool wide;

  /// Les quatre champs, dans l'ordre : leur nom, et s'ils sont bien remplis.
  final List<(String, bool)> sides;

  /// Nom en cours de saisie.
  final String owner;

  static const _field = 2;

  /// « Karim Alaoui » donne « Exploitation de Karim Alaoui ».
  static String? titleFor(String owner) {
    final name = owner.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return null;
    final short = name.length > 26 ? '${name.substring(0, 25)}…' : name;
    final elided = RegExp(
      '^[aeiouyàâéèêëîïôûAEIOUYÀÂÉÈÊËÎÏÔÛ]',
    ).hasMatch(short);
    return 'Exploitation ${elided ? 'd’' : 'de '}$short';
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final phone = AppSpacing.isPhone(context);
    final isDone = sides.every((side) => side.$2);
    return TerrainView(
      // Sur téléphone, le formulaire remonte sur le bas de la photo.
      creditBottom: wide ? 8 : AppSpacing.sheetRadius + 6,
      creditOnLeft: !wide,
      framing: [sampleFields[_field]],
      zone: wide
          ? (size) => authPhotoZone(size).deflate(size.shortestSide * 0.07)
          : zoneOf(0.24, 0.26, 0.76, 0.84),
      builder: (_, frame) {
        final outline = frame.outline(sampleFields[_field]);
        final title = titleFor(owner);
        return TweenAnimationBuilder<List<double>>(
          tween: _LevelsTween([
            for (final (_, filled) in sides) filled ? 1 : 0,
            isDone ? 1 : 0,
          ]),
          duration: Duration(milliseconds: still ? 0 : 650),
          curve: Curves.easeInOut,
          builder: (context, levels, _) {
            final glow = levels.last;
            return Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: TerrainPainter(
                    veil: 0.6,
                    fields: [
                      TerrainField(outline, drawn: 0, light: glow),
                      for (final (index, field) in sampleFields.indexed)
                        // Sur téléphone, ceux de gauche barreraient le logo.
                        if (index > _field || (index < _field && !phone))
                          TerrainField(
                            frame.outline(field),
                            drawn: glow,
                            light: glow * 0.55,
                          ),
                    ],
                  ),
                  foregroundPainter: _SidesPainter(outline, levels),
                ),
                if (wide)
                  for (final (index, (name, filled)) in sides.indexed)
                    _SideName(
                      outline: outline,
                      side: index,
                      name: name,
                      filled: filled,
                      fading: glow,
                    ),
                if (title != null)
                  TerrainLabel(
                    outline: outline,
                    text: phone ? title.replaceFirst(' ', '\n') : title,
                    chip: true,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Fait avancer chaque côté à son rythme.
class _LevelsTween extends Tween<List<double>> {
  _LevelsTween(List<double> end) : super(end: end);

  @override
  List<double> lerp(double t) => [
    for (final (index, value) in end!.indexed)
      lerpDouble(begin![index], value, t)!,
  ];
}

/// Nom du champ, écrit le long du côté qu'il trace.
class _SideName extends StatelessWidget {
  const _SideName({
    required this.outline,
    required this.side,
    required this.name,
    required this.filled,
    required this.fading,
  });

  final List<Offset> outline;
  final int side;
  final String name;
  final bool filled;

  /// Quand la parcelle est complète, les noms s'effacent : elle reste seule.
  final double fading;

  @override
  Widget build(BuildContext context) {
    final from = outline[side];
    final to = outline[(side + 1) % outline.length];
    final middle = (from + to) / 2;
    final span = to - from;
    var outward = Offset(-span.dy, span.dx) / span.distance;
    final center = ParcelGeometry.centroidOf(outline);
    if ((middle + outward - center).distance < (middle - center).distance) {
      outward = -outward;
    }
    final at = middle + outward * 20;
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: FractionalTranslation(
        // Le texte part du côté et s'écarte de la parcelle.
        translation: Offset((outward.dx - 1) / 2, (outward.dy - 1) / 2),
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: AnimatedOpacity(
              opacity: (filled ? 1 : 0.62) * (1 - fading),
              duration: const Duration(milliseconds: 250),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (filled)
                    const Padding(
                      padding: EdgeInsets.only(right: 5),
                      child: Icon(
                        Icons.check,
                        size: 16,
                        color: AppColors.white,
                      ),
                    ),
                  Text(
                    name,
                    style: AppTextStyles.titleSmall.copyWith(
                      color: AppColors.white,
                      shadows: const [
                        Shadow(color: Color(0xB3000000), blurRadius: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidesPainter extends CustomPainter {
  const _SidesPainter(this.outline, this.levels);

  final List<Offset> outline;

  /// Part tracée de chaque côté, puis éclairage de la parcelle.
  final List<double> levels;

  @override
  void paint(Canvas canvas, Size size) {
    for (final metric in ParcelGeometry.pathOf(outline).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 11) {
        canvas.drawPath(metric.extractPath(at, at + 5), terrainLine(1.5, 0.6));
      }
    }
    for (var i = 0; i < outline.length; i += 1) {
      if (levels[i] == 0) continue;
      final start = outline[i];
      final end = outline[(i + 1) % outline.length];
      canvas.drawLine(
        start,
        Offset.lerp(start, end, levels[i])!,
        terrainLine(3.5),
      );
    }
    for (final corner in outline) {
      paintTerrainCorner(canvas, corner, side: 11);
    }
  }

  @override
  bool shouldRepaint(_SidesPainter oldDelegate) => true;
}
