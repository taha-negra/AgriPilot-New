import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../navigation/app_shell.dart';
import '../screens/profile_screen.dart';
import '../theme/app_colors.dart';

/// Accès au compte pendant l'inscription, avant que le menu n'existe.
///
/// Dans l'application, le compte est dans le menu (ordinateur) ou dans
/// l'en-tête commun (téléphone) : ce bouton s'efface alors.
class ProfileIconButton extends StatelessWidget {
  const ProfileIconButton({super.key, required this.user, this.onUserChanged});

  final AppUser user;
  final ValueChanged<AppUser>? onUserChanged;

  Future<void> _openProfile(BuildContext context) async {
    final updatedUser = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: user)),
    );
    if (updatedUser != null && context.mounted) {
      onUserChanged?.call(updatedUser);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AppShell.maybeOf(context) != null) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Compte et réglages',
      onPressed: () => _openProfile(context),
      icon: const Icon(Icons.account_circle_outlined),
      color: AppColors.textSecondary,
    );
  }
}
