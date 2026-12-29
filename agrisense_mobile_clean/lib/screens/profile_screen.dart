import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/legal_texts.dart';
import '../models/app_user.dart';
import '../services/app_session_storage.dart';
import '../services/auth_api.dart';
import '../state/auth_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_page_body.dart';
import '../widgets/agri_panel.dart';
import '../widgets/agri_section_header.dart';
import '../widgets/agri_sheet.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/legal_sheet.dart';
import '../widgets/password_change_sheet.dart';
import 'login_screen.dart';
import 'profile_form_screen.dart';
import '../widgets/agri_fade.dart';

/// Le compte : informations, mot de passe, déconnexion.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.user, this.api});

  final AppUser user;
  final AuthApi? api;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _api = widget.api ?? AuthApi();
  final _sessionStorage = AppSessionStorage();

  // Le compte est déjà connu : il s'affiche tout de suite, puis se met à jour.
  late AppUser _user = widget.user;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final user = await _api.findProfile(widget.user.id);
      if (mounted) setState(() => _user = user);
    } catch (_) {
      // Les informations déjà affichées restent justes.
    }
  }

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(
        builder: (_) => ProfileFormScreen(user: _user, api: _api),
      ),
    );
    if (updated != null && mounted) setState(() => _user = updated);
  }

  Future<void> _changePassword() async {
    final changed = await showAgriSheet<bool>(
      context,
      isForm: true,
      builder: (_) => PasswordChangeSheet(user: _user, api: _api),
    );
    if (changed == true && mounted) {
      AgriSnackBar.show(
        context,
        'Mot de passe changé.',
        type: AgriSnackType.success,
      );
    }
  }

  Future<void> _logout() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Se déconnecter ?',
      message: 'Vos données restent enregistrées dans votre compte.',
      confirmLabel: 'Se déconnecter',
      destructive: false,
    );
    if (confirmed == true) await _leave();
  }

  Future<void> _delete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer votre compte ?',
      message:
          'Vos exploitations, vos parcelles et toutes leurs données seront supprimées pour toujours.',
      confirmLabel: 'Supprimer',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    String? failure;
    try {
      await _api.deleteProfile(_user.id);
    } on AuthApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'Suppression impossible. Vérifiez la connexion et réessayez.';
    }
    if (!mounted) return;
    if (failure == null) {
      await _leave();
    } else {
      setState(() => _isDeleting = false);
      AgriSnackBar.show(context, failure, type: AgriSnackType.error);
    }
  }

  Future<void> _leave() async {
    await _sessionStorage.clear();
    if (!mounted) return;
    await context.read<AuthState>().logout();
    if (!mounted) return;
    Navigator.of(
      context,
      rootNavigator: true,
    ).pushAndRemoveUntil(AgriFadeRoute(const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    String shown(String? value) {
      final text = value?.trim() ?? '';
      return text.isEmpty ? 'À compléter' : text;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: AgriPageBody.form(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Profil',
              onBack: () => Navigator.of(context).pop(_user),
            ),
            Expanded(
              child: ListView(
                padding: AppSpacing.page,
                children: [
                  _Identity(user: _user),
                  const SizedBox(height: 28),
                  AgriSectionHeader(
                    title: 'Informations',
                    actionLabel: 'Modifier',
                    onActionTap: _edit,
                  ),
                  AgriPanel(
                    children: [
                      AgriValueRow('Téléphone', shown(_user.telephone)),
                      AgriValueRow('Adresse', shown(_user.adresse)),
                      AgriValueRow('Pays', _user.country.label),
                      AgriValueRow('Monnaie', _user.country.currency),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const AgriPanelTitle('Compte'),
                  AgriPanel(
                    dividerIndent: AgriMenuRow.textIndent,
                    children: [
                      AgriMenuRow(
                        icon: Icons.lock_outline,
                        title: 'Changer le mot de passe',
                        onTap: _changePassword,
                      ),
                      AgriMenuRow(
                        icon: Icons.logout,
                        title: 'Se déconnecter',
                        onTap: _logout,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const AgriPanelTitle('À propos'),
                  AgriPanel(
                    dividerIndent: AgriMenuRow.textIndent,
                    children: [
                      for (final (text, icon) in const [
                        (LegalText.terms, Icons.description_outlined),
                        (LegalText.privacy, Icons.shield_outlined),
                      ])
                        AgriMenuRow(
                          icon: icon,
                          title: text.title,
                          onTap: () => showLegalText(context, text),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Discret et loin des actions courantes : c'est définitif.
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _isDeleting ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                      child: Text(
                        _isDeleting ? 'Suppression…' : 'Supprimer mon compte',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Identity extends StatelessWidget {
  const _Identity({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final initials = [
      user.prenom,
      user.nom,
    ].where((part) => part.isNotEmpty).map((part) => part[0].toUpperCase());
    return Row(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: AppColors.primary,
          child: Text(
            initials.join(),
            style: AppTextStyles.headlineMedium.copyWith(
              color: AppColors.white,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.fullName, style: AppTextStyles.headlineMedium),
              const SizedBox(height: 2),
              Text(user.email, style: AppTextStyles.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
