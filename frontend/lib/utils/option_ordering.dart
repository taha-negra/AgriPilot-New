/// Helpers d'ordre d'affichage pour les listes de choix.
///
/// Regle UX ENA-AgriPilot : les options "Autre", "Autres", "Autre unite",
/// "Autre materiel", etc. doivent toujours rester en bas de liste.
bool isOtherChoiceLabel(String? label) {
  final normalized = _normalizeChoice(label);
  if (normalized.isEmpty) return false;
  return normalized == 'autre' ||
      normalized == 'autres' ||
      normalized.startsWith('autre ') ||
      normalized.startsWith('autres ');
}

List<T> withOtherChoicesLast<T>(
  Iterable<T> items, {
  required String Function(T item) labelOf,
}) {
  final regular = <T>[];
  final others = <T>[];
  for (final item in items) {
    if (isOtherChoiceLabel(labelOf(item))) {
      others.add(item);
    } else {
      regular.add(item);
    }
  }
  return [...regular, ...others];
}

List<MapEntry<K, V>> mapEntriesWithOtherChoicesLast<K, V>(
  Map<K, V> items, {
  String Function(K key, V value)? labelOf,
}) {
  return withOtherChoicesLast<MapEntry<K, V>>(
    items.entries,
    labelOf: (entry) =>
        labelOf?.call(entry.key, entry.value) ?? entry.value.toString(),
  );
}

String _normalizeChoice(String? value) {
  return (value ?? '')
      .trim()
      .toLowerCase()
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('ë', 'e')
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll('î', 'i')
      .replaceAll('ï', 'i')
      .replaceAll('ô', 'o')
      .replaceAll('ù', 'u')
      .replaceAll('û', 'u')
      .replaceAll('ç', 'c')
      .replaceAll('œ', 'oe');
}
