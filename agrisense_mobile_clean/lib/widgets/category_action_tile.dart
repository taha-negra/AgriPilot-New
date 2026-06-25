import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'animated_tap_scale.dart';

/// Tuile d'action rapide : icone colore dans un cercle + label en-dessous.
/// Inspire des "Invest by Category" / "Commodities & Food" des maquettes.
///
/// Utilise dans une `Row` de 3-4 elements ou une `Wrap`.
class CategoryActionTile extends StatelessWidget {
  const CategoryActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
    this.width = 72,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    return AnimatedTapScale(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withValues(alpha: 0.95),
                    Color.lerp(color, Colors.black, 0.18) ?? color,
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: Colors.white, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
