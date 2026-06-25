import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../state/main_navigation_state.dart';
import '../widgets/agri_placeholder_screen.dart';
import '../widgets/profile_icon_button.dart';
import 'main_navigation_screen.dart';

const mainNavigationLabels = [
  'Accueil',
  'Dashboard',
  'Cultures',
  'Météo',
  'Economie',
  'Assistant',
];

void navigateToMainSection(
  BuildContext context, {
  required int index,
  required int currentIndex,
  required AppUser user,
  required CreatedExploitation exploitation,
}) {
  if (index == currentIndex) return;

  // Met à jour l'index dans le state global
  Provider.of<MainNavigationState>(context, listen: false).setIndex(index);

  // Si on est déjà sur MainNavigationScreen, inutile de naviguer
  final isOnMainNav =
      context.findAncestorWidgetOfExactType<MainNavigationScreen>() != null;
  if (isOnMainNav) return;

  // Sinon on remplace l'écran courant par MainNavigationScreen
  Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) =>
          MainNavigationScreen(user: user, exploitation: exploitation),
    ),
  );
}

class MainSectionPlaceholderScreen extends StatelessWidget {
  const MainSectionPlaceholderScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.activeIndex,
    required this.title,
    required this.icon,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final int activeIndex;
  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AgriPlaceholderScreen(
      title: title,
      icon: icon,
      message: '$title est en préparation',
      subtitle:
          'Vous pouvez continuer à utiliser les modules déjà actifs depuis la barre de navigation.',
      actions: [ProfileIconButton(user: user)],
      activeIndex: activeIndex,
      onNavTap: (index) => navigateToMainSection(
        context,
        index: index,
        currentIndex: activeIndex,
        user: user,
        exploitation: exploitation,
      ),
    );
  }
}
