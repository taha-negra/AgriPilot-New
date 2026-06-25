import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Champ texte unifié pour les formulaires métier.
///
/// Par défaut :
/// - Remplissage `AppColors.surface` (`0xFFF7FAF3`)
/// - Bordure arrondie 10px, couleur `AppColors.border`
/// - Focus : bordure `AppColors.primary`, 1.2px
/// - Label intégré (style 12, w700, primaryDark)
/// - Texte (style 13, w700, primaryDark)
/// - Content padding : sym(13, 13)
///
/// Le label peut être affiché au-dessus du champ via [labelAboveField].
class AgriTextField extends StatelessWidget {
  const AgriTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.minLines = 1,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
    this.obscureText = false,
    this.autocorrect = true,
    this.autofillHints,
    this.prefix,
    this.suffixIcon,
    this.fillColor,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: 13,
      vertical: 13,
    ),
    this.style,
    this.labelStyle,
    this.isDense = false,
    this.labelAboveField = false,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int minLines;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final bool autocorrect;
  final Iterable<String>? autofillHints;
  final Widget? prefix;
  final Widget? suffixIcon;
  final Color? fillColor;
  final EdgeInsetsGeometry contentPadding;
  final TextStyle? style;
  final TextStyle? labelStyle;
  final bool isDense;
  final bool labelAboveField;

  InputDecoration _buildDecoration() {
    return InputDecoration(
      isDense: isDense,
      labelText: labelAboveField ? null : label,
      labelStyle: labelAboveField
          ? null
          : (labelStyle ??
                const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                )),
      hintText: hint,
      hintStyle: TextStyle(
        color: AppColors.primaryDark.withValues(alpha: 0.55),
        fontSize: 13,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: prefix == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: prefix,
            ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fillColor ?? AppColors.surface,
      contentPadding: contentPadding,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      obscureText: obscureText,
      autocorrect: autocorrect,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      minLines: minLines,
      maxLines: maxLines,
      style:
          style ??
          const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
      decoration: _buildDecoration(),
    );

    if (!labelAboveField || label == null) {
      return field;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label!,
          style:
              labelStyle ??
              const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 7),
        field,
      ],
    );
  }
}
