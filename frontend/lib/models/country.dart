import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:latlong2/latlong.dart';

/// Pays de l'exploitation, enregistré à l'inscription. Il décide de tout ce qui
/// change d'un pays à l'autre : monnaie, téléphone, organisme social, cultures
/// proposées, départ de la carte.
enum Country {
  morocco(
    code: 'MA',
    label: 'Maroc',
    farmExample: 'Domaine Aït Baha',
    currency: 'MAD',
    dialCode: '+212',
    socialBody: 'CNSS',
    workerIdLabel: 'CIN',
    monthlyHours: 208,
    center: LatLng(31.8, -6.6),
    zoom: 5.6,
  ),
  france(
    code: 'FR',
    label: 'France',
    farmExample: 'Ferme des Tilleuls',
    currency: '€',
    dialCode: '+33',
    socialBody: 'MSA',
    workerIdLabel: 'Matricule',
    monthlyHours: 151.67,
    center: LatLng(46.6, 2.5),
    zoom: 5.4,
  );

  const Country({
    required this.code,
    required this.label,
    required this.farmExample,
    required this.currency,
    required this.dialCode,
    required this.socialBody,
    required this.workerIdLabel,
    required this.monthlyHours,
    required this.center,
    required this.zoom,
  });

  /// Code enregistré avec le compte.
  final String code;
  final String label;
  final String farmExample;
  final String currency;
  final String dialCode;

  /// Organisme où l'on déclare un salarié agricole.
  final String socialBody;
  final String workerIdLabel;

  /// Heures d'un mois à temps plein, pour calculer un coût horaire.
  final double monthlyHours;

  /// Le pays entier, quand aucune position n'est encore connue.
  final LatLng center;
  final double zoom;

  String get phoneExample => '$dialCode 6 12 34 56 78';

  /// Pays du compte ouvert. `AuthState` le met à jour.
  static Country current = ofDevice();

  /// Pays ouverts à l'inscription. L'application s'adresse pour l'instant au
  /// Maroc. Ajouter [france] ici suffit à faire revenir le choix du pays : ses
  /// cultures et ses calendriers sont déjà prêts.
  static List<Country> offered = const [morocco];

  /// Avant l'inscription, la région du téléphone ou du navigateur, si son pays
  /// est ouvert.
  static Country ofDevice([Locale? device]) {
    final country = fromCode(
      (device ?? PlatformDispatcher.instance.locale).countryCode,
    );
    return offered.contains(country) ? country : offered.first;
  }

  /// Les comptes sans réponse datent d'avant ce choix : ils sont marocains.
  static Country fromCode(Object? code) =>
      '$code'.toUpperCase() == france.code ? france : morocco;
}
