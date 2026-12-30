import 'package:flutter/material.dart';

import '../../theme/app_text_styles.dart';

/// Largeur et marges communes à toutes les sections de la page d'accueil.
class WelcomePageWidth extends StatelessWidget {
  const WelcomePageWidth({super.key, required this.wide, required this.child});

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

class WelcomeSection extends StatelessWidget {
  const WelcomeSection({
    super.key,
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
        child: WelcomePageWidth(wide: wide, child: child),
      ),
    );
  }
}

/// Titre d'une section.
class WelcomeHeading extends StatelessWidget {
  const WelcomeHeading(this.text, {super.key, required this.wide});

  final String text;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: AppTextStyles.displayMedium.copyWith(fontSize: wide ? 30 : 24),
      ),
    );
  }
}

/// Un intitulé et sa phrase.
class WelcomePoint extends StatelessWidget {
  const WelcomePoint(this.title, this.text, {super.key});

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
