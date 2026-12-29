import 'package:flutter/material.dart';

import '../../theme/app_text_styles.dart';

/// Texte affiché quand une série de prévisions est vide.
class EmptyWeatherText extends StatelessWidget {
  const EmptyWeatherText({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
