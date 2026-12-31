import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// Les deux feuilles du logo, dessinées d'une seule couleur : lisibles à petite
/// taille, là où le logo complet ne l'est plus.
class FilahaPilotMark extends StatelessWidget {
  const FilahaPilotMark({super.key, this.size = 22, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _MarkPainter(color));
  }
}

/// Feuilles et nom, sur une ligne.
class FilahaPilotBrand extends StatelessWidget {
  const FilahaPilotBrand({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilahaPilotMark(color: color),
        const SizedBox(width: 9),
        Text(
          'FilahaPilot',
          // Un logo garde sa taille à côté de son dessin.
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.1),
          style: AppTextStyles.headlineMedium.copyWith(color: color),
        ),
      ],
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final path = Path()
      ..moveTo(11, 13.2)
      ..cubicTo(10.6, 8.9, 7.6, 6.4, 2.5, 6.5)
      ..cubicTo(2.4, 11.4, 5.5, 14.1, 11, 13.2)
      ..close()
      ..moveTo(12.6, 11.2)
      ..cubicTo(11.9, 6.2, 15.2, 2.9, 21.6, 3)
      ..cubicTo(21.7, 9.2, 18.4, 12.3, 12.6, 11.2)
      ..close()
      ..addRect(const Rect.fromLTWH(10.8, 14.5, 2, 6.5));
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => oldDelegate.color != color;
}
