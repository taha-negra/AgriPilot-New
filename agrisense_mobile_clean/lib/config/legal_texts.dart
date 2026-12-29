import 'publisher.dart';

/// Une partie d'un texte légal : un titre, puis des paragraphes et des listes.
class LegalSection {
  const LegalSection(this.title, this.paragraphs, {this.points = const []});

  final String title;
  final List<String> paragraphs;

  /// Points énumérés : un intitulé, puis son explication.
  final List<(String, String)> points;
}

/// Conditions d'utilisation et politique de confidentialité.
///
/// Elles décrivent ce que l'application fait réellement. Un changement dans les
/// services extérieurs, la durée des sessions ou l'assistant doit se retrouver
/// ici, avec une nouvelle date.
enum LegalText {
  terms('Conditions d’utilisation', _terms),
  privacy('Politique de confidentialité', _privacy);

  const LegalText(this.title, this.sections);

  static const updated = '29 décembre 2026';

  final String title;
  final List<LegalSection> sections;
}

const _contact = Publisher.contact == ''
    ? ''
    : ' Pour toute question, écrivez à ${Publisher.contact}.';

const _terms = [
  LegalSection('Le service', [
    '${Publisher.name} aide à suivre une exploitation agricole : parcelles, travaux, stock, récoltes, ventes et marges. En créant un compte, vous acceptez ces conditions.',
  ]),
  LegalSection('Votre compte', [
    'Donnez des informations exactes et gardez votre mot de passe pour vous. Ce qui est fait avec votre compte est considéré comme fait par vous.',
    'Vous pouvez modifier vos informations ou supprimer votre compte à tout moment, depuis votre profil.',
  ]),
  LegalSection('Vos données vous appartiennent', [
    'Ce que vous enregistrez reste à vous. Nous l’utilisons seulement pour faire fonctionner l’application, comme l’explique la politique de confidentialité.',
  ]),
  LegalSection('Des repères, pas des garanties', [
    'Les calendriers de culture, la météo, les calculs de coûts et de marges et les réponses de l’assistant sont des aides à la décision. Ils peuvent être incomplets ou faux : vérifiez-les avant d’agir, au besoin avec votre conseiller agricole ou votre comptable.',
    'Pour les produits phytosanitaires et les engrais, seules comptent l’étiquette du produit et la réglementation de votre région.',
  ]),
  LegalSection('Les personnes que vous ajoutez', [
    'Si vous enregistrez des ouvriers, des clients ou des fournisseurs, prévenez-les et n’écrivez que ce qui est utile à votre gestion. Vous êtes responsable de ces informations.',
  ]),
  LegalSection('Bon usage', [
    'Il est interdit d’essayer d’accéder aux données d’un autre compte, de perturber le service ou d’y enregistrer des contenus illégaux. Un compte qui le fait peut être fermé.',
  ]),
  LegalSection('Disponibilité', [
    'Nous faisons de notre mieux pour que l’application fonctionne en continu, sans pouvoir le garantir. Gardez une copie de vos documents importants : le bilan d’une campagne clôturée se télécharge en PDF.',
  ]),
  LegalSection('Changements', [
    'Ces conditions peuvent évoluer avec l’application. La date en haut de cette page indique la dernière version.$_contact',
  ]),
];

const _privacy = [
  LegalSection('En bref', [
    'Vos données servent à faire fonctionner l’application. Elles ne sont ni vendues, ni utilisées pour de la publicité. Il n’y a pas de traceur publicitaire ni d’outil de mesure d’audience.',
  ]),
  LegalSection(
    'Ce que nous enregistrons',
    [],
    points: [
      (
        'Votre compte',
        'nom, prénom, e-mail, téléphone, pays et, si vous la donnez, votre adresse.',
      ),
      (
        'Votre exploitation',
        'son nom, sa position, le contour des parcelles, les cultures, les travaux, le stock, le matériel, les récoltes et les ventes.',
      ),
      (
        'Les personnes que vous ajoutez',
        'ouvriers (nom, téléphone, numéro d’identité, salaire), clients et fournisseurs.',
      ),
      (
        'Vos questions à l’assistant',
        'avec ses réponses, jusqu’à ce que vous les supprimiez.',
      ),
    ],
  ),
  LegalSection('Votre position', [
    'La position de votre appareil n’est lue que si vous touchez le bouton prévu pour placer la ferme ou tracer une parcelle, et après votre accord.',
  ]),
  LegalSection(
    'Les services extérieurs',
    [
      'Certaines fonctions ont besoin d’un autre service. Il reçoit seulement ce qui suit.',
    ],
    points: [
      (
        'Hébergement de la base de données (Neon)',
        'conserve vos données pour notre compte.',
      ),
      (
        'Météo et recherche de lieux (Open-Meteo, OpenWeather, OpenStreetMap, BigDataCloud)',
        'la position de la ferme ou le lieu que vous cherchez, sans votre nom.',
      ),
      (
        'Images satellite (Esri)',
        'la zone de carte affichée et l’adresse internet de votre appareil.',
      ),
      (
        'Assistant (OpenRouter et les modèles d’IA qu’il utilise)',
        'votre question, la conversation en cours et un résumé de votre exploitation : position, parcelles, travaux, coûts et ventes. Vos coordonnées ne sont pas jointes, et l’identité des ouvriers est retirée. Ces services peuvent conserver les messages : n’y écrivez rien de confidentiel.',
      ),
      (
        'Capteurs',
        'si vous reliez les vôtres, leur fournisseur reçoit la clé d’accès et le numéro de ferme que vous avez saisis.',
      ),
    ],
  ),
  LegalSection('Sur votre appareil', [
    'L’application y garde de quoi vous reconnaître : le temps de votre visite, ou jusqu’à sept jours si vous cochez « Rester connecté ». La déconnexion l’efface.',
  ]),
  LegalSection('Protection', [
    'Votre mot de passe est transformé avant d’être enregistré : personne ne peut le relire, nous non plus. Chaque compte ne voit que ses propres données.',
  ]),
  LegalSection('Combien de temps', [
    'Vos données sont gardées tant que votre compte existe. Le supprimer, depuis votre profil, les efface tout de suite et pour toujours.',
  ]),
  LegalSection('Vos droits', [
    'Vous pouvez consulter, corriger et supprimer vos données dans l’application, et vous opposer à leur utilisation en fermant votre compte.$_contact',
    'Au Maroc, la loi 09-08 vous protège et la CNDP reçoit les réclamations. En France, c’est le règlement européen (RGPD) et la CNIL.',
  ]),
];
