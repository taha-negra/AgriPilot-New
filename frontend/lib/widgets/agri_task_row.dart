import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'task_status.dart';
import 'agri_row_menu.dart';

/// Opération à faire : ce qu'il faut faire, où et quand.
///
/// Une seule action est visible, « Marquer terminée ». Les autres sont dans le
/// menu de la ligne.
class AgriTaskRow extends StatelessWidget {
  const AgriTaskRow({
    super.key,
    required this.leading,
    required this.title,
    required this.when,
    this.status,
    this.place,
    this.note,
    this.onOpen,
    this.onComplete,
    this.onModify,
    this.onCancel,
  });

  final Widget leading;
  final String title;

  /// Date ou période prévue.
  final String when;

  /// Absent quand toute la liste a le même.
  final TaskStatus? status;

  /// Parcelle, quand la liste en mélange plusieurs.
  final String? place;

  /// Remarque affichée sous la ligne, par exemple une période dépassée.
  final String? note;

  final VoidCallback? onOpen;
  final VoidCallback? onComplete;
  final VoidCallback? onModify;
  final VoidCallback? onCancel;

  static const _labelledFrom = 560.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final labelled = constraints.maxWidth >= _labelledFrom;
        final status = this.status;
        return InkWell(
          onTap: onOpen,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              AppSpacing.isPhone(context) ? 4 : 8,
              12,
            ),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: _Description(task: this, inline: labelled),
                ),
                const SizedBox(width: 8),
                if (labelled && status != null) ...[
                  TaskStatusBadge(status),
                  const SizedBox(width: 12),
                ],
                AgriTaskActions(
                  labelled: labelled,
                  onComplete: onComplete,
                  onModify: onModify,
                  onCancel: onCancel,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Description extends StatelessWidget {
  const _Description({required this.task, required this.inline});

  final AgriTaskRow task;

  /// Le statut est affiché plus loin sur la ligne.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final place = task.place;
    final status = task.status;
    if (AppSpacing.isPhone(context)) return _onPhone(place, status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(task.title, style: AppTextStyles.titleSmall),
        const SizedBox(height: 2),
        Text([?place, task.when].join(', '), style: AppTextStyles.bodySmall),
        if (task.note != null) ...[
          const SizedBox(height: 2),
          Text(
            task.note!,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.warning),
          ),
        ],
        if (!inline && status != null) ...[
          const SizedBox(height: 6),
          TaskStatusBadge(status),
        ],
      ],
    );
  }

  /// La parcelle sur sa ligne, la date sur la suivante. Le statut ne s'ajoute
  /// que s'il dit plus que la date.
  Widget _onPhone(String? place, TaskStatus? status) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(task.title, style: AppTextStyles.titleSmall),
        if (place != null) Text(place, style: AppTextStyles.bodySmall),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${task.when[0].toUpperCase()}${task.when.substring(1)}',
              style: AppTextStyles.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (status != null && status != TaskStatus.upcoming)
              TaskStatusBadge(status),
          ],
        ),
        if (task.note != null)
          Text(
            task.note!,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.warning),
          ),
      ],
    );
  }
}

/// « Marquer terminée », et le reste derrière trois points.
class AgriTaskActions extends StatelessWidget {
  const AgriTaskActions({
    super.key,
    required this.labelled,
    this.onComplete,
    this.onModify,
    this.onCancel,
  });

  /// Le bouton porte son nom entier ; sinon, seulement « Fait ».
  final bool labelled;
  final VoidCallback? onComplete;
  final VoidCallback? onModify;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final others = [
      if (onModify != null) AgriRowAction('Modifier', onModify!),
      if (onCancel != null) AgriRowAction('Reporter ou retirer', onCancel!),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onComplete != null)
          Tooltip(
            message: labelled ? '' : 'Marquer terminée',
            child: OutlinedButton(
              onPressed: onComplete,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: EdgeInsets.symmetric(horizontal: labelled ? 14 : 12),
              ),
              child: Text(labelled ? 'Marquer terminée' : 'Fait'),
            ),
          ),
        if (others.isEmpty) const SizedBox(width: 8) else AgriRowMenu(others),
      ],
    );
  }
}
