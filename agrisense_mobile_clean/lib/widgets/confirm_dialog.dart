import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Affiche un dialogue de confirmation reutilisable.
///
/// Retourne `true` si l'utilisateur confirme, `false` ou `null` si annulation.
/// L'action est presentee comme destructive par defaut (bouton rouge) — passer
/// `destructive: false` pour une confirmation neutre (bouton vert).
///
/// Exemple :
/// ```dart
/// final ok = await showConfirmDialog(
///   context,
///   title: 'Supprimer la parcelle',
///   message: 'Cette action supprimera definitivement la parcelle et toutes ses operations.',
/// );
/// if (ok == true) { ... }
/// ```
Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirmer',
  String cancelLabel = 'Annuler',
  bool destructive = true,
  IconData? icon,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) {
      final accent = destructive ? const Color(0xFFD64545) : AppColors.primary;
      return AlertDialog(
        icon: icon != null ? Icon(icon, color: accent, size: 36) : null,
        title: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(cancelLabel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
}
