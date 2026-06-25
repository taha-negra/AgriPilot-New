import 'package:flutter/material.dart';

class AgriPilotLogo extends StatelessWidget {
  const AgriPilotLogo({
    super.key,
    required this.size,
    this.withBackground = false,
  });

  final double size;
  final bool withBackground;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'assets/brand/agripilot_logo.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );

    if (!withBackground) return logo;

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: logo,
    );
  }
}
