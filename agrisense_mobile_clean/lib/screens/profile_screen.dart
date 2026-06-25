import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../services/app_session_storage.dart';
import '../services/auth_api.dart';
import '../state/auth_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/contact_validation.dart';
import '../widgets/agri_card.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_loader.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/agri_snackbar.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = AuthApi();
  final _sessionStorage = AppSessionStorage();

  late AppUser _user;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final user = await _api.findProfile(widget.user.id);
      if (!mounted) return;
      setState(() {
        _user = user;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Impossible de charger le profil');
    }
  }

  Future<void> _editField(_ProfileField field) async {
    final valueController = TextEditingController(
      text: field.isPassword ? '' : field.valueOf(_user),
    );
    final passwordController = TextEditingController();
    var obscureCurrent = true;
    var obscureNew = field.isPassword;

    final result = await showDialog<_ProfileEditResult>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              ),
              title: Text(field.title, style: AppTextStyles.headlineSmall),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: valueController,
                    autofocus: true,
                    keyboardType: field.keyboardType,
                    maxLines: field.maxLines,
                    obscureText: obscureNew,
                    decoration: InputDecoration(
                      labelText: field.inputLabel,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.inputRadius,
                        ),
                      ),
                      suffixIcon: field.isPassword
                          ? IconButton(
                              onPressed: () {
                                setDialogState(() => obscureNew = !obscureNew);
                              },
                              icon: Icon(
                                obscureNew
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: passwordController,
                    obscureText: obscureCurrent,
                    decoration: InputDecoration(
                      labelText: 'Mot de passe actuel',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.inputRadius,
                        ),
                      ),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setDialogState(
                            () => obscureCurrent = !obscureCurrent,
                          );
                        },
                        icon: Icon(
                          obscureCurrent
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () {
                    Navigator.of(context).pop(
                      _ProfileEditResult(
                        value: valueController.text.trim(),
                        currentPassword: passwordController.text,
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppSpacing.buttonRadius,
                      ),
                    ),
                  ),
                  child: const Text('Confirmer'),
                ),
              ],
            );
          },
        );
      },
    );

    valueController.dispose();
    passwordController.dispose();
    if (result == null) return;
    await _saveField(field, result);
  }

  Future<void> _saveField(
    _ProfileField field,
    _ProfileEditResult result,
  ) async {
    final value = result.value.trim();
    final currentPassword = result.currentPassword.trim();

    if (field.requiredField && value.isEmpty) {
      _showMessage('${field.label} ne peut pas être vide');
      return;
    }
    if (field.isPassword && value.length < 4) {
      _showMessage(
        'Le nouveau mot de passe doit contenir au moins 4 caractères',
      );
      return;
    }
    if (field == _ProfileField.email &&
        !ContactValidation.isValidEmail(value)) {
      _showMessage('Veuillez saisir un e-mail valide');
      return;
    }
    if (field == _ProfileField.telephone &&
        value.isNotEmpty &&
        !ContactValidation.isValidMoroccanPhone(value)) {
      _showMessage('Veuillez saisir un numéro valide');
      return;
    }
    if (currentPassword.isEmpty) {
      _showMessage('Veuillez saisir le mot de passe actuel');
      return;
    }

    final normalizedValue = field == _ProfileField.telephone
        ? ContactValidation.normalizeMoroccanPhone(value)
        : value;
    final updatedValues = field.applyTo(_user, normalizedValue);
    setState(() => _isSaving = true);
    try {
      final updated = await _api.updateProfile(
        userId: _user.id,
        currentEmail: _user.email,
        currentPassword: currentPassword,
        nom: updatedValues.nom,
        prenom: updatedValues.prenom,
        email: updatedValues.email,
        phone: updatedValues.telephone,
        address: updatedValues.adresse,
        newPassword: field.isPassword ? value : null,
      );
      if (!mounted) return;
      setState(() => _user = updated);
      _showMessage('Profil mis à jour');
    } on AuthApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Modification du profil impossible');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _logout() async {
    final confirmed = await _confirm(
      title: 'Déconnexion',
      message: 'Voulez-vous vraiment vous déconnecter ?',
      actionLabel: 'Déconnecter',
      destructive: false,
    );
    if (!confirmed || !mounted) return;
    await _clearLocalSession();
    if (!mounted) return;
    _goToLogin();
  }

  Future<void> _deleteProfile() async {
    final confirmed = await _confirm(
      title: 'Supprimer le profil',
      message:
          'Cette action supprime votre compte ainsi que les exploitations, parcelles et données liées. Elle est irréversible.',
      actionLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed || _isDeleting) return;

    setState(() => _isDeleting = true);
    try {
      await _api.deleteProfile(_user.id);
      if (!mounted) return;
      await _clearLocalSession();
      if (!mounted) return;
      _goToLogin();
    } on AuthApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage('Suppression du profil impossible');
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String actionLabel,
    required bool destructive,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          title: Text(title, style: AppTextStyles.headlineSmall),
          content: Text(message, style: AppTextStyles.bodyMedium),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: destructive
                    ? AppColors.error
                    : AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.buttonRadius),
                ),
              ),
              child: Text(actionLabel),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  void _close() {
    Navigator.of(context).pop(_user);
  }

  Future<void> _clearLocalSession() async {
    await _sessionStorage.clear();
    if (!mounted) return;
    await context.read<AuthState>().logout();
  }

  void _goToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AgriAppBar(
                  title: 'Profil',
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  onBack: _close,
                ),
                Expanded(
                  child: _isLoading
                      ? const AgriLoader()
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screenPadding,
                            AppSpacing.sm,
                            AppSpacing.screenPadding,
                            AppSpacing.xxl,
                          ),
                          children: [
                            _ProfileHeader(user: _user),
                            const SizedBox(height: AppSpacing.lg),
                            _ProfileInfoCard(
                              user: _user,
                              isSaving: _isSaving,
                              onEdit: _editField,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            _logoutButton(),
                            const SizedBox(height: AppSpacing.md),
                            _deleteButton(),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _logoutButton() {
    return AgriPillButton.outlined(
      label: 'Déconnexion',
      icon: Icons.logout,
      onPressed: _logout,
      height: 48,
    );
  }

  Widget _deleteButton() {
    // Bouton destructif : on garde la semantique rouge via un OutlinedButton
    // theme. AgriPillButton n'a pas (encore) de variante "danger".
    return OutlinedButton.icon(
      onPressed: _isDeleting ? null : _deleteProfile,
      icon: _isDeleting
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.delete_outline, size: 18),
      label: Text(_isDeleting ? 'Suppression…' : 'Supprimer le profil'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.error,
        side: const BorderSide(color: AppColors.error, width: 1.4),
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        textStyle: AppTextStyles.button,
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final initials = _initials(user);
    return AgriCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.primary,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName.isEmpty
                      ? 'Utilisateur AgriPilot'
                      : user.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _initials(AppUser user) {
    final parts = [
      user.prenom,
      user.nom,
    ].map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return 'AS';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }
}

class _ProfileInfoCard extends StatelessWidget {
  const _ProfileInfoCard({
    required this.user,
    required this.isSaving,
    required this.onEdit,
  });

  final AppUser user;
  final bool isSaving;
  final ValueChanged<_ProfileField> onEdit;

  @override
  Widget build(BuildContext context) {
    return AgriCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        children: [
          _ProfileInfoRow(
            field: _ProfileField.prenom,
            value: user.prenom,
            isSaving: isSaving,
            onEdit: onEdit,
          ),
          _ProfileInfoRow(
            field: _ProfileField.nom,
            value: user.nom,
            isSaving: isSaving,
            onEdit: onEdit,
          ),
          _ProfileInfoRow(
            field: _ProfileField.email,
            value: user.email,
            isSaving: isSaving,
            onEdit: onEdit,
          ),
          _ProfileInfoRow(
            field: _ProfileField.telephone,
            value: _fallback(user.telephone, 'Non renseigné'),
            isSaving: isSaving,
            onEdit: onEdit,
          ),
          _ProfileInfoRow(
            field: _ProfileField.adresse,
            value: _fallback(user.adresse, 'Non renseignée'),
            isSaving: isSaving,
            onEdit: onEdit,
          ),
          _ProfileInfoRow(
            field: _ProfileField.password,
            value: 'Changer le mot de passe',
            isSaving: isSaving,
            onEdit: onEdit,
            showDivider: false,
          ),
        ],
      ),
    );
  }

  static String _fallback(String? value, String fallback) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return fallback;
    return text;
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.field,
    required this.value,
    required this.isSaving,
    required this.onEdit,
    this.showDivider = true,
  });

  final _ProfileField field;
  final String value;
  final bool isSaving;
  final ValueChanged<_ProfileField> onEdit;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(field.icon, color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 80,
                child: Text(field.label, style: AppTextStyles.labelLarge),
              ),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppColors.text,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              IconButton(
                tooltip: 'Modifier ${field.label}',

                onPressed: isSaving ? null : () => onEdit(field),
                icon: Icon(
                  Icons.edit_outlined,
                  color: isSaving ? AppColors.disabled : AppColors.primary,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
        if (showDivider) const Divider(height: 1, color: AppColors.border),
      ],
    );
  }
}

