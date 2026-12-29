import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Choix compact dans une liste courte : une campagne, un ordre de tri.
class AgriChoiceButton<T> extends StatelessWidget {
  const AgriChoiceButton({
    super.key,
    required this.tooltip,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onChanged,
    this.icon,
  });

  final String tooltip;
  final T value;
  final List<T> values;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      initialValue: value,
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final choice in values)
          PopupMenuItem(value: choice, child: Text(labelOf(choice))),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.only(left: 12, right: 8),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
          border: Border.all(color: AppColors.fieldBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                labelOf(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelLarge.copyWith(color: AppColors.text),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.expand_more,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
