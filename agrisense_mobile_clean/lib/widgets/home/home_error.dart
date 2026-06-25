import 'package:flutter/material.dart';

import '../agri_error_state.dart';

/// État d'erreur de l'accueil avec un bouton "Réessayer".
/// Délegue à [AgriErrorState] pour un style cohérent.
class HomeError extends StatelessWidget {
  const HomeError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AgriErrorState(
      message: message,
      onRetry: onRetry,
      icon: Icons.error_outline,
      height: 440,
    );
  }
}
