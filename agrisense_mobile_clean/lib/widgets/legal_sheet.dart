import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../config/legal_texts.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'agri_sheet.dart';

/// Ouvre un texte légal sans quitter la page, ni perdre ce qui y est saisi.
Future<void> showLegalText(BuildContext context, LegalText text) =>
    showAgriSheet<void>(context, builder: (_) => _LegalSheet(text));

class _LegalSheet extends StatelessWidget {
  const _LegalSheet(this.text);

  final LegalText text;

  @override
  Widget build(BuildContext context) {
    return AgriSheet(
      title: text.title,
      subtitle: 'Version du ${LegalText.updated}',
      fullHeight: true,
      spacing: 26,
      children: [
        for (final section in text.sections)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Semantics(
                header: true,
                child: Text(section.title, style: AppTextStyles.headlineSmall),
              ),
              for (final paragraph in section.paragraphs)
                Text(paragraph, style: AppTextStyles.bodyMedium),
              for (final (label, detail) in section.points)
                Text.rich(
                  TextSpan(
                    text: '$label : ',
                    style: AppTextStyles.titleSmall,
                    children: [
                      TextSpan(text: detail, style: AppTextStyles.bodyMedium),
                    ],
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// « J'accepte les conditions d'utilisation et la politique de
/// confidentialité », chaque texte s'ouvrant au toucher.
class LegalConsentText extends StatefulWidget {
  const LegalConsentText({super.key});

  @override
  State<LegalConsentText> createState() => _LegalConsentTextState();
}

class _LegalConsentTextState extends State<LegalConsentText> {
  late final _links = {
    for (final text in LegalText.values)
      text: TapGestureRecognizer()..onTap = () => showLegalText(context, text),
  };

  @override
  void dispose() {
    for (final link in _links.values) {
      link.dispose();
    }
    super.dispose();
  }

  TextSpan _link(String label, LegalText text) => TextSpan(
    text: label,
    recognizer: _links[text],
    mouseCursor: SystemMouseCursors.click,
    style: const TextStyle(
      color: AppColors.primary,
      fontWeight: FontWeight.w500,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.primaryMedium,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: 'J’accepte les ',
        children: [
          _link('conditions d’utilisation', LegalText.terms),
          const TextSpan(text: ' et la '),
          _link('politique de confidentialité', LegalText.privacy),
        ],
      ),
      style: AppTextStyles.bodyMedium,
    );
  }
}
