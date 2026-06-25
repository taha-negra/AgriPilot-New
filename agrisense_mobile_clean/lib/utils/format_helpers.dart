// Helpers de formatage utilises a travers l'application pour garantir une
// presentation uniforme des nombres, devises et dates. A reutiliser plutot
// que d'inliner des `toStringAsFixed(...)` partout.

/// Formate un nombre avec separateur de milliers " " (espace) et
/// `decimals` decimales. Retourne `--` pour les valeurs nulles.
///
/// Exemples :
///   formatNumber(1234.5)            -> "1 234,5"
///   formatNumber(1234.5, decimals: 2) -> "1 234,50"
///   formatNumber(null)              -> "--"
String formatNumber(num? value, {int decimals = 1}) {
  if (value == null) return '--';
  // Si la valeur est un entier propre et decimals=0, on retire les zeros inutiles
  final fixed = decimals < 0
      ? value.toString()
      : value.toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0];
  // Insere une espace tous les 3 chiffres en partant de la droite.
  final buffer = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0 && intPart[i] != '-') {
      buffer.write(' ');
    }
    buffer.write(intPart[i]);
  }
  if (parts.length > 1) {
    buffer.write(',');
    buffer.write(parts[1]);
  }
  return buffer.toString();
}

/// Formate un montant en MAD avec separateur " " et le suffixe " MAD".
///
/// Exemples :
///   formatCurrencyMad(1234.5)  -> "1 234,50 MAD"
///   formatCurrencyMad(null)    -> "--"
String formatCurrencyMad(num? value, {int decimals = 2}) {
  if (value == null) return '--';
  return '${formatNumber(value, decimals: decimals)} MAD';
}

/// Formate un cout horaire MAD/h.
///
/// Exemples :
///   formatCostPerHour(76.625) -> "76,63 MAD/h"
String formatCostPerHour(num? value, {int decimals = 2}) {
  if (value == null) return '--';
  return '${formatNumber(value, decimals: decimals)} MAD/h';
}

/// Formate une superficie en hectares.
///
/// Exemples :
///   formatHectares(2.12)  -> "2,12 ha"
///   formatHectares(null)  -> "--"
String formatHectares(num? value, {int decimals = 2}) {
  if (value == null) return '--';
  return '${formatNumber(value, decimals: decimals)} ha';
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
