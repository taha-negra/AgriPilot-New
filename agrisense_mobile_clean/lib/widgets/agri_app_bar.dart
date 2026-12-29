import 'package:flutter/material.dart';

import '../navigation/app_modules.dart';
import '../navigation/app_shell.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Action principale d'une page, toujours placée en haut à droite : un bouton
/// avec son nom sur ordinateur, une icône sur téléphone.
class AgriPageAction {
  const AgriPageAction({
    required this.label,
    required this.onPressed,
    this.icon = Icons.add,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
}

/// En-tête de toutes les pages : titre à gauche, actions à droite.
///
/// Il se place en premier dans un `AgriPageBody`, qui peint la bande blanche
/// derrière lui. Le retour n'apparaît que sur les pages ouvertes depuis une
/// autre ; sur ordinateur, les pages du menu n'en ont donc pas.
class AgriAppBar extends StatelessWidget {
  const AgriAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
    this.primaryAction,
  });

  final String title;

  /// Précision affichée sous le titre, par exemple le nom de la parcelle.
  final String? subtitle;

  /// Remplace le retour habituel, par exemple pour renvoyer un résultat.
  final VoidCallback? onBack;

  final List<Widget> actions;
  final AgriPageAction? primaryAction;

  @override
  Widget build(BuildContext context) {
    final shell = AppShell.maybeOf(context);
    final wide = shell?.wide ?? false;
    final route = ModalRoute.of(context);
    final fromMenu = wide && AppModule.fromRoute(route?.settings.name) != null;
    final showBack = !(route?.isFirst ?? true) && !fromMenu;
    final action = primaryAction;
    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;
    final phone = AppSpacing.isPhone(context);

    return SizedBox(
      height: AppSpacing.headerHeight,
      child: Padding(
        padding: EdgeInsets.only(left: showBack ? 6 : 20, right: 12),
        child: Row(
          children: [
            if (showBack) ...[
              IconButton(
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, size: 22),
                color: AppColors.text,
                tooltip: 'Retour',
              ),
              const SizedBox(width: 2),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: phone
                        ? _PhoneTitle(title, alone: !hasSubtitle)
                        : Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.headlineMedium,
                          ),
                  ),
                  if (hasSubtitle)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(height: 1.3),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ...actions,
            if (action != null && wide) ...[
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: action.onPressed,
                icon: Icon(action.icon, size: 18),
                label: Text(action.label),
              ),
              const SizedBox(width: 8),
            ],
            if (action != null && !wide) ...[
              const SizedBox(width: 4),
              IconButton.filled(
                tooltip: action.label,
                onPressed: action.onPressed,
                icon: Icon(action.icon, size: 22),
              ),
              const SizedBox(width: 4),
            ],
            if (shell != null && !wide && !showBack)
              IconButton(
                tooltip: 'Compte et réglages',
                onPressed: shell.openProfile,
                icon: const Icon(Icons.account_circle_outlined),
                color: AppColors.textSecondary,
              ),
          ],
        ),
      ),
    );
  }
}

/// Titre sur téléphone : s'il est trop long pour une ligne, il s'écrit plus
/// petit, puis sur deux lignes, avant d'être coupé.
class _PhoneTitle extends StatelessWidget {
  const _PhoneTitle(this.title, {required this.alone});

  final String title;

  /// Aucune précision sous le titre : il peut prendre deux lignes.
  final bool alone;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    return LayoutBuilder(
      builder: (context, constraints) {
        bool fits(double size) {
          final text = TextPainter(
            text: TextSpan(
              text: title,
              style: AppTextStyles.headlineMedium.copyWith(fontSize: size),
            ),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final fits = text.width <= constraints.maxWidth;
          text.dispose();
          return fits;
        }

        final size = [
          18.0,
          17.0,
          16.0,
          15.0,
        ].firstWhere(fits, orElse: () => 15);
        return Text(
          title,
          maxLines: alone ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          textScaler: scaler,
          style: AppTextStyles.headlineMedium.copyWith(
            fontSize: size,
            height: 1.25,
          ),
        );
      },
    );
  }
}
