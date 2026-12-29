import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_fonts.dart';

/// Header "hero" type accueil moderne :
/// - fond vert primary avec degrade subtil
/// - coin inferieur gauche fortement arrondi
/// - greeting personnalise + sous-titre date
/// - avatar circulaire a droite (tap pour profil)
/// - barre de recherche optionnelle dans la zone basse
///
/// Inspire des maquettes EcoFarm / AgriShop.
class GreetingHeroHeader extends StatelessWidget {
  const GreetingHeroHeader({
    super.key,
    required this.greeting,
    required this.userName,
    required this.subtitle,
    this.onAvatarTap,
    this.avatarChild,
    this.searchField,
    this.bellOnTap,
    this.bottomPadding = 18,
  });

  final String greeting;
  final String userName;
  final String subtitle;
  final VoidCallback? onAvatarTap;

  /// Contenu de l'avatar : image, initiale, ou icone. Si null, fallback initiale.
  final Widget? avatarChild;
  final Widget? searchField;
  final VoidCallback? bellOnTap;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final mediaTopPadding = MediaQuery.paddingOf(context).top;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryDark, AppColors.primary],
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
      ),
      padding: EdgeInsets.only(
        top: mediaTopPadding + 18,
        left: 20,
        right: 20,
        bottom: bottomPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.headlineMedium.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (bellOnTap != null) ...[
                _CircleIconButton(
                  icon: Icons.notifications_none_rounded,
                  onTap: bellOnTap,
                ),
                const SizedBox(width: 10),
              ],
              GestureDetector(
                onTap: onAvatarTap,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.65),
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child:
                      avatarChild ??
                      Text(
                        _initialOf(userName),
                        style: const TextStyle(
                          fontFamily: AppFonts.family,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                ),
              ),
            ],
          ),
          if (searchField != null) ...[
            const SizedBox(height: 16),
            searchField!,
          ],
        ],
      ),
    );
  }

  static String _initialOf(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first.substring(0, 1)}${parts[1].substring(0, 1)}'
          .toUpperCase();
    }
    return trimmed.substring(0, 1).toUpperCase();
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.45)),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// Champ de recherche stylise compatible avec le hero (texte blanc).
class HeroSearchField extends StatelessWidget {
  const HeroSearchField({
    super.key,
    required this.controller,
    this.hintText = 'Rechercher ici…',
    this.onChanged,
    this.onMicTap,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onMicTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Row(
        children: [
          const Icon(Icons.search, color: Colors.white70, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              cursorColor: Colors.white,
              // Le theme general pose un fond blanc et une bordure sur les
              // champs : ici le texte est blanc, il deviendrait illisible.
              decoration: InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isCollapsed: true,
                hintText: hintText,
                hintStyle: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 14,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (onMicTap != null)
            IconButton(
              onPressed: onMicTap,
              icon: const Icon(Icons.mic_none, color: Colors.white70, size: 20),
              splashRadius: 18,
              constraints: const BoxConstraints(),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }
}
