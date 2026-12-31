import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../services/app_session_storage.dart';
import '../services/auth_api.dart';
import '../state/auth_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/contact_validation.dart';
import '../widgets/auth_layout.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/legal_sheet.dart';
import 'exploitation_form_screen.dart';
import 'login_screen.dart';
import 'startup_screen.dart';
import '../widgets/parcel_setup/setup_layout.dart';
import '../widgets/sign_up_photo.dart';
import '../models/country.dart';
import '../widgets/agri_form.dart';
import '../widgets/agri_fade.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  static const _shortestPassword = 8;

  final _api = AuthApi();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController(
    text: '${Country.ofDevice().dialCode} ',
  );
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  Country _country = Country.ofDevice();
  bool _acceptedTerms = false;
  bool _isLoading = false;

  /// Les erreurs s'affichent après un premier envoi, puis suivent la saisie.
  bool _showProblems = false;
  String? _failure;

  List<TextEditingController> get _controllers => [
    _fullNameController,
    _phoneController,
    _emailController,
    _passwordController,
  ];

  @override
  void initState() {
    super.initState();
    for (final controller in _controllers) {
      controller.addListener(_onTyping);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onTyping() => setState(() => _failure = null);

  /// L'indicatif suit le pays, sans toucher au numéro déjà écrit.
  void _chooseCountry(Country country) {
    final typed = _phoneController.text;
    final previous = _country.dialCode;
    setState(() => _country = country);
    if (typed.startsWith(previous)) {
      _phoneController.text =
          country.dialCode + typed.substring(previous.length);
    }
  }

  String? get _nameProblem => _fullNameController.text.trim().isEmpty
      ? 'Indiquez votre nom et votre prénom'
      : null;

  String? get _phoneProblem =>
      ContactValidation.phoneProblem(_phoneController.text, _country);

  String? get _emailProblem =>
      ContactValidation.isValidEmail(_emailController.text.trim())
      ? null
      : 'Indiquez une adresse complète, par exemple nom@email.com';

  String? get _passwordProblem {
    final missing = _shortestPassword - _passwordController.text.length;
    if (missing <= 0) return null;
    if (missing == _shortestPassword) return 'Choisissez un mot de passe';
    return missing == 1
        ? 'Il manque 1 caractère'
        : 'Il manque $missing caractères';
  }

  List<String?> get _problems => [
    _nameProblem,
    _phoneProblem,
    _emailProblem,
    _passwordProblem,
  ];

  String? _shown(String? problem) => _showProblems ? problem : null;

  Future<void> _register() async {
    if (_isLoading) return;
    if (!_acceptedTerms || _problems.any((problem) => problem != null)) {
      setState(() => _showProblems = true);
      return;
    }

    setState(() {
      _isLoading = true;
      _failure = null;
    });
    try {
      final user = await _api.register(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        phone: ContactValidation.normalizePhone(
          _phoneController.text,
          country: _country,
        ),
        password: _passwordController.text,
        country: _country,
      );
      TextInput.finishAutofillContext(shouldSave: true);
      await AppSessionStorage().setStayConnectedPreference(false);
      if (!mounted) return;
      await context.read<AuthState>().applyLoginResponse(
        user,
        persistToken: false,
      );
      if (!mounted) return;
      final appUser = AppUser.fromJson(user);
      _replaceWith(ExploitationFormScreen(user: appUser));
    } on AuthApiException catch (error) {
      if (mounted) setState(() => _failure = error.message);
    } catch (e, st) {
      debugPrint('RegisterScreen unexpected error: $e\n$st');
      if (!mounted) return;
      setState(
        () => _failure =
            'Impossible de contacter le serveur. Vérifiez votre connexion, puis réessayez.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _replaceWith(Widget screen) =>
      Navigator.of(context).pushReplacement(AgriFadeRoute(screen));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: AuthLayout(
        title: 'Créer un compte',
        lead: Align(
          alignment: Alignment.centerLeft,
          child: SetupSteps(
            current: 0,
            // Sur un très petit écran, seule l'étape en cours garde son nom.
            showLabels:
                MediaQuery.sizeOf(context).width >=
                MediaQuery.textScalerOf(context).scale(345),
          ),
        ),
        photo: (wide) => SignUpPhoto(
          wide: wide,
          owner: _fullNameController.text,
          sides: [
            ('Nom', _nameProblem == null),
            ('Téléphone', _phoneProblem == null),
            ('E-mail', _emailProblem == null),
            ('Mot de passe', _passwordProblem == null),
          ],
        ),
        onHome: () => _replaceWith(const StartupScreen()),
        children: [
          if (Country.offered.length > 1) ...[
            _CountryChoice(value: _country, onChanged: _chooseCountry),
            const SizedBox(height: 16),
          ],
          AuthTextField(
            controller: _fullNameController,
            label: 'Nom et prénom',
            error: _shown(_nameProblem),
            isValid: _nameProblem == null,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
          ),
          const SizedBox(height: 16),
          AuthTextField(
            controller: _phoneController,
            label: 'Numéro de téléphone',
            error: _shown(_phoneProblem),
            isValid: _phoneProblem == null,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.telephoneNumber],
          ),
          const SizedBox(height: 16),
          AuthTextField(
            controller: _emailController,
            label: 'E-mail',
            error: _shown(_emailProblem),
            isValid: _emailProblem == null,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email, AutofillHints.username],
          ),
          const SizedBox(height: 16),
          AuthPasswordField(
            controller: _passwordController,
            isNew: true,
            helper: _passwordController.text.isEmpty
                ? '$_shortestPassword caractères au minimum'
                : _passwordProblem ?? 'Longueur suffisante',
            error: _shown(_passwordProblem),
            onSubmitted: (_) => _register(),
          ),
          const SizedBox(height: 12),
          _TermsOption(
            value: _acceptedTerms,
            missing: _showProblems && !_acceptedTerms,
            onChanged: (value) => setState(() => _acceptedTerms = value),
          ),
          AuthFormError(_failure),
          const SizedBox(height: 16),
          AuthSubmitButton(
            label: 'Créer mon compte',
            isLoading: _isLoading,
            onPressed: _register,
          ),
          const SizedBox(height: 12),
          AuthSwitch(
            question: 'Déjà un compte ?',
            action: 'Se connecter',
            onTap: () => _replaceWith(const LoginScreen()),
          ),
        ],
      ),
    );
  }
}

/// Le pays règle la monnaie, les cultures proposées et le numéro.
class _CountryChoice extends StatelessWidget {
  const _CountryChoice({required this.value, required this.onChanged});

  final Country value;
  final ValueChanged<Country> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Pays de l’exploitation',
      container: true,
      explicitChildNodes: true,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 6,
        children: [
          const ExcludeSemantics(
            child: Text(
              'Pays de l’exploitation',
              style: AppTextStyles.titleSmall,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              for (final country in Country.offered)
                AgriChoice(
                  label: country.label,
                  isSelected: country == value,
                  onTap: () => onChanged(country),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TermsOption extends StatelessWidget {
  const _TermsOption({
    required this.value,
    required this.missing,
    required this.onChanged,
  });

  final bool value;
  final bool missing;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Transform.translate(
          // La case s'aligne sur le bord des champs, pas sa zone de toucher.
          offset: Offset(AppSpacing.isPhone(context) ? -11 : 0, 0),
          child: CheckboxListTile(
            value: value,
            isError: missing,
            onChanged: (checked) => onChanged(checked ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            horizontalTitleGap: 6,
            title: const LegalConsentText(),
          ),
        ),
        if (missing)
          Text(
            'Cochez cette case pour créer le compte',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
          ),
      ],
    );
  }
}
