/// État du ciel d'après le code météo (norme WMO), le même mot sur toutes les
/// pages.
String skyLabel(int? code, {DateTime? dateTime, bool? isDay}) {
  final daylight = isDaylight(dateTime, isDay);
  return switch (code) {
    null => 'Ciel non renseigné',
    0 => daylight ? 'Ensoleillé' : 'Nuit claire',
    1 || 2 => daylight ? 'Peu nuageux' : 'Nuit peu nuageuse',
    45 || 48 => 'Brouillard',
    51 || 53 || 55 || 56 || 57 => 'Bruine',
    61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => 'Pluie',
    71 || 73 || 75 || 77 || 85 || 86 => 'Neige',
    95 || 96 || 99 => 'Orage',
    _ => 'Nuageux',
  };
}

/// Fait-il jour ? Sans la réponse de la météo, l'heure la remplace.
bool isDaylight(DateTime? dateTime, bool? known) {
  if (known != null) return known;
  final hour = dateTime?.toLocal().hour;
  return hour == null || (hour >= 6 && hour < 20);
}
