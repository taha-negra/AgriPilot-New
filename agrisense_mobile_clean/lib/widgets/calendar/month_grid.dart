import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../utils/format_helpers.dart';

/// Mois affiché, entre ses flèches « précédent » et « suivant ».
class MonthHeader extends StatelessWidget {
  const MonthHeader({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrevious,
            tooltip: 'Mois précédent',
            color: AppColors.primaryDark,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(
              monthLabel(month),
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineSmall,
            ),
          ),
          IconButton(
            onPressed: onNext,
            tooltip: 'Mois suivant',
            color: AppColors.primaryDark,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

/// Jours du mois ; un jour occupé porte un trait de couleur par élément.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.marks,
    required this.itemName,
    required this.selectedDay,
    required this.today,
    required this.onSelect,
  });

  final DateTime month;

  /// Couleurs des éléments de chaque jour occupé.
  final Map<int, List<Color>> marks;

  /// Nom féminin d'un élément, lu à voix haute : « opération », « tâche ».
  final String itemName;
  final int selectedDay;
  final DateTime today;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final leading = DateTime(month.year, month.month).weekday - 1;
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      child: Column(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (final day in weekdayNames)
                  Expanded(
                    child: Text(
                      day.substring(0, 3),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.labelMedium,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leading + days,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: 50,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemBuilder: (context, index) {
              final day = index - leading + 1;
              if (day < 1) return const SizedBox.shrink();
              final date = DateTime(month.year, month.month, day);
              return _DayCell(
                date: date,
                marks: marks[day] ?? const [],
                itemName: itemName,
                isSelected: day == selectedDay,
                isToday: DateUtils.isSameDay(date, today),
                onTap: () => onSelect(day),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.marks,
    required this.itemName,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  /// Au-delà, les traits ne tiennent plus dans une case de téléphone.
  static const _maxMarks = 3;

  final DateTime date;
  final List<Color> marks;
  final String itemName;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isBusy = marks.isNotEmpty;
    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      onTap: onTap,
      label: [
        dayLabel(date),
        if (isToday) 'aujourd’hui',
        isBusy ? countLabel(marks.length, itemName) : 'aucune $itemName',
      ].join(', '),
      child: Material(
        color: isSelected
            ? AppColors.primaryDark
            : isBusy
            ? AppColors.primaryLight
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: isToday
              ? const BorderSide(color: AppColors.primary, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${date.day}',
                style: AppTextStyles.figure.copyWith(
                  fontSize: 15,
                  fontWeight: isBusy || isSelected
                      ? FontWeight.w600
                      : FontWeight.w500,
                  color: isSelected
                      ? AppColors.white
                      : isBusy
                      ? AppColors.text
                      : AppColors.muted,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final color in marks.take(_maxMarks))
                      Container(
                        width: 10,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: isSelected ? _onDark(color) : color,
                          borderRadius: BorderRadius.circular(1.5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Le jour choisi est sur fond sombre : une couleur foncée y est éclaircie.
  static Color _onDark(Color color) => color.computeLuminance() < 0.2
      ? Color.lerp(color, AppColors.white, 0.55)!
      : color;
}

/// Sens des traits du calendrier : couleur, puis nom.
class MonthLegend extends StatelessWidget {
  const MonthLegend({super.key, required this.entries});

  final Map<String, Color> entries;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Wrap(
        spacing: 18,
        runSpacing: 6,
        children: [
          for (final MapEntry(key: label, value: color) in entries.entries)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 12,
                  height: 6,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
                const SizedBox(width: 7),
                Text(label, style: AppTextStyles.labelLarge),
              ],
            ),
        ],
      ),
    );
  }
}
