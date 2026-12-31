import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'filahapilot_mark.dart';

/// Bord droit du panneau de saisie, sur ordinateur. La photo passe dessous.
const authPanelEnd = 500.0;

/// Partie de la photo que le panneau laisse libre, sur ordinateur.
Rect authPhotoZone(Size size) => Rect.fromLTRB(
  authPanelEnd + 40,
  size.height * 0.08,
  size.width - 40,
  size.height - 104,
);

/// Mise en page commune à la connexion et à l'inscription : le formulaire posé
/// sur la photo satellite de la page d'accueil.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    this.subtitle,
    this.lead,
    required this.photo,
    required this.onHome,
    required this.children,
  });

  final String title;
  final String? subtitle;

  /// Au-dessus du titre, par exemple l'étape en cours.
  final Widget? lead;
  final Widget Function(bool wide) photo;

  /// Retour à la page d'accueil publique, depuis le nom de l'application.
  final VoidCallback onHome;
  final List<Widget> children;

  static const _margin = 20.0;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final wide = screen.width >= AppSpacing.wideLayout;
    final form = AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lead != null) ...[lead!, const SizedBox(height: 22)],
          Semantics(
            header: true,
            child: Text(
              title,
              style: AppTextStyles.displayLarge.copyWith(
                fontSize: wide ? 32 : 27,
                height: 1.15,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(subtitle!, style: AppTextStyles.bodyLarge),
          ],
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );

    if (wide) {
      return Stack(
        fit: StackFit.expand,
        children: [
          photo(true),
          Positioned(
            left: _margin,
            top: _margin,
            bottom: _margin,
            width: authPanelEnd - _margin,
            child: Material(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppSpacing.sheetRadius),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(40, 24, 40, 0),
                    child: _HomeLink(color: AppColors.primary, onTap: onHome),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(48, 16, 48, 40),
                        child: form,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final safeTop = MediaQuery.paddingOf(context).top;
    final photoHeight = (screen.height * 0.31).clamp(204.0, 270.0) + safeTop;
    final page = SingleChildScrollView(
      child: Stack(
        children: [
          AnnotatedRegion(
            // L'heure et la batterie du téléphone restent lisibles.
            value: SystemUiOverlayStyle.light,
            child: SizedBox(
              height: photoHeight,
              width: double.infinity,
              child: photo(false),
            ),
          ),
          Positioned(
            left: 12,
            // Le nom garde la place qu'il a sur la page d'accueil.
            top: 10 + safeTop,
            child: _HomeLink(color: AppColors.white, onTap: onHome),
          ),
          // Le formulaire remonte un peu sur la photo.
          Container(
            width: double.infinity,
            margin: EdgeInsets.only(top: photoHeight - AppSpacing.sheetRadius),
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AppSpacing.sheetRadius),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: form,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    // La touche « retour » du téléphone ramène à l'accueil au lieu de quitter.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onHome();
      },
      child: page,
    );
  }
}

class _HomeLink extends StatelessWidget {
  const _HomeLink({required this.color, required this.onTap});

  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Page d’accueil',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: FilahaPilotBrand(color: color),
        ),
      ),
    );
  }
}

/// Ce qui a empêché l'envoi. Reste affiché jusqu'à la prochaine saisie.
class AuthFormError extends StatelessWidget {
  const AuthFormError(this.message, {super.key});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final message = this.message;
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.errorLight,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 20,
                  color: AppColors.error,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: isLoading
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}

/// « Déjà un compte ? Se connecter »
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final phone = AppSpacing.isPhone(context);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: phone ? 10 : 0,
      children: [
        Text(question, style: AppTextStyles.bodyMedium),
        TextButton(
          onPressed: onTap,
          // Reste sur la marge quand il passe à la ligne.
          style: phone ? TextButton.styleFrom(padding: EdgeInsets.zero) : null,
          child: Text(action),
        ),
      ],
    );
  }
}
