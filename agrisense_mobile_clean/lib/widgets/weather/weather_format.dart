// Helpers de formatage utilises par les widgets meteo de l'application.
// Extrait de weather_screen.dart dans le cadre du Tier 2.3 (decoupage en sous-widgets).

String formatShortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

String formatDayName(DateTime date) {
  const days = [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];
  return days[date.weekday - 1];
}

String formatTemperatureRange(num? max, num? min) {
  final maxLabel = max == null ? '--°' : '${max.round()}°';
  final minLabel = min == null ? '--°' : '${min.round()}°';
  return '$maxLabel  $minLabel';
}
