import 'package:flutter/material.dart';

import '../agri_loader.dart';

/// Indicateur de chargement centré, réutilisé par les écrans de stock.
/// Délegue à [AgriLoader] pour un style cohérent.
class StockLoader extends StatelessWidget {
  const StockLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return const AgriLoader(
      message: 'Chargement...',
      padding: EdgeInsets.symmetric(vertical: 70),
    );
  }
}
