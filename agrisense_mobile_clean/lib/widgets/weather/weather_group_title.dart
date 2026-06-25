import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'weather_format.dart';

/// Titre d'une section "jour de la semaine + date" dans les ecrans meteo.
/// Extrait de weather_screen.dart pour reutilisation.
class WeatherGroupTitle extends StatelessWidget {
  const WeatherGroupTitle({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Text(
        '${formatDayName(date)}  ${formatShortDate(date)}',
        style: const TextStyle(
          color: AppColors.text,
          fontSize: 16,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
