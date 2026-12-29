import 'country.dart';
import '../utils/french_text.dart';

/// Cultures et variétés proposées à la saisie d'une parcelle.
///
/// Les noms sont enregistrés tels quels, parfois sans accents : ils servent à
/// retrouver les références de culture. [labelOf] donne le nom à afficher.
class CropCatalog {
  CropCatalog._();

  /// Cultures courantes du pays, par famille.
  static Map<String, Map<String, List<String>>> get families =>
      Country.current == Country.france ? _french : _moroccan;

  static const _moroccan = <String, Map<String, List<String>>>{
    'Légumes': {
      'Artichaut': ['Violet de Provence', 'Blanc', 'Local'],
      'Aubergine': ['Black beauty', 'Longue violette', 'Beldi'],
      'Betterave rouge': ['Detroit', 'Crapaudine', 'Local'],
      'Brocoli': ['Calabrese', 'Marathon', 'Hybride'],
      'Carotte': ['Nantaise', 'Touchon', 'Kuroda'],
      'Chou': ['Cabus', 'Rouge', 'Milan'],
      'Chou-fleur': ['Snowball', 'Flora blanca', 'Hybride'],
      'Concombre': ['Marketmore', 'Long vert', 'Hybride'],
      'Courgette': ['Verte maraichere', 'Ronde de Nice', 'Hybride'],
      'Fraise': ['Festival', 'Fortuna', 'San Andreas'],
      'Laitue': ['Batavia', 'Romaine', 'Iceberg'],
      'Melon': ['Ananas', 'Galia', 'Cantaloup'],
      'Navet': ['Blanc globe', 'Violet', 'Local'],
      'Oignon': ['Rouge des doukkala', 'Jaune espagnol', 'Blanc local'],
      'Pasteque': ['Sugar baby', 'Crimson sweet', 'Charleston gray'],
      'Piment': ['Fort', 'Doux', 'Beldi'],
      'Poivron': ['California wonder', 'Lamuyo', 'Marconi'],
      'Pomme de terre': ['Spunta', 'Desiree', 'Kondor'],
      'Tomate': ['Roma VF', 'Marmande', 'Saint Pierre'],
    },
    'Céréales': {
      'Ble dur': ['Karim', 'Marzak', 'Tomouh', 'Yasmine'],
      'Ble tendre': ['Amal', 'Arrehane', 'Kanz', 'Massira'],
      'Mais': ['Hybride precoce', 'Hybride tardif', 'Local'],
      'Orge': ['Taffa', 'Amira', 'Massine', 'Local'],
      'Riz': ['Ariete', 'Elio', 'Local'],
      'Sorgho': ['Grain', 'Fourrager', 'Local'],
    },
    'Légumineuses et fourrage': {
      'Feve': ['Aguadulce', 'Luz de Otono', 'Local'],
      'Haricot': ['Nain', 'Grimpant', 'Local'],
      'Lentille': ['Bakria', 'Hamria', 'Local'],
      'Luzerne': ['Moapa', 'Siriver', 'Local'],
      'Petit pois': ['Douce Provence', 'Merveille de Kelvedon', 'Local'],
      'Pois chiche': ['Farihane', 'Zahour', 'Local'],
    },
    'Cultures industrielles': {
      'Arachide': ['Virginia', 'Spanish', 'Local'],
      'Betterave sucriere': ['Monogerm', 'Polygerme', 'Hybride'],
      'Canne à sucre': ['CP', 'Local', 'Industrielle'],
      'Colza': ['Canola', 'Hybride', 'Local'],
      'Tournesol': ['Oleique', 'Classique', 'Hybride'],
    },
    'Arbres et vigne': {
      'Abricotier': ['Canino', 'Bulida', 'Local'],
      'Amandier': ['Marcona', 'Ferragnes', 'Fournat de Brezenaud'],
      'Arganier': ['Local', 'Sélection améliorée'],
      'Avocatier': ['Hass', 'Fuerte', 'Bacon'],
      'Citronnier': ['Eureka', 'Lisbon', 'Beldi'],
      'Dattier': ['Mejhoul', 'Boufeggous', 'Bouskri'],
      'Figuier': ['Bakor', 'Kadota', 'Local'],
      'Grenadier': ['Wonderful', 'Sefri', 'Local'],
      'Mandarinier': ['Nadorcott', 'Clementine', 'Afourer'],
      'Olivier': ['Picholine marocaine', 'Arbequina', 'Dahbia'],
      'Oranger': ['Navel', 'Valencia late', 'Salustiana'],
      'Pecher': ['Redhaven', 'Springcrest', 'Local'],
      'Poirier': ['William', 'Coscia', 'Conference'],
      'Pommier': ['Golden delicious', 'Gala', 'Anna'],
      'Prunier': ['Santa rosa', 'Stanley', 'Local'],
      'Vigne': ['Sultanine', 'Muscat', 'Dattier de Beyrouth'],
    },
    'Plantes aromatiques': {
      'Basilic': ['Grand vert', 'Citron', 'Pourpre'],
      'Coriandre': ['Beldi', 'Maraichere', 'Local'],
      'Cumin': ['Beldi', 'Industriel', 'Local'],
      'Menthe': ['Nanah', 'Poivree', 'Verte'],
      'Persil': ['Plat', 'Frise', 'Beldi'],
    },
  };

