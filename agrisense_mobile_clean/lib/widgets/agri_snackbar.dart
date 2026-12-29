import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'agri_notice.dart';
import 'agri_sheet.dart';

enum AgriSnackType { success, error, info, warning }

/// Message court après une action.
///
/// Depuis une fenêtre ouverte par `showAgriSheet`, il s'écrit dans la fenêtre :
/// en bas de la page, elle le cacherait. Seule une réussite s'affiche toujours
/// dans la page, puisque la fenêtre se ferme.
class AgriSnackBar {
  AgriSnackBar._();

  static void show(
    BuildContext context,
    String message, {
    AgriSnackType type = AgriSnackType.info,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (type != AgriSnackType.success) {
      if (AgriSheetScope.maybeOf(context) case final sheet?) {
        return sheet.showMessage(message, switch (type) {
          AgriSnackType.error => AgriNoticeTone.error,
          AgriSnackType.warning => AgriNoticeTone.warning,
          _ => AgriNoticeTone.info,
        });
      }
    }

    final (icon, color) = switch (type) {
      AgriSnackType.success => (Icons.check_circle_outline, AppColors.primary),
      AgriSnackType.error => (Icons.error_outline, AppColors.error),
      AgriSnackType.warning => (Icons.warning_amber_rounded, AppColors.warning),
      AgriSnackType.info => (Icons.info_outline, AppColors.info),
    };
    final wide = MediaQuery.sizeOf(context).width >= AppSpacing.wideLayout;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: AppColors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: AppTextStyles.titleSmall.copyWith(
                    color: AppColors.white,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          width: wide ? 460 : null,
          margin: wide ? null : const EdgeInsets.fromLTRB(14, 0, 14, 14),
          elevation: 2,
          duration: duration,
        ),
      );
  }
}
