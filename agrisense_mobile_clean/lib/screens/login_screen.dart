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
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_text_field.dart';
import 'add_parcels_screen.dart';
import '../navigation/main_navigation_screen.dart';

import 'exploitation_form_screen.dart';
import 'register_screen.dart';
import 'startup_screen.dart';
import '../widgets/login_photo.dart';
import '../widgets/agri_fade.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.initialIdentifier, this.notice});

  final String? initialIdentifier;

  /// Affiché sous le titre, par exemple après une session expirée.
  final String? notice;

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

  bool _isLoading = false;
  bool _stayConnected = false;

  /// Les champs vides sont signalés après un premier envoi.
  bool _showProblems = false;
  String? _failure;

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
    _identifierController.addListener(_onTyping);
    _passwordController.addListener(_onTyping);
  }

  void _onTyping() {
    if (_showProblems || _failure != null) setState(() => _failure = null);
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_isLoading) return;
    final identifiant = _identifierController.text.trim();
    final password = _passwordController.text;

    if (identifiant.isEmpty || password.isEmpty) {
      setState(() => _showProblems = true);
      return;
    }

    setState(() {
      _isLoading = true;
      _failure = null;
    });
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
      _fail(error.message);
    } on ExploitationApiException catch (error) {
      _fail(error.message);
    } on ParcelleApiException catch (error) {
      _fail(error.message);
    } catch (e, st) {
      // Log detaille pour debug, message court pour l'utilisateur.
      debugPrint('LoginScreen._login unexpected error: $e\n$st');
      _fail(
        'Impossible de contacter le serveur. Vérifiez votre connexion, puis réessayez.',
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
      return _replaceWith(ExploitationFormScreen(user: user));
    }

    final exploitation = CreatedExploitation.fromJson(exploitations.first);
    final rows = await _parcelleApi.findByExploitation(exploitation.id);
    if (!mounted) return;
    final parcels = rows.map(FarmParcel.fromBackend).whereType<FarmParcel>();
    // Une inscription interrompue reprend à la première parcelle à remplir.
    final isUnfinished =
        parcels.isEmpty || parcels.any((parcel) => !parcel.details.isComplete);
    _replaceWith(
      isUnfinished
          ? AddParcelsScreen(
              user: user,
              exploitation: exploitation,
              isSignUp: true,
            )
          : MainNavigationScreen(user: user, exploitation: exploitation),
    );
  }

  void _fail(String message) {
    if (mounted) setState(() => _failure = message);
  }

  void _replaceWith(Widget screen) =>
      Navigator.of(context).pushReplacement(AgriFadeRoute(screen));

  String? _missing(TextEditingController controller, String message) =>
      _showProblems && controller.text.trim().isEmpty ? message : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: AuthLayout(
        title: 'Connexion',
        subtitle: widget.notice,
        photo: (wide) => LoginPhoto(wide: wide),
        onHome: () => _replaceWith(const StartupScreen()),
        children: [
          AuthTextField(
            controller: _identifierController,
            label: 'E-mail ou téléphone',
            error: _missing(
              _identifierController,
              'Indiquez votre e-mail ou votre numéro de téléphone',
            ),
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
          ),
          const SizedBox(height: 16),
          AuthPasswordField(
            controller: _passwordController,
            error: _missing(_passwordController, 'Indiquez votre mot de passe'),
            onSubmitted: (_) => _login(),
          ),
          const SizedBox(height: 12),
          _StayConnectedOption(
            value: _stayConnected,
            onChanged: _isLoading
                ? null
                : (value) => setState(() => _stayConnected = value),
          ),
          AuthFormError(_failure),
          const SizedBox(height: 16),
          AuthSubmitButton(
            label: 'Se connecter',
            isLoading: _isLoading,
            onPressed: _login,
          ),
          const SizedBox(height: 12),
          AuthSwitch(
            question: 'Pas encore de compte ?',
            action: 'Créer un compte',
            onTap: () => _replaceWith(const RegisterScreen()),
          ),
        ],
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
    final phone = AppSpacing.isPhone(context);
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: enabled ? () => onChanged?.call(!value) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Transform.translate(
              // La case s'aligne sur le bord des champs.
              offset: Offset(phone ? -5 : 0, 0),
              child: SizedBox.square(
                dimension: 28,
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
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Rester connecté',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: enabled ? AppColors.text : AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
