enum SensorPeriod {
  lastHour,
  last24h,
  last7Days,
  last30Days,
  currentWeek,
  currentMonth,
  custom,
}

class SensorDateRange {
  const SensorDateRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  int get days => end.difference(start).inDays;
}

SensorDateRange getDateRange(
  SensorPeriod period, {
  DateTime? customStart,
  DateTime? customEnd,
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final end = customEnd ?? reference;

  DateTime start;
  switch (period) {
    case SensorPeriod.lastHour:
      start = end.subtract(const Duration(hours: 1));
      break;
    case SensorPeriod.last24h:
      start = end.subtract(const Duration(hours: 24));
      break;
    case SensorPeriod.last7Days:
      start = end.subtract(const Duration(days: 7));
      break;
    case SensorPeriod.last30Days:
      start = end.subtract(const Duration(days: 30));
      break;
    case SensorPeriod.currentWeek:
      final weekStart = DateTime(
        reference.year,
        reference.month,
        reference.day,
      ).subtract(Duration(days: reference.weekday - 1));
      start = weekStart;
      break;
    case SensorPeriod.currentMonth:
      start = DateTime(reference.year, reference.month);
      break;
    case SensorPeriod.custom:
      if (customStart == null || customEnd == null) {
        throw ArgumentError('La plage personnalisee est incomplete.');
      }
      start = customStart;
      break;
  }

  if (start.isAfter(end)) {
    throw ArgumentError('La date de debut doit etre avant la date de fin.');
  }
  if (end.difference(start).inHours > 90 * 24) {
    throw ArgumentError('La plage ne doit pas depasser 90 jours.');
  }
  return SensorDateRange(start: start, end: end);
}

String sensorPeriodLabel(SensorPeriod period) {
  switch (period) {
    case SensorPeriod.lastHour:
      return 'Derniere heure';
    case SensorPeriod.last24h:
      return '24 heures';
    case SensorPeriod.last7Days:
      return '7 jours';
    case SensorPeriod.last30Days:
      return '30 jours';
    case SensorPeriod.currentWeek:
      return 'Semaine';
    case SensorPeriod.currentMonth:
      return 'Mois';
    case SensorPeriod.custom:
      return 'Personnalise';
  }
}
