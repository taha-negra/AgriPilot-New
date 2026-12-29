/// Mots enregistrés sans accents dans la base ou renvoyés ainsi par le serveur.
const _accentedWords = <String, String>{
  'agroeconomiste': 'agroéconomiste',
  'amines': 'aminés',
  'azotes': 'azotés',
  'cereales': 'céréales',
  'certifiee': 'certifiée',
  'chelate': 'chélate',
  'clementine': 'clémentine',
  'cloture': 'clôture',
  'cloturee': 'clôturée',
  'composes': 'composés',
  'composte': 'composté',
  'compostees': 'compostées',
  'controle': 'contrôle',
  'desherbage': 'désherbage',
  'desiree': 'désirée',
  'donnees': 'données',
  'elements': 'éléments',
  'enregistrees': 'enregistrées',
  'equipement': 'équipement',
  'equipements': 'équipements',
  'ethanolamine': 'éthanolamine',
  'evoluer': 'évoluer',
  'feve': 'fève',
  'general': 'général',
  'granule': 'granulé',
  'granules': 'granulés',
  'ingenieur': 'ingénieur',
  'ingenieurs': 'ingénieurs',
  'integree': 'intégrée',
  'jachere': 'jachère',
  'legumineuses': 'légumineuses',
  'leonardite': 'léonardite',
  'magnesium': 'magnésium',
  'manganese': 'manganèse',
  'manoeuvre': 'manœuvre',
  'maraichage': 'maraîchage',
  'maraichere': 'maraîchère',
  'materiel': 'matériel',
  'matiere': 'matière',
  'mecanique': 'mécanique',
  'mecanisation': 'mécanisation',
  'mecanisee': 'mécanisée',
  'melanges': 'mélanges',
  'mineral': 'minéral',
  'mineraux': 'minéraux',
  'oleique': 'oléique',
  'operation': 'opération',
  'operations': 'opérations',
  'parametres': 'paramètres',
  'pasteque': 'pastèque',
  'pepinieres': 'pépinières',
  'phosphatee': 'phosphatée',
  'precision': 'précision',
  'precoce': 'précoce',
  'preparation': 'préparation',
  'pulverisateur': 'pulvérisateur',
  'qualifies': 'qualifiés',
  'qualite': 'qualité',
  'recolte': 'récolte',
  'refusee': 'refusée',
  'reponse': 'réponse',
  'requete': 'requête',
  'resultats': 'résultats',
  'specialisee': 'spécialisée',
  'sucriere': 'sucrière',
  'uree': 'urée',
  'variete': 'variété',
  'vegetale': 'végétale',
  'verifiez': 'vérifiez',
};

final _straightApostrophe = RegExp(r"(?<=[A-Za-zÀ-ÿ])'(?=[A-Za-zÀ-ÿœŒ])");

/// Rend ses accents et ses apostrophes à un texte affiché, sans toucher à la
/// valeur enregistrée.
///
/// « Ouvrier recolte mecanisee » devient « Ouvrier récolte mécanisée ».
String withAccents(String text) {
  return text
      .replaceAllMapped(RegExp(r'[A-Za-z]+'), (match) {
        final word = match[0]!;
        final accented = _accentedWords[word.toLowerCase()];
        if (accented == null) return word;
        final isCapitalized = word[0] != word[0].toLowerCase();
        return isCapitalized
            ? accented[0].toUpperCase() + accented.substring(1)
            : accented;
      })
      .replaceAll('Engrais phosphates', 'Engrais phosphatés')
      .replaceAll(_straightApostrophe, '’')
      .replaceAll(' · ', ', ')
      .replaceAll('goutte-a-goutte', 'goutte-à-goutte');
}

/// Met à la française les mesures d'une phrase venue du serveur.
///
/// « Vent maximal: 12.5 km/h. » devient « Vent maximal : 12,5 km/h. ».
String withFrenchNumbers(String text) {
  return text
      .replaceAllMapped(
        RegExp(r'(\d)\.(\d)'),
        (match) => '${match[1]},${match[2]}',
      )
      .replaceAllMapped(RegExp(r'(\S): '), (match) => '${match[1]}\u00A0: ');
}

/// Nom d'une parcelle là où la place manque, sur une carte ou un graphique :
/// « Parcelle du Grand Chemin » devient « Grand Chemin ».
String shortParcelName(String name) {
  final short = name.trim().replaceFirst(
    RegExp(
      r"^(parcelle|champ|bloc|lot)\s+(du\s+|de\s+la\s+|de\s+l['’]\s*|des\s+|de\s+|d['’]\s*)?",
      caseSensitive: false,
    ),
    '',
  );
  // « Parcelle 1 » garde son nom entier : « 1 » ne dirait rien.
  return short.length < 3 ? name.trim() : short;
}
