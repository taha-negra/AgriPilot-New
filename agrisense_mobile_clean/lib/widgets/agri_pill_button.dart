import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'animated_tap_scale.dart';

/// Bouton "pillule" plein-largeur, look CTA principal des maquettes.
///
/// Trois variantes :
/// - `AgriPillButton(primary)` : fond vert solide
/// - `AgriPillButton.outlined()` : bordure verte, fond transparent
/// - `AgriPillButton.dark()` : fond vert tres fonce (pour accent)
///
/// Effet d'appui : scale 0.97 + ombre legerement attenuee.
class AgriPillButton extends StatelessWidget {
  const AgriPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.fullWidth = true,
    this.height = 50,
  }) : _variant = _PillVariant.primary;

  const AgriPillButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.fullWidth = true,
    this.height = 50,
  }) : _variant = _PillVariant.outlined;

  const AgriPillButton.dark({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.fullWidth = true,
    this.height = 50,
  }) : _variant = _PillVariant.dark;

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool fullWidth;
  final double height;
  final _PillVariant _variant;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || busy;
    final colors = _colors(_variant, disabled);
    final horizontalPadding = height <= 42 ? 12.0 : 20.0;

    final content = Row(
      mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              color: colors.foreground,
              strokeWidth: 2,
            ),
          )
        else if (icon != null)
          Icon(icon, color: colors.foreground, size: 18),
        if (!busy && (icon != null)) const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.foreground,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            ),
          ),
        ),
      ],
    );

    final button = AnimatedTapScale(
      onTap: disabled ? null : onPressed,
      child: Container(
        height: height,
        constraints: fullWidth
            ? const BoxConstraints(minWidth: double.infinity)
            : null,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        decoration: BoxDecoration(
          gradient: colors.gradient,
          color: colors.gradient == null ? colors.background : null,
          borderRadius: BorderRadius.circular(height / 2),
          border: colors.borderColor != null
              ? Border.all(color: colors.borderColor!, width: 1.4)
              : null,
          boxShadow: colors.shadow,
        ),
        alignment: Alignment.center,
        child: content,
      ),
    );

    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }

  _PillColors _colors(_PillVariant variant, bool disabled) {
    switch (variant) {
      case _PillVariant.primary:
        if (disabled) {
          return const _PillColors(
            background: AppColors.disabled,
            foreground: Colors.white,
          );
        }
        return _PillColors(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.primaryDark],
          ),
          foreground: Colors.white,
          shadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.4),
              blurRadius: 14,
              offset: const Offset(0, 8),
            ),
          ],
        );
      case _PillVariant.outlined:
        return _PillColors(
          background: Colors.transparent,
          foreground: AppColors.primaryDark,
          borderColor: disabled ? AppColors.disabled : AppColors.primary,
        );
      case _PillVariant.dark:
        if (disabled) {
          return const _PillColors(
            background: AppColors.disabled,
            foreground: Colors.white,
          );
        }
        return _PillColors(
          background: AppColors.primaryDark,
          foreground: Colors.white,
          shadow: [
            BoxShadow(
              color: AppColors.primaryDark.withValues(alpha: 0.45),
              blurRadius: 14,
              offset: const Offset(0, 8),
            ),
          ],
        );
    }
  }
}

enum _PillVariant { primary, outlined, dark }

class _PillColors {
  const _PillColors({
    this.background,
    this.gradient,
    required this.foreground,
    this.borderColor,
    this.shadow,
  });

  final Color? background;
  final Gradient? gradient;
  final Color foreground;
  final Color? borderColor;
  final List<BoxShadow>? shadow;
}
