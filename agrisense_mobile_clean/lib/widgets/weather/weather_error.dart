import 'package:flutter/material.dart';

import '../agri_error_state.dart';

/// Affiche un message d'erreur centré avec un bouton "Réessayer".
/// Délegue à [AgriErrorState] pour un style cohérent.
class WeatherError extends StatelessWidget {
  const WeatherError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AgriErrorState(
      message: message,
      onRetry: onRetry,
      icon: Icons.cloud_off,
      height: 500,
    );
  }
}
