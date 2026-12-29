import 'package:flutter/material.dart';

import '../navigation/app_shell.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Cadre d'une page : bande blanche de l'en-tête sur toute la largeur, puis
/// contenu aligné à gauche sous le titre.
///
/// Trois largeurs seulement : consultation (par défaut), saisie ([form]) et
/// page seule, centrée et sans en-tête ([plain]).
class AgriPageBody extends StatelessWidget {
  const AgriPageBody({super.key, required this.child})
    : maxWidth = AppSpacing.pageWidth,
      _header = true;

  const AgriPageBody.form({super.key, required this.child})
    : maxWidth = AppSpacing.formWidth,
      _header = true;

  const AgriPageBody.plain({super.key, required this.child})
    : maxWidth = AppSpacing.formWidth,
      _header = false;

  final Widget child;
  final double maxWidth;
  final bool _header;

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: AgriPageWidth(maxWidth: maxWidth, child: child),
    );
    if (!_header) return content;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: MediaQuery.paddingOf(context).top + AppSpacing.headerHeight,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
          ),
        ),
        Positioned.fill(child: content),
      ],
    );
  }
}

/// Donne à [child] la largeur et la place du contenu de la page.
class AgriPageWidth extends StatelessWidget {
  const AgriPageWidth({
    super.key,
    required this.maxWidth,
    required this.child,
    this.heightFactor,
  });

  final double maxWidth;
  final Widget child;

  /// À 1, prend juste la hauteur de [child].
  final double? heightFactor;

  @override
  Widget build(BuildContext context) {
    final shell = AppShell.maybeOf(context);
    final wide = shell?.wide ?? false;
    return Align(
      // Hors du cadre (inscription), la page est seule : on la centre.
      alignment: shell == null ? Alignment.topCenter : Alignment.topLeft,
      heightFactor: heightFactor,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: wide ? 8 : 0),
          child: child,
        ),
      ),
    );
  }
}
