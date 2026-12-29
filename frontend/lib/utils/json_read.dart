/// Lecture prudente des réponses du serveur, où un nombre arrive parfois en
/// texte et un champ vide parfois en « null ».
String? readText(Object? value) {
  final text = '${value ?? ''}'.trim();
  return text.isEmpty || text == 'null' ? null : text;
}

int? readInt(Object? value) => switch (value) {
  final num number => number.toInt(),
  _ => int.tryParse('$value'),
};

double? readDouble(Object? value) => switch (value) {
  final num number => number.toDouble(),
  _ => double.tryParse('$value'),
};

bool readBool(Object? value) =>
    value == true ||
    const ['true', '1', 'oui'].contains('$value'.toLowerCase());

DateTime? readDate(Object? value) => DateTime.tryParse(readText(value) ?? '');

/// Valeur au bout d'un chemin comme « parcelle.nom_parcelle ».
Object? readPath(Map<String, dynamic> data, String path) {
  Object? current = data;
  for (final part in path.split('.')) {
    current = current is Map ? current[part] : null;
  }
  return current;
}

/// Premier chemin renseigné, quand le serveur nomme un champ de plusieurs
/// façons.
String? firstText(Map<String, dynamic> data, List<String> paths) =>
    paths.map((path) => readText(readPath(data, path))).nonNulls.firstOrNull;

int? firstId(Map<String, dynamic> data, List<String> paths) => paths
    .map((path) => readInt(readPath(data, path)))
    .nonNulls
    .where((id) => id > 0)
    .firstOrNull;
