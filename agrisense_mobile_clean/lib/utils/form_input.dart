/// Lit un nombre tapé, avec une virgule ou un point.
double? parseNumber(String text) =>
    double.tryParse(text.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.'));

/// Écrit un nombre dans un champ, prêt à être corrigé : « 1200,5 ».
String numberInput(double? value) {
  if (value == null || !value.isFinite) return '';
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst('.', ',');
}

/// Texte saisi, ou rien si le champ est vide.
String? typedText(String text) {
  final clean = text.trim();
  return clean.isEmpty ? null : clean;
}

/// Date attendue par le serveur : « 2026-03-12 ».
String? apiDate(DateTime? date) => date == null
    ? null
    : '${date.year}-${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

String? checkRequired(String? text) =>
    (text ?? '').trim().isEmpty ? 'À remplir' : null;

/// Quantité, durée ou surface : toujours plus que zéro.
String? checkPositive(String? text) {
  if ((text ?? '').trim().isEmpty) return 'À remplir';
  final number = parseNumber(text!);
  if (number == null) return 'Écrivez un nombre, par exemple 12,5';
  return number > 0 ? null : 'Indiquez un nombre supérieur à 0';
}

/// Montant : zéro est accepté.
String? checkAmount(String? text) {
  if ((text ?? '').trim().isEmpty) return 'À remplir';
  return checkOptionalNumber(text);
}

/// Nombre facultatif : vide, ou un nombre qui n'est pas négatif.
String? checkOptionalNumber(String? text) {
  if ((text ?? '').trim().isEmpty) return null;
  final number = parseNumber(text!);
  if (number == null) return 'Écrivez un nombre, par exemple 12,5';
  return number >= 0 ? null : 'Le nombre ne peut pas être négatif';
}
