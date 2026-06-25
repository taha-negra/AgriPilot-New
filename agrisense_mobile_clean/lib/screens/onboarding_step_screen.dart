import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../theme/app_colors.dart';
import '../widgets/agri_pill_button.dart';
import '../navigation/main_navigation_screen.dart';

class OnboardingStepIntroScreen extends StatelessWidget {
  const OnboardingStepIntroScreen({
    super.key,
    required this.stepLabel,
    required this.title,
    required this.message,
    required this.items,
    required this.buttonLabel,
    required this.icon,
    required this.destinationBuilder,
  });

  final String stepLabel;
  final String title;
  final String message;
  final List<String> items;
  final String buttonLabel;
  final IconData icon;
  final WidgetBuilder destinationBuilder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FCFA),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Retour',
                      onPressed: Navigator.of(context).maybePop,
                      icon: const Icon(
                        Icons.arrow_back,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: _GuideCard(
                          stepLabel: stepLabel,
                          title: title,
                          message: message,
                          items: items,
                          icon: icon,
                        ),
                      ),
                    ),
                  ),
                  AgriPillButton(
                    label: buttonLabel,
                    icon: Icons.arrow_forward_rounded,
                    height: 52,
                    onPressed: () {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: destinationBuilder),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OnboardingCompletionGuideScreen extends StatelessWidget {
  const OnboardingCompletionGuideScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.showHomeMessage = true,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final bool showHomeMessage;

  void _openHome(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) =>
            MainNavigationScreen(user: user, exploitation: exploitation),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7FCFA),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          _GuideCard(
                            stepLabel: 'Inscription complète',
                            title: 'Votre inscription est complète',
                            message:
                                'AgriPilot est prêt. Voici ce que vous pouvez faire maintenant dans votre exploitation.',
                            icon: Icons.check_circle_outline,
                            items: const [
                              'Accueil : voir les parcelles, la météo et les opérations à faire.',
                              'Cultures : gérer les parcelles, planifier et enregistrer les opérations agricoles.',
                              'Stocks : suivre les intrants et les sorties utilisées au champ.',
                              'Main-d’œuvre et équipements : préparer les ressources et les coûts.',
                              'Gestion économique : suivre les ventes, coûts et marges par parcelle.',
                            ],
                          ),
                          const SizedBox(height: 14),
                          const _NextBestActionCard(),
                        ],
                      ),
                    ),
                  ),
                  AgriPillButton(
                    label: 'Entrer dans AgriPilot',
                    icon: Icons.home_outlined,
                    height: 52,
                    onPressed: () => _openHome(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    required this.stepLabel,
    required this.title,
    required this.message,
    required this.items,
    required this.icon,
  });

  final String stepLabel;
  final String title;
  final String message;
  final List<String> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE9E3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: AppColors.primaryDark, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  stepLabel,
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 24,
              fontWeight: FontWeight.w900,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          for (final item in items) ...[
            _GuideBullet(text: item),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _GuideBullet extends StatelessWidget {
  const _GuideBullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.only(top: 1),
          decoration: const BoxDecoration(
            color: AppColors.primaryLight,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.check_rounded,
            color: AppColors.primaryDark,
            size: 15,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _NextBestActionCard extends StatelessWidget {
  const _NextBestActionCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7EF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCFE8D8)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.tips_and_updates_outlined, color: AppColors.primaryDark),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Conseil : commencez par la Planification pour créer votre calendrier, puis utilisez Opérations agricoles pour enregistrer ce qui est réellement fait.',
              style: TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
