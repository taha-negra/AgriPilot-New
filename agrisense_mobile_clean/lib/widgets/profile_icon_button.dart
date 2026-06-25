import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../screens/profile_screen.dart';
import '../theme/app_colors.dart';

class ProfileIconButton extends StatelessWidget {
  const ProfileIconButton({
    super.key,
    required this.user,
    this.onUserChanged,
    this.color = AppColors.primaryDark,
  });

  final AppUser user;
  final ValueChanged<AppUser>? onUserChanged;
  final Color color;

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
    return IconButton(
      tooltip: 'Profil',
      onPressed: () => _openProfile(context),
      icon: Icon(Icons.account_circle_outlined, color: color),
    );
  }
}
