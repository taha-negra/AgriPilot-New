import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Champ de saisie avec son nom au-dessus. L'aide et l'erreur s'écrivent juste
/// en dessous.
class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    this.hint,
    this.label,
    this.helper,
    this.error,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.obscureText = false,
    this.suffixIcon,
    this.isValid = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String? hint;
  final String? label;
  final String? helper;
  final String? error;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final Widget? suffixIcon;

  /// Affiche une coche au bout du champ.
  final bool isValid;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      obscureText: obscureText,
      enableSuggestions: !obscureText,
      autocorrect: false,
      onSubmitted: onSubmitted,
      style: AppTextStyles.titleSmall,
      decoration: InputDecoration(
        hintText: hint,
        // Le message est écrit plus bas ; ici, seul le contour change.
        error: error == null ? null : const SizedBox.shrink(),
        suffixIcon:
            suffixIcon ??
            (isValid
                ? const Padding(
                    padding: EdgeInsets.only(left: 8, right: 14),
                    child: Icon(
                      Icons.check_circle,
                      size: 20,
                      color: AppColors.success,
                      semanticLabel: 'Champ bien rempli',
                    ),
                  )
                : null),
        suffixIconConstraints: const BoxConstraints(minHeight: 40),
      ),
    );
    final note = error ?? helper;
    if (label == null && note == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) ...[
          ExcludeSemantics(
            child: Text(label!, style: AppTextStyles.titleSmall),
          ),
          const SizedBox(height: 6),
        ],
        Semantics(label: label, child: field),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Semantics(
              liveRegion: error != null,
              child: Text(
                note,
                style: AppTextStyles.bodySmall.copyWith(
                  color: error == null ? null : AppColors.error,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Mot de passe masqué, à afficher à la demande.
class AuthPasswordField extends StatefulWidget {
  const AuthPasswordField({
    super.key,
    required this.controller,
    this.label = 'Mot de passe',
    this.helper,
    this.error,
    this.isNew = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;
  final String? error;

  /// Mot de passe à créer : le téléphone peut en proposer un.
  final bool isNew;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AuthPasswordField> createState() => _AuthPasswordFieldState();
}

class _AuthPasswordFieldState extends State<AuthPasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return AuthTextField(
      controller: widget.controller,
      label: widget.label,
      helper: widget.helper,
      error: widget.error,
      obscureText: _hidden,
      textInputAction: TextInputAction.done,
      autofillHints: [
        widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
      ],
      onSubmitted: widget.onSubmitted,
      suffixIcon: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: TextButton(
          onPressed: () => setState(() => _hidden = !_hidden),
          child: Text(_hidden ? 'Afficher' : 'Masquer'),
        ),
      ),
    );
  }
}
