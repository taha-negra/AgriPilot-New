import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../agri_columns.dart';
import '../agri_notice.dart';
import '../agri_panel.dart';
import 'welcome_layout.dart';

/// À propos : d'où vient FilahaPilot, qui l'a fait, à qui il sert et ce
/// qu'il contient.
class WelcomeAbout extends StatelessWidget {
  const WelcomeAbout({super.key, required this.wide});

  final bool wide;

  static const _story = [
    (
      'Cinq projets de fin d’études',
      'Des étudiants du Département d’Économie Rurale travaillent sur le sujet, promotion après promotion.',
    ),
    (
      'Une seule application',
      'Dans la continuité de leurs travaux, Taha Negra finalise le projet et développe l’application.',
    ),
    (
      'Une version en ligne',
      'Elle s’ouvre dans le navigateur, sur ordinateur et sur téléphone, avec un compte de démonstration.',
    ),
    (
      'Les prochaines étapes',
      'La publication sur Google Play, des essais sur le terrain et la recherche de financements.',
    ),
  ];

  static const _identity = [
    ('Établissement', 'École nationale d’agriculture de Meknès'),
    ('Département', 'Économie Rurale'),
    ('Filière', 'Ingénierie agroéconomique'),
    ('Encadrement', 'Pr. Hajib EL KASMI'),
    ('Développement', 'Taha Negra, promotion 78'),
  ];

  /// Auteurs des projets qui ont précédé l'application, avec leur accord.
  static const _authors = [
    ('Abdelghani AIT SAID', 'Promotion 74'),
    ('Khaoula BOUKAICI', 'Promotion 76'),
    ('Nassima EL HILALI', 'Promotion 76'),
    ('Dina LAHLALI', 'Promotion 76'),
    ('Mohamed Reda FARD', 'Promotion 77'),
  ];

  static const _readers = [
    (
      'Pour l’agriculteur',
      'Savoir ce qu’il reste à faire, ce que chaque parcelle coûte et ce qu’elle rapporte.',
    ),
    (
      'Pour le conseiller',
      'Relire une campagne avec l’agriculteur, à partir de son bilan en PDF.',
    ),
    (
      'Pour le décideur',
      'S’appuyer sur des coûts et des marges calculés partout de la même façon.',
    ),
  ];

  static const _figures = [
    ('Cultures avec leur calendrier de travaux', '5'),
    ('Cultures proposées à la saisie', '57'),
    ('Machines et outils de référence', '75'),
    ('Fertilisants de référence', '66'),
  ];

  static const _technique = [
    ('Application', 'Flutter'),
    ('Serveur', 'NestJS'),
    ('Base de données', 'PostgreSQL'),
    ('Carte et météo', 'Esri et Open-Meteo'),
  ];

  @override
  Widget build(BuildContext context) {
    final story = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (title, text)) in _story.indexed)
          _Milestone(
            title: title,
            text: text,
            // La dernière étape reste à faire : son repère est vide.
            isAhead: index == _story.length - 1,
          ),
      ],
    );
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Rows(_identity),
        const SizedBox(height: 28),
        const AgriPanelTitle('Merci aux auteurs des cinq projets'),
        const SizedBox(height: 12),
        _Rows(_authors),
        const SizedBox(height: 20),
        const Text(
          'Le projet s’inscrit dans la stratégie Génération Green 2020-2030, avec une idée simple : mettre un outil de gestion numérique entre les mains des agriculteurs.',
          style: AppTextStyles.bodyLarge,
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WelcomeSection(
          wide: wide,
          color: AppColors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WelcomeHeading('Un projet né à l’ENA Meknès', wide: wide),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Text(
                    'FilahaPilot réunit sur un même écran les parcelles, les travaux, les dépenses et les marges d’une exploitation. C’est le fruit d’un travail collectif, mené dans le cadre de projets de fin d’études.',
                    style: AppTextStyles.bodyLarge.copyWith(
                      fontSize: wide ? 17 : 15,
                    ),
                  ),
                ),
              ),
              SizedBox(height: wide ? 44 : 32),
              AgriSplit(
                mainFlex: 6,
                sideFlex: 5,
                gap: wide ? 72 : 12,
                main: story,
                side: identity,
              ),
              SizedBox(height: wide ? 64 : 40),
              AgriColumns(
                minWidth: 260,
                gap: wide ? 40 : 20,
                children: [
                  for (final (title, text) in _readers)
                    WelcomePoint(title, text),
                ],
              ),
            ],
          ),
        ),
        WelcomeSection(
          wide: wide,
          color: AppColors.background,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WelcomeHeading('L’application en bref', wide: wide),
              const SizedBox(height: 28),
              AgriColumns(
                minWidth: 320,
                gap: 20,
                children: [_Rows(_figures), _Rows(_technique)],
              ),
              const SizedBox(height: 20),
              const AgriNotice(
                'Le compte de démonstration présente une ferme fictive et ne peut rien modifier. La version en ligne n’affiche aucune mesure de capteur réelle et ne donne accès à aucune API de capteurs.',
                title: 'Une démonstration sans données réelles',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => AgriPanel(
    children: [for (final (label, value) in rows) AgriValueRow(label, value)],
  );
}

/// Une étape du projet, reliée à la suivante par un trait.
class _Milestone extends StatelessWidget {
  const _Milestone({
    required this.title,
    required this.text,
    required this.isAhead,
  });

  final String title;
  final String text;
  final bool isAhead;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (!isAhead)
          const Positioned(
            left: 5,
            top: 22,
            bottom: 0,
            child: SizedBox(
              width: 2,
              child: ColoredBox(color: AppColors.border),
            ),
          ),
        Positioned(
          left: 0,
          top: 5,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isAhead ? AppColors.white : AppColors.primary,
              border: Border.all(color: AppColors.primary, width: 2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 32, bottom: 28),
          child: WelcomePoint(title, text),
        ),
      ],
    );
  }
}
