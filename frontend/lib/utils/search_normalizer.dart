String normalizeSearchText(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[\u00e0\u00e1\u00e2\u00e3\u00e4\u00e5]'), 'a')
      .replaceAll(RegExp(r'[\u00e7]'), 'c')
      .replaceAll(RegExp(r'[\u00e8\u00e9\u00ea\u00eb]'), 'e')
      .replaceAll(RegExp(r'[\u00ec\u00ed\u00ee\u00ef]'), 'i')
      .replaceAll(RegExp(r'[\u00f1]'), 'n')
      .replaceAll(RegExp(r'[\u00f2\u00f3\u00f4\u00f5\u00f6]'), 'o')
      .replaceAll(RegExp(r'[\u00f9\u00fa\u00fb\u00fc]'), 'u')
      .replaceAll(RegExp(r'[\u00fd\u00ff]'), 'y')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

bool normalizedSearchContains(String text, String query) {
  final normalizedQuery = normalizeSearchText(query);
  if (normalizedQuery.isEmpty) return true;
  return normalizeSearchText(text).contains(normalizedQuery);
}
