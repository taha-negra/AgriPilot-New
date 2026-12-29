import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Filtres d'une liste, sur une seule rangée qui défile si elle est trop longue.
class AgriFilterChips<T> extends StatelessWidget {
  const AgriFilterChips({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelect,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      // Sur téléphone, la rangée va jusqu'au bord de l'écran.
      clipBehavior: AppSpacing.isPhone(context) ? Clip.none : Clip.hardEdge,
      child: Row(
        children: [
          for (final (index, value) in values.indexed) ...[
            if (index > 0) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(labelOf(value)),
              showCheckmark: false,
              selected: value == selected,
              onSelected: (_) => onSelect(value),
            ),
          ],
        ],
      ),
    );
  }
}