  static const _french = <String, Map<String, List<String>>>{
    'Céréales': {
      'Ble tendre': ['Chevignon', 'LG Absalon', 'KWS Extase'],
      'Ble dur': ['Anvergur', 'RGT Voilur', 'Karur'],
      'Orge': ['KWS Faro', 'Étincel', 'RGT Planet'],
      'Mais': ['Grain', 'Ensilage', 'Doux'],
      'Avoine': ['Hiver', 'Printemps'],
      'Riz': ['Ariete', 'Selenio', 'Gageron'],
      'Seigle': ['Grain', 'Fourrager'],
      'Sorgho': ['Grain', 'Fourrager'],
      'Triticale': ['Grain', 'Fourrager'],
    },
    'Oléagineux et protéagineux': {
      'Colza': ['Hiver', 'Printemps', 'Hybride'],
      'Féverole': ['Hiver', 'Printemps'],
      'Lentille': ['Verte', 'Blonde', 'Béluga'],
      'Lin': ['Oléagineux', 'Textile'],
      'Pois chiche': ['Twist', 'Elvar', 'Flamenco'],
      'Pois protéagineux': ['Hiver', 'Printemps'],
      'Soja': ['Précoce', 'Tardif'],
      'Tournesol': ['Oleique', 'Linoléique'],
    },
    'Légumes': {
      'Ail': ['Blanc de Lomagne', 'Rose de Lautrec', 'Violet de Cadours'],
      'Artichaut': ['Camus de Bretagne', 'Violet de Provence'],
      'Asperge': ['Blanche', 'Verte'],
      'Aubergine': ['Black beauty', 'Longue violette', 'Barbentane'],
      'Betterave rouge': ['Detroit', 'Crapaudine', 'Chioggia'],
      'Brocoli': ['Calabrese', 'Marathon', 'Hybride'],
      'Carotte': ['Nantaise', 'Colmar', 'Touchon'],
      'Chou': ['Cabus', 'Rouge', 'Milan'],
      'Chou-fleur': ['Automne', 'Hiver', 'Hybride'],
      'Concombre': ['Marketmore', 'Long vert', 'Hybride'],
      'Courge': ['Butternut', 'Potimarron', 'Potiron'],
      'Courgette': ['Verte maraichere', 'Ronde de Nice', 'Jaune'],
      'Endive': ['Précoce', 'Tardive'],
      'Épinard': ['Géant d’hiver', 'Matador'],
      'Fraise': ['Gariguette', 'Charlotte', 'Mara des bois'],
      'Haricot': ['Vert', 'Coco de Paimpol', 'Tarbais'],
      'Laitue': ['Batavia', 'Romaine', 'Feuille de chêne'],
      'Melon': ['Charentais', 'Canari', 'Galia'],
      'Navet': ['Blanc globe', 'Boule d’or', 'Violet'],
      'Oignon': [
        'Jaune paille des vertus',
        'Rosé de Roscoff',
        'Rouge de Florence',
      ],
      'Petit pois': ['Douce Provence', 'Merveille de Kelvedon'],
      'Poireau': ['Bleu de Solaise', 'Carentan', 'Hybride'],
      'Poivron': ['California wonder', 'Lamuyo', 'Corno di toro'],
      'Pomme de terre': ['Charlotte', 'Agata', 'Bintje'],
      'Radis': ['Rose', 'Noir'],
      'Tomate': ['Cœur de bœuf', 'Marmande', 'Saint Pierre'],
    },
    'Arbres et vigne': {
      'Vigne': ['Merlot', 'Grenache', 'Syrah', 'Chardonnay'],
      'Abricotier': ['Bergeron', 'Orangered', 'Polonais'],
      'Amandier': ['Ferragnes', 'Ferraduel', 'Lauranne'],
      'Cerisier': ['Burlat', 'Summit', 'Napoléon'],
      'Châtaignier': ['Marigoule', 'Bouche de Bétizac'],
      'Figuier': ['Violette de Solliès', 'Goutte d’or'],
      'Kiwi': ['Hayward', 'Jaune'],
      'Mandarinier': ['Clementine', 'Satsuma'],
      'Noyer': ['Franquette', 'Lara', 'Fernor'],
      'Olivier': ['Aglandau', 'Picholine', 'Tanche'],
      'Pecher': ['Redhaven', 'Sanguine', 'Nectarine'],
      'Poirier': ['William', 'Conference', 'Comice'],
      'Pommier': ['Golden delicious', 'Gala', 'Reine des reinettes'],
      'Prunier': ['Ente', 'Reine-claude', 'Mirabelle'],
    },
    'Fourrages': {
      'Luzerne': ['Flamande', 'Provence'],
      'Prairie': ['Permanente', 'Temporaire'],
      'Trèfle': ['Violet', 'Blanc'],
    },
    'Cultures industrielles': {
      'Betterave sucriere': ['Monogerm', 'Hybride'],
      'Chanvre': ['Futura', 'Fédora'],
      'Houblon': ['Strisselspalt', 'Cascade'],
    },
    'Plantes aromatiques': {
      'Basilic': ['Grand vert', 'Genovese', 'Pourpre'],
      'Lavande': ['Fine', 'Lavandin'],
      'Menthe': ['Poivree', 'Verte'],
      'Persil': ['Plat', 'Frise'],
      'Thym': ['Provence', 'Citron'],
    },
  };

