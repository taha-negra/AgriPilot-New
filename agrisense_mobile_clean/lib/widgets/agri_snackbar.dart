import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum AgriSnackType { success, error, info, warning }

/// SnackBar stylisé réutilisable avec icône et couleur thématique.
///
/// Usage :
/// ```dart
/// AgriSnackBar.show(context, 'Profil mis à jour', type: AgriSnackType.success);
/// ```
class AgriSnackBar {
  AgriSnackBar._();

  static void show(
    BuildContext context,
    String message, {
    AgriSnackType type = AgriSnackType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    final (icon, color) = _style(type);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        elevation: 4,
        duration: duration,
      ),
    );
  }

  static (IconData, Color) _style(AgriSnackType type) {
    return switch (type) {
      AgriSnackType.success => (Icons.check_circle_outline, AppColors.primary),
      AgriSnackType.error => (Icons.error_outline, const Color(0xFFE74C3C)),
      AgriSnackType.warning => (
        Icons.warning_amber_rounded,
        const Color(0xFFE67E22),
      ),
      AgriSnackType.info => (Icons.info_outline, const Color(0xFF3498DB)),
    };
  }
}