class _ProfileEditResult {
  const _ProfileEditResult({
    required this.value,
    required this.currentPassword,
  });

  final String value;
  final String currentPassword;
}

enum _ProfileField {
  prenom,
  nom,
  email,
  telephone,
  adresse,
  password;

  String get label {
    switch (this) {
      case _ProfileField.prenom:
        return 'Prénom';
      case _ProfileField.nom:
        return 'Nom';
      case _ProfileField.email:
        return 'E-mail';
      case _ProfileField.telephone:
        return 'Téléphone';
      case _ProfileField.adresse:
        return 'Adresse';
      case _ProfileField.password:
        return 'Mot de passe';
    }
  }

  String get title =>
      isPassword ? 'Changer le mot de passe' : 'Modifier $label';
  String get inputLabel => isPassword ? 'Nouveau mot de passe' : label;
  bool get isPassword => this == _ProfileField.password;
  bool get requiredField =>
      this == _ProfileField.prenom ||
      this == _ProfileField.nom ||
      this == _ProfileField.email ||
      this == _ProfileField.password;
  int get maxLines => this == _ProfileField.adresse ? 2 : 1;

  TextInputType get keyboardType {
    switch (this) {
      case _ProfileField.email:
        return TextInputType.emailAddress;
      case _ProfileField.telephone:
        return TextInputType.phone;
      case _ProfileField.adresse:
        return TextInputType.streetAddress;
      default:
        return TextInputType.text;
    }
  }

