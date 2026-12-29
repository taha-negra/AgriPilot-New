import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// Bouton d'action principal, sur toute la largeur par défaut.
///
/// - `AgriPillButton` : action principale de l'écran ;
/// - `AgriPillButton.outlined` : action secondaire ;
/// - `AgriPillButton.dark` : action principale sur un fond déjà vert.
class AgriPillButton extends StatelessWidget {
  const AgriPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.fullWidth = true,
    this.height = 50,
  }) : _variant = _Variant.primary;

  const AgriPillButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.fullWidth = true,
    this.height = 50,
  }) : _variant = _Variant.outlined;

  const AgriPillButton.dark({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.fullWidth = true,
    this.height = 50,
  }) : _variant = _Variant.dark;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool fullWidth;
  final double height;
  final _Variant _variant;

  @override
  Widget build(BuildContext context) {
    final onTap = busy ? null : onPressed;
    final compact = height <= 42;
    final padding = EdgeInsets.symmetric(horizontal: compact ? 12 : 20);
    final minimumSize = Size(fullWidth ? double.infinity : 0, height);
    final textStyle = AppTextStyles.button.copyWith(
      fontSize: compact ? 14 : 14,
    );

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (icon != null)
          Icon(icon, size: 19),
        if (busy || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );

    if (_variant == _Variant.outlined) {
      return OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryDark,
          padding: padding,
          minimumSize: minimumSize,
          textStyle: textStyle,
        ),
        child: content,
      );
    }
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: _variant == _Variant.dark
            ? AppColors.primaryDark
            : AppColors.primary,
        foregroundColor: AppColors.white,
        disabledBackgroundColor: AppColors.disabled,
        disabledForegroundColor: AppColors.white,
        padding: padding,
        minimumSize: minimumSize,
        textStyle: textStyle,
      ),
      child: content,
    );
  }
}

enum _Variant { primary, outlined, dark }