  static Map<String, String> get soils => Country.current == Country.france
      ? const {
          'Argileux': 'Argileux',
          'Argilo-calcaire': 'Argilo-calcaire',
          'Limoneux': 'Limoneux',
          'Limono-argileux': 'Limono-argileux',
          'Sableux': 'Sableux',
          'Humifère': 'Humifère',
        }
      : const {
          'Hamri': 'Hamri (rouge)',
          'Tirs': 'Tirs (noir)',
          'Rmel': 'Rmel (sableux)',
          'Argileux': 'Argileux',
          'Limono-argileux': 'Limono-argileux',
        };

  static Map<String, String> get irrigations => {
    'Goutte-à-goutte': 'Goutte-à-goutte',
    'Aspersion': 'Aspersion',
    'Gravitaire': 'Gravitaire',
    'Pivot': 'Pivot',
    'Manuelle': 'Manuelle',
    'Bour': Country.current == Country.france
        ? 'Sans irrigation'
        : 'Bour, sans irrigation',
  };

  static List<String> get previousCrops => [
    'Cereales',
    if (Country.current == Country.france) ...['Mais', 'Colza', 'Tournesol'],
    'Legumineuses',
    'Pomme de terre',
    'Tomate / poivron / aubergine',
    'Oignon / ail',
    'Carotte',
    'Betterave',
    'Luzerne',
    'Jachere',
    'Autre',
    'Je ne sais pas',
  ];

  static const _labels = <String, String>{
    'Ble dur': 'Blé dur',
    'Ble tendre': 'Blé tendre',
    'Mais': 'Maïs',
    'Pecher': 'Pêcher',
    'Conference': 'Conférence',
    'Fournat de Brezenaud': 'Fournat de Brézenaud',
    'Frise': 'Frisé',
    'Luz de Otono': 'Luz de Otoño',
    'Poivree': 'Poivrée',
    'Rouge des doukkala': 'Rouge des Doukkala',
  };

  /// Nom à afficher d'une culture, d'une variété ou d'un choix.
  static String labelOf(String value) => _labels[value] ?? withAccents(value);

  static List<String> varietiesOf(String? crop) {
    for (final family in families.values) {
      if (family[crop] case final varieties?) return varieties;
    }
    return const [];
  }

  /// Nom enregistré d'une culture écrite à la main : « blé dur » retrouve
  /// « Ble dur ». Un nom inconnu est gardé, avec sa majuscule.
  static String storedNameOf(String typed) {
    final text = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
    final key = searchKey(text);
    for (final family in [..._moroccan.values, ..._french.values]) {
      for (final crop in family.keys) {
        if (searchKey(crop) == key) return crop;
      }
    }
    return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
  }

  /// Texte sans accents ni majuscules, pour chercher et comparer.
  static String searchKey(String text) {
    const from = 'àâäáãéèêëîïíôöóùûüúçñ';
    const to = 'aaaaaeeeeiiiooouuuucn';
    final buffer = StringBuffer();
    for (final letter in text.trim().toLowerCase().split('')) {
      final index = from.indexOf(letter);
      buffer.write(
        index >= 0
            ? to[index]
            : letter == 'œ'
            ? 'oe'
            : letter,
      );
    }
    return buffer.toString();
  }
}
