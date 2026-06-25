import 'package:flutter/material.dart';

import 'agripilot_logo.dart';

class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _HeaderCurveClipper(),
      child: SizedBox(
        height: 174,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/startup_leaves.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
            const Positioned(
              top: 24,
              left: 0,
              right: 0,
              child: Center(
                child: AgriPilotLogo(size: 86, withBackground: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..lineTo(0, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.50,
        size.height * 1.08,
        size.width,
        size.height * 0.68,
      )
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
