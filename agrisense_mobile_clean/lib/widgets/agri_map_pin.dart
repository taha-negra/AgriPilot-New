import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Pin de carte moderne style "goutte d'eau" avec ombre.
class AgriMapPin extends StatelessWidget {
  const AgriMapPin({
    super.key,
    this.size = 40,
    this.color,
    this.child,
    this.showShadow = true,
  });

  AgriMapPin.number({
    super.key,
    required int number,
    this.size = 36,
    this.color,
    this.showShadow = true,
  }) : child = Text(
         '$number',
         style: TextStyle(
           color: Colors.white,
           fontSize: size * 0.28,
           fontWeight: FontWeight.w700,
         ),
       );

  AgriMapPin.icon({
    super.key,
    required IconData icon,
    this.size = 40,
    this.color,
    this.showShadow = true,
  }) : child = Icon(icon, color: Colors.white, size: size * 0.4);

  final double size;
  final Color? color;
  final Widget? child;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final pinColor = color ?? AppColors.primary;
    final shadowSize = size * 0.35;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        if (showShadow)
          Positioned(
            bottom: -shadowSize * 0.3,
            child: Container(
              width: shadowSize,
              height: shadowSize * 0.45,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(shadowSize),
              ),
            ),
          ),
        CustomPaint(
          size: Size(size, size * 1.35),
          painter: _PinPainter(color: pinColor),
        ),
        if (child != null) Positioned(top: size * 0.18, child: child!),
      ],
    );
  }
}

class _PinPainter extends CustomPainter {
  const _PinPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pinPath = Path()
      ..moveTo(size.width * 0.5, 0)
      ..quadraticBezierTo(size.width, 0, size.width, size.height * 0.42)
      ..quadraticBezierTo(
        size.width,
        size.height * 0.72,
        size.width * 0.5,
        size.height,
      )
      ..quadraticBezierTo(0, size.height * 0.72, 0, size.height * 0.42)
      ..quadraticBezierTo(0, 0, size.width * 0.5, 0)
      ..close();

    canvas.drawPath(
      pinPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );

    // Cercle blanc intérieur
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.38),
      size.width * 0.22,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