  IconData get icon {
    switch (this) {
      case _ProfileField.prenom:
        return Icons.person_outline;
      case _ProfileField.nom:
        return Icons.badge_outlined;
      case _ProfileField.email:
        return Icons.email_outlined;
      case _ProfileField.telephone:
        return Icons.phone_outlined;
      case _ProfileField.adresse:
        return Icons.location_on_outlined;
      case _ProfileField.password:
        return Icons.lock_outline;
    }
  }

  String valueOf(AppUser user) {
    switch (this) {
      case _ProfileField.prenom:
        return user.prenom;
      case _ProfileField.nom:
        return user.nom;
      case _ProfileField.email:
        return user.email;
      case _ProfileField.telephone:
        return user.telephone ?? '';
      case _ProfileField.adresse:
        return user.adresse ?? '';
      case _ProfileField.password:
        return '';
    }
  }

  AppUser applyTo(AppUser user, String value) {
    switch (this) {
      case _ProfileField.prenom:
        return user.copyWith(prenom: value);
      case _ProfileField.nom:
        return user.copyWith(nom: value);
      case _ProfileField.email:
        return user.copyWith(email: value);
      case _ProfileField.telephone:
        return user.copyWith(telephone: value.isEmpty ? null : value);
      case _ProfileField.adresse:
        return user.copyWith(adresse: value.isEmpty ? null : value);
      case _ProfileField.password:
        return user;
    }
  }
}
