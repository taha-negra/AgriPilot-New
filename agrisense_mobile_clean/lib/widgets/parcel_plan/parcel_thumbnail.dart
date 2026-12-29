import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../state/parcel_shape_book.dart';
import '../../theme/app_colors.dart';
import '../satellite_photo.dart';
import 'parcel_geometry.dart';

/// Vignette d'une parcelle : sa vraie photo satellite, contour tracé dessus.
///
/// Sans contour fourni, elle le cherche dans [ParcelShapeBook] par identifiant
/// ou par nom. Une parcelle sans contour GPS reçoit un pictogramme de carte.
class ParcelThumbnail extends StatelessWidget {
  const ParcelThumbnail({
    super.key,
    this.points,
    this.parcelId,
    this.parcelName,
    this.size = 40,
  });

  final List<LatLng>? points;
  final int? parcelId;
  final String? parcelName;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ParcelShapeBook.instance,
      builder: (context, _) {
        final contour =
            points ??
            ParcelShapeBook.instance
                .find(id: parcelId, name: parcelName)
                ?.points ??
            const <LatLng>[];
        return ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox.square(
              dimension: size,
              child: contour.length < 3 ? const _NoContour() : _photo(contour),
            ),
          ),
        );
      },
    );
  }

  Widget _photo(List<LatLng> contour) {
    final frame = SatelliteFrame.fit(
      contour,
      size: Size.square(size),
      zone: Rect.fromLTWH(0, 0, size, size).deflate(size * 0.13),
      maxScale: 1,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.primaryMedium),
        SatellitePhoto(frame: frame),
        CustomPaint(painter: _OutlinePainter(frame.outline(contour))),
      ],
    );
  }
}

class _NoContour extends StatelessWidget {
  const _NoContour();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.primaryLight,
      child: Icon(Icons.map_outlined, size: 20, color: AppColors.primary),
    );
  }
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter(this.outline);

  final List<Offset> outline;

  @override
  void paint(Canvas canvas, Size size) {
    final field = ParcelGeometry.pathOf(outline);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addPath(field, Offset.zero),
      Paint()..color = AppColors.veil.withValues(alpha: 0.42),
    );
    canvas.drawPath(
      field,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.white,
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter oldDelegate) =>
      !listEquals(oldDelegate.outline, outline);
}
