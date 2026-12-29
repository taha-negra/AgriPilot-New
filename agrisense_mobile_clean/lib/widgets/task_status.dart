import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'agri_status_badge.dart';

/// Avancement d'une opération, le même sur toutes les pages.
///
/// Il ne dépend que de la date prévue : une opération n'est jamais « en
/// retard » sur une page et « à venir » sur une autre.
enum TaskStatus {
  late('En retard', AgriBadgeTone.danger, AppColors.error),
  today('Aujourd’hui', AgriBadgeTone.primary, AppColors.primary),
  upcoming('À venir', AgriBadgeTone.neutral, AppColors.info),
  done('Terminée', AgriBadgeTone.success, AppColors.muted);

  const TaskStatus(this.label, this.tone, this.color);

  factory TaskStatus.of(DateTime? date, {bool isDone = false, DateTime? now}) {
    if (isDone) return done;
    if (date == null) return upcoming;
    final day = DateUtils.dateOnly(date);
    final today = DateUtils.dateOnly(now ?? DateTime.now());
    if (day.isBefore(today)) return late;
    return day.isAfter(today) ? upcoming : TaskStatus.today;
  }

  final String label;
  final AgriBadgeTone tone;

  /// Couleur du trait dans le calendrier.
  final Color color;
}

class TaskStatusBadge extends StatelessWidget {
  const TaskStatusBadge(this.status, {super.key});

  final TaskStatus status;

  @override
  Widget build(BuildContext context) =>
      AgriStatusBadge(label: status.label, tone: status.tone, compact: true);
}
