import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';
import 'agri_panel.dart';
import 'agri_sheet.dart';

/// Une réponse proposée par [askChoice].
class AgriAnswer<T> {
  const AgriAnswer(this.value, this.title, {this.detail, required this.icon});

  final T value;
  final String title;
  final String? detail;
  final IconData icon;
}

/// Pose une question dont chaque réponse a besoin d'être expliquée. Renvoie
/// `null` si la personne ferme la fenêtre.
Future<T?> askChoice<T>(
  BuildContext context, {
  required String title,
  String? message,
  List<Widget> details = const [],
  required List<AgriAnswer<T>> answers,
}) {
  return showAgriSheet<T>(
    context,
    builder: (sheetContext) => AgriSheet(
      title: title,
      children: [
        if (message != null) Text(message, style: AppTextStyles.bodyMedium),
        ...details,
        AgriPanel(
          children: [
            for (final answer in answers)
              AgriMenuRow(
                icon: answer.icon,
                title: answer.title,
                subtitle: answer.detail,
                onTap: () => Navigator.of(sheetContext).pop(answer.value),
              ),
          ],
        ),
      ],
    ),
  );
}
