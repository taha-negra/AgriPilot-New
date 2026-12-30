import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_spacing.dart';
import 'welcome_about.dart';
import 'welcome_hero.dart';
import 'welcome_sections.dart';

/// Page d'accueil publique, pour qui n'est pas connecté : la photo où mesurer
/// un champ, ce que fait l'application, comment commencer, puis le projet.
class WelcomePage extends StatefulWidget {
  const WelcomePage({
    super.key,
    required this.onLogin,
    required this.onRegister,
  });

  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _features = GlobalKey();
  final _steps = GlobalKey();
  final _about = GlobalKey();

  void _goTo(GlobalKey section) {
    final target = section.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 450),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final wide = size.width >= AppSpacing.wideLayout;
        final page = SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WelcomeHero(
                wide: wide,
                // La section suivante dépasse en bas : la page continue.
                height: wide
                    ? (size.height - 48).clamp(560.0, 880.0)
                    : size.height.clamp(610.0, 660.0),
                onLogin: widget.onLogin,
                onRegister: widget.onRegister,
                onFeatures: () => _goTo(_features),
                onSteps: () => _goTo(_steps),
                onAbout: () => _goTo(_about),
              ),
              WelcomeFeatures(key: _features, wide: wide),
              WelcomeSteps(key: _steps, wide: wide),
              WelcomeAbout(key: _about, wide: wide),
              WelcomeClosing(wide: wide, onRegister: widget.onRegister),
              WelcomeFooter(wide: wide),
            ],
          ),
        );
        // L'heure et la batterie du téléphone restent lisibles sur la photo.
        return AnnotatedRegion(value: SystemUiOverlayStyle.light, child: page);
      },
    );
  }
}
