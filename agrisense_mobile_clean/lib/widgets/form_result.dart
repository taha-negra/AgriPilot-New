import 'package:flutter/material.dart';

import '../theme/app_text_styles.dart';

/// Résultat d'une saisie, à côté du bouton d'enregistrement.
class FormResult extends StatelessWidget {
  const FormResult({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppTextStyles.bodySmall),
        Text(value, style: AppTextStyles.headlineMedium),
      ],
    );
  }
}
