import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

enum AgriNoticeTone { info, success, warning, error }

/// Message posé dans une page ou une fenêtre : un conseil, une alerte, une
/// erreur. Le même partout, seule la couleur dit l'importance.
class AgriNotice extends StatelessWidget {
  const AgriNotice(
    this.text, {
    super.key,
    this.title,
    this.tone = AgriNoticeTone.info,
    this.action,
  }) : points = const [];

  /// Plusieurs messages, un par ligne.
  const AgriNotice.points(
    this.points, {
    super.key,
    this.title,
    this.tone = AgriNoticeTone.info,
    this.action,
  }) : text = '';

  final String? title;
  final String text;
  final List<String> points;
  final AgriNoticeTone tone;

  /// Bouton placé sous le texte.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.bodyMedium.copyWith(
      color: AppColors.text,
      height: 1.4,
    );
    final (icon, color, background) = switch (tone) {
      AgriNoticeTone.info => (
        Icons.info_outline,
        AppColors.primary,
        AppColors.primaryLight,
      ),
      AgriNoticeTone.success => (
        Icons.check_circle_outline,
        AppColors.primary,
        AppColors.primaryLight,
      ),
      AgriNoticeTone.warning => (
        Icons.warning_amber_rounded,
        AppColors.warning,
        AppColors.warningLight,
      ),
      AgriNoticeTone.error => (
        Icons.error_outline,
        AppColors.error,
        AppColors.errorLight,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                if (title != null)
                  Text(title!, style: AppTextStyles.titleMedium),
                if (text.isNotEmpty) Text(text, style: style),
                for (final point in points)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(child: Text('•  ', style: style)),
                      Expanded(child: Text(point, style: style)),
                    ],
                  ),
                ?action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
