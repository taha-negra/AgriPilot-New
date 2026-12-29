import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../agri_columns.dart';
import 'parcel_record.dart';
import 'terrain_view.dart';
import 'welcome_hero.dart';

/// Le dossier d'une parcelle, puis ce que l'application suit autour d'elle.
class WelcomeFeatures extends StatelessWidget {
  const WelcomeFeatures({super.key, required this.wide});

  final bool wide;

  static const _others = [
    (
      'Achats et stocks',
      'Vos intrants achetés et les quantités qui vous restent.',
    ),
    ('Équipe et matériel', 'La main-d’œuvre et le coût de vos équipements.'),
    ('Météo', 'Les prévisions pour votre exploitation.'),
    ('Assistant', 'Des réponses à partir de vos propres données.'),
  ];

  @override
  Widget build(BuildContext context) {
    return _Section(
      wide: wide,
      color: AppColors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ParcelRecord(wide: wide),
          SizedBox(height: wide ? 64 : 36),
          AgriColumns(
            minWidth: 220,
            gap: wide ? 32 : 20,
            children: [
              for (final (title, text) in _others) _Point(title, text),
            ],
          ),
        ],
      ),
    );
  }
}

/// Les premiers pas, dans l'ordre où l'application les demande.
class WelcomeSteps extends StatelessWidget {
  const WelcomeSteps({super.key, required this.wide});

  final bool wide;

  static const _steps = [
    (
      'Créez votre compte',
      'Votre nom, votre téléphone, votre e-mail et un mot de passe.',
    ),
    (
      'Tracez vos parcelles',
      'Retrouvez votre exploitation sur la carte et dessinez le contour de chaque parcelle.',
    ),
    (
      'Notez au fil de la campagne',
      'Travaux, achats, ventes : les coûts et les marges se calculent à partir de vos saisies.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return _Section(
      wide: wide,
      color: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Commencer en trois étapes',
              style: AppTextStyles.displayMedium.copyWith(
                fontSize: wide ? 30 : 24,
              ),
            ),
          ),
          const SizedBox(height: 28),
          AgriColumns(
            minWidth: 260,
            gap: wide ? 40 : 20,
            children: [
              for (final (index, (title, text)) in _steps.indexed)
                _Point('${index + 1}. $title', text),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dernière invitation, sur la photo d'un seul champ.
class WelcomeClosing extends StatelessWidget {
  const WelcomeClosing({
    super.key,
    required this.wide,
    required this.onRegister,
  });

  final bool wide;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final field = sampleFields[1];
    return Stack(
      children: [
        Positioned.fill(
          child: TerrainView(
            framing: [field],
            zone: wide
                ? zoneOf(0.6, 0.1, 0.9, 0.9)
                : zoneOf(0.2, 0.5, 0.8, 0.94),
            builder: (_, frame) => CustomPaint(
              painter: TerrainPainter(
                veil: 0.7,
                fields: [TerrainField(frame.outline(field))],
              ),
            ),
          ),
        ),
        _PageWidth(
          wide: wide,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 400),
            child: Padding(
              // Le reste de la bande est laissé au champ.
              padding: wide
                  ? EdgeInsets.fromLTRB(
                      0,
                      40,
                      MediaQuery.sizeOf(context).width * 0.4,
                      40,
                    )
                  : const EdgeInsets.only(top: 36, bottom: 220),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: wide
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Commencez par votre première parcelle',
                      style: AppTextStyles.displayMedium.copyWith(
                        color: AppColors.white,
                        fontSize: wide ? 34 : 24,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: onRegister,
                    style: onPhotoButton.copyWith(
                      minimumSize: WidgetStatePropertyAll(
                        Size(
                          AppSpacing.isPhone(context) ? double.infinity : 0,
                          48,
                        ),
                      ),
                    ),
                    child: const Text('Créer un compte'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class WelcomeFooter extends StatelessWidget {
  const WelcomeFooter({super.key, required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.white,
      child: SafeArea(
        top: false,
        child: _PageWidth(
          wide: wide,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'AgriPilot, gestion d’exploitation agricole',
              style: AppTextStyles.bodySmall,
            ),
          ),
        ),
      ),
    );
  }
}

/// Largeur et marges communes à toutes les sections.
class _PageWidth extends StatelessWidget {
  const _PageWidth({required this.wide, required this.child});

  final bool wide;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1264),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 20),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.wide,
    required this.color,
    required this.child,
  });

  final bool wide;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: wide ? 80 : 48),
        child: _PageWidth(wide: wide, child: child),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point(this.title, this.text);

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
        const SizedBox(height: 4),
        Text(text, style: AppTextStyles.bodyLarge),
      ],
    );
  }
}
