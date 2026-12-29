import '../models/country.dart';

// Helpers de formatage utilises a travers l'application pour garantir une
// presentation uniforme des nombres, devises et dates. A reutiliser plutot
// que d'inliner des `toStringAsFixed(...)` partout.

/// Monnaie du compte : « MAD » ou « € ».
String get moneySymbol => Country.current.currency;

/// Espace insécable : un nombre et son unité restent sur la même ligne.
const _space = '\u00a0';

/// Formate un nombre avec un espace entre les milliers et `decimals`
/// décimales. Retourne `--` pour les valeurs nulles.
///
/// Exemples :
///   formatNumber(1234.5)            -> "1 234,5"
///   formatNumber(1234.5, decimals: 2) -> "1 234,50"
///   formatNumber(-1234, decimals: 0)  -> "−1 234"
///   formatNumber(null)              -> "--"
String formatNumber(num? value, {int decimals = 1}) {
  if (value == null) return '--';
  // Si la valeur est un entier propre et decimals=0, on retire les zeros inutiles
  final fixed = decimals < 0
      ? value.toString()
      : value.toStringAsFixed(decimals);
  // Un vrai signe moins, et aucun devant un zéro arrondi.
  final isNegative = fixed.startsWith('-') && fixed.contains(RegExp('[1-9]'));
  final parts = fixed.replaceFirst('-', '').split('.');
  final intPart = parts[0];
  // Insere une espace tous les 3 chiffres en partant de la droite.
  final buffer = StringBuffer(isNegative ? '−' : '');
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) {
      buffer.write(_space);
    }
    buffer.write(intPart[i]);
  }
  if (parts.length > 1) {
    buffer.write(',');
    buffer.write(parts[1]);
  }
  return buffer.toString();
}

/// Formate un montant dans la monnaie du compte. Sans `decimals`, les centimes ne s'écrivent que
/// s'il y en a.
///
/// Exemples :
///   formatMoney(1234.5)  -> "1 234,50 MAD"
///   formatMoney(1234)    -> "1 234 MAD"
///   formatMoney(null)    -> "--"
String formatMoney(num? value, {int? decimals}) {
  if (value == null) return '--';
  final hasCents = (value * 100).round() % 100 != 0;
  final digits = decimals ?? (hasCents ? 2 : 0);
  return '${formatNumber(value, decimals: digits)}$_space$moneySymbol';
}

/// Formate un cout horaire dans la monnaie du compte.
///
/// Exemples :
///   formatCostPerHour(76.625) -> "76,63 MAD/h"
String formatCostPerHour(num? value, {int decimals = 2}) {
  if (value == null) return '--';
  return '${formatNumber(value, decimals: decimals)}$_space$moneySymbol/h';
}

/// Formate une superficie en hectares.
///
/// Exemples :
///   formatHectares(2.12)  -> "2,12 ha"
///   formatHectares(null)  -> "--"
String formatHectares(num? value, {int decimals = 2}) {
  if (value == null) return '--';
  return '${formatNumber(value, decimals: decimals)}${_space}ha';
}

/// Formate une date ISO (`YYYY-MM-DD` ou ISO complet) en `JJ/MM/AAAA`.
/// Retourne `--` si la chaine est nulle/vide. Si le format est inattendu,
/// retourne la chaine d'origine inchangee.
///
/// Exemples :
///   formatDateFr('2026-05-17')              -> "17/05/2026"
///   formatDateFr('2026-05-17T15:42:00.000Z') -> "17/05/2026"
///   formatDateFr(null)                       -> "--"
String formatDateFr(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '--';
  final source = iso.length >= 10 ? iso.substring(0, 10) : iso;
  final parts = source.split('-');
  if (parts.length == 3 &&
      parts[0].length == 4 &&
      parts[1].length == 2 &&
      parts[2].length == 2) {
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
  return iso;
}

/// Formate un `DateTime` en `JJ/MM/AAAA`.
String formatDateTimeFr(DateTime? date) {
  if (date == null) return '--';
  final dd = date.day.toString().padLeft(2, '0');
  final mm = date.month.toString().padLeft(2, '0');
  return '$dd/$mm/${date.year}';
}

/// Formate une quantité avec deux décimales au plus, sans zéro inutile.
///
/// Exemples :
///   formatQuantity(189.6) -> "189,6"
///   formatQuantity(250)   -> "250"
String formatQuantity(num? value) {
  if (value == null) return '--';
  final text = formatNumber(value, decimals: 2);
  return text.replaceFirst(RegExp(r',?0+$'), '', text.indexOf(','));
}

/// Accorde un nom avec un nombre : « 1 article », « 4 articles ».
String countLabel(int count, String one, [String? many]) {
  return '${formatNumber(count, decimals: 0)} ${count > 1 ? many ?? '${one}s' : one}';
}

const weekdayNames = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

const _monthNames = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

const _shortMonths = [
  'janv.',
  'févr.',
  'mars',
  'avril',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

/// Mois et année d'un titre : « Décembre 2026 ».
String monthLabel(DateTime date) {
  final month = _monthNames[date.month - 1];
  return '${month[0].toUpperCase()}${month.substring(1)} ${date.year}';
}

/// Jour d'un titre : « Mercredi 2 décembre », « Mardi 1er décembre ».
String dayLabel(DateTime date) {
  return '${weekdayNames[date.weekday - 1]} ${_dayAndMonth(date)}';
}

/// Date en toutes lettres : « 4 mai 2026 ».
String longDate(DateTime date) => '${_dayAndMonth(date)} ${date.year}';

/// Date dans un champ étroit : « 29 déc. 2026 ».
String shortDate(DateTime date) =>
    '${_dayNumber(date)}$_space${_shortMonths[date.month - 1]}$_space${date.year}';

/// Date d'une tâche. L'année n'est écrite que si elle peut prêter à confusion :
/// « 5 janvier » dans quelques jours, « 5 janvier 2028 » dans un an.
String taskDate(DateTime date, {DateTime? today}) {
  final gap = date.difference(today ?? DateTime.now()).inDays.abs();
  return gap < 180 ? _dayAndMonth(date) : longDate(date);
}

/// Période d'une phrase : « le 4 mai 2026 », « du 23 au 28 mai 2026 »,
/// « du 30 mars au 19 avril 2026 ».
String periodLabel(DateTime start, DateTime end) {
  if (start.year == end.year &&
      start.month == end.month &&
      start.day == end.day) {
    return 'le ${longDate(start)}';
  }
  final from = start.year != end.year
      ? longDate(start)
      : start.month != end.month
      ? _dayAndMonth(start)
      : _dayNumber(start);
  return 'du $from au ${longDate(end)}';
}

String _dayNumber(DateTime date) => date.day == 1 ? '1er' : '${date.day}';

String _dayAndMonth(DateTime date) =>
    '${_dayNumber(date)} ${_monthNames[date.month - 1]}';
