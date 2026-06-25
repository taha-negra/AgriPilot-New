import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/auth_api.dart';
import '../services/app_session_storage.dart';
import '../services/exploitation_api.dart';
import '../services/login_memory.dart';
import '../services/parcelle_api.dart';
import '../state/auth_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_text_field.dart';
import 'add_parcels_screen.dart';
import '../navigation/main_navigation_screen.dart';

import 'location_permission_screen.dart';
import 'onboarding_step_screen.dart';
import 'parcel_details_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialIdentifier});

  final String? initialIdentifier;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _api = AuthApi();
  final _exploitationApi = ExploitationApi();
  final _parcelleApi = ParcelleApi();
  final _loginMemory = LoginMemory();
  final _sessionStorage = AppSessionStorage();
  late final TextEditingController _identifierController;
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  bool _stayConnected = false;

  @override
  void initState() {
    super.initState();
    _identifierController = TextEditingController(
      text: widget.initialIdentifier ?? '',
    );
    // Si aucun identifiant explicite n'est passe, on tente de pre-remplir
    // avec le dernier identifiant utilise (memorise localement).
    if ((widget.initialIdentifier ?? '').isEmpty) {
      _loginMemory.readLastIdentifier().then((value) {
        if (!mounted || value == null) return;
        if (_identifierController.text.isEmpty) {
          _identifierController.text = value;
        }
      });
    }
    _sessionStorage.readStayConnectedPreference().then((value) {
      if (!mounted) return;
      setState(() => _stayConnected = value);
    });
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final identifiant = _identifierController.text.trim();
    final password = _passwordController.text;

    if (identifiant.isEmpty || password.isEmpty) {
      _showMessage('Veuillez remplir tous les champs');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final user = await _api.login(
        identifiant: identifiant,
        password: password,
      );
      TextInput.finishAutofillContext(shouldSave: true);
      // Memorise l'identifiant pour le prochain demarrage (uniquement quand
      // le login est reussi). Best-effort, ne bloque pas si echec.
      unawaited(_loginMemory.saveLastIdentifier(identifiant));
      await _sessionStorage.setStayConnectedPreference(_stayConnected);
      if (!mounted) return;
      // Stocke l'utilisateur courant + JWT dans AuthState (Provider).
      await context.read<AuthState>().applyLoginResponse(
        user,
        persistToken: _stayConnected,
      );
      final appUser = AppUser.fromJson(user);
      await _openNextScreen(appUser);
    } on AuthApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } on ExploitationApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } on ParcelleApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (e, st) {
      // Log detaille pour debug, message court pour l'utilisateur.
      debugPrint('LoginScreen._login unexpected error: $e\n$st');
      if (!mounted) return;
      _showMessage(
        'Impossible de contacter le serveur. Verifiez que le backend est demarre.',
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openNextScreen(AppUser user) async {
    final exploitations = await _exploitationApi.findByExploitant(user.id);
    if (!mounted) return;

    if (exploitations.isEmpty) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingStepIntroScreen(
            stepLabel: 'Inscription a finaliser',
            title: 'Reprendre la localisation',
            message:
                'Votre compte existe deja. Il reste a localiser l exploitation pour terminer l inscription.',
            icon: Icons.location_on_outlined,
            items: const [
              'Choisissez une position approximative ou precise de la ferme.',
              'Vous pourrez continuer ensuite avec la fiche exploitation.',
              'Aucune information deja saisie dans votre compte ne sera perdue.',
            ],
            buttonLabel: 'Continuer',
            destinationBuilder: (_) => LocationPermissionScreen(user: user),
          ),
        ),
      );
      return;
    }

    final exploitation = CreatedExploitation.fromJson(exploitations.first);
    final parcelRows = await _parcelleApi.findByExploitation(exploitation.id);
    if (!mounted) return;

    final parcels = parcelRows
        .map(FarmParcel.fromBackend)
        .whereType<FarmParcel>()
        .toList();
    final expectedParcelCount = exploitation.parcelCount <= 0
        ? 1
        : exploitation.parcelCount;
    if (parcels.length < expectedParcelCount) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingStepIntroScreen(
            stepLabel: 'Inscription a finaliser',
            title: 'Ajouter les parcelles manquantes',
            message:
                'Votre exploitation est creee. Il reste a dessiner les parcelles prevues.',
            icon: Icons.polyline_outlined,
            items: const [
              'Dessinez les parcelles manquantes sur la carte.',
              'Les parcelles deja enregistrees seront conservees.',
              'Vous pourrez verifier les formes avant de saisir les cultures.',
            ],
            buttonLabel: 'Continuer',
            destinationBuilder: (_) => AddParcelsScreen(
              user: user,
              exploitation: exploitation,
              showCompletionMessage: true,
            ),
          ),
        ),
      );
      return;
    }

    final incompleteParcels = parcels
        .where((parcel) => !parcel.details.isComplete)
        .toList();
    if (incompleteParcels.isNotEmpty) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingStepIntroScreen(
            stepLabel: 'Inscription a finaliser',
            title: 'Completer les cultures',
            message:
                'Vos parcelles existent déjà. Il reste à compléter les données agronomiques.',
            icon: Icons.spa_outlined,
            items: const [
              'Renseignez la culture et la variete de chaque parcelle.',
              'Completez le sol, l irrigation et le precedent cultural.',
              'Vous pouvez naviguer entre les parcelles avec les fleches.',
            ],
            buttonLabel: 'Continuer',
            destinationBuilder: (_) => ParcelDetailsScreen(
              user: user,
              exploitation: exploitation,
              parcels: incompleteParcels,
              showCompletionMessage: true,
            ),
          ),
        ),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            MainNavigationScreen(user: user, exploitation: exploitation),
      ),
    );
  }

  void _openRegister() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RegisterScreen()));
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AuthHeader(),
            Expanded(
              child: AutofillGroup(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(35, 2, 35, 24),
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/brand/agripilot_wordmark.png',
                            width: 220,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.high,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Pilotez votre exploitation, maîtrisez votre rentabilité',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Bienvenue',
                      style: AppTextStyles.headlineMedium.copyWith(
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Connectez-vous à votre compte',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AuthTextField(
                      controller: _identifierController,
                      label: "E-mail ou nom d’utilisateur",
                      hint: 'exemple@email.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.username,
                        AutofillHints.email,
                      ],
                      prefix: const Icon(
                        Icons.person_outline,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 18),
                    AuthTextField(
                      controller: _passwordController,
                      label: 'Mot de passe',
                      hint: '***************',
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      prefix: const Icon(
                        Icons.lock_outline,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                      onSubmitted: (_) {
                        if (!_isLoading) {
                          _login();
                        }
                      },
                      suffixIcon: IconButton(
                        color: AppColors.primaryDark,
                        onPressed: () {
                          setState(() => _obscurePassword = !_obscurePassword);
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _StayConnectedOption(
                      value: _stayConnected,
                      onChanged: _isLoading
                          ? null
                          : (value) {
                              setState(() => _stayConnected = value);
                            },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => _showMessage(
                          'La récupération du mot de passe sera ajoutée plus tard',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primaryDark,
                        ),
                        child: Text(
                          'Mot de passe oublié ?',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primaryDark,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    SizedBox(
                      height: 55,
                      child: FilledButton(
                        onPressed: _isLoading ? null : _login,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Connexion'),
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Center(
                      child: Text(
                        "Vous n’avez pas de compte ?",
                        style: TextStyle(
                          color: Color(0xFFB3B6B5),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: _openRegister,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.primaryDark,
                        ),
                        child: const Text(
                          'Inscrivez-vous',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StayConnectedOption extends StatelessWidget {
  const _StayConnectedOption({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: enabled ? () => onChanged?.call(!value) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: Checkbox(
                value: value,
                onChanged: enabled
                    ? (checked) => onChanged?.call(checked ?? false)
                    : null,
                activeColor: AppColors.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Rester connecté',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelMedium.copyWith(
                  color: enabled ? AppColors.text : AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
