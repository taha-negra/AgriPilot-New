import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../services/auth_api.dart';
import '../theme/app_colors.dart';
import '../utils/contact_validation.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/auth_header.dart';
import '../widgets/auth_text_field.dart';
import 'login_screen.dart';
import 'location_permission_screen.dart';
import 'onboarding_step_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _api = AuthApi();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController(text: '+212');
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final phone = ContactValidation.normalizeMoroccanPhone(
      _phoneController.text,
    );
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (fullName.isEmpty ||
        email.isEmpty ||
        phone.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      _showMessage('Veuillez remplir tous les champs');
      return;
    }
    if (password.length < 4) {
      _showMessage('Le mot de passe doit contenir au moins 4 caractères');
      return;
    }
    if (!ContactValidation.isValidEmail(email)) {
      _showMessage('Veuillez saisir un e-mail valide');
      return;
    }
    if (!ContactValidation.isValidMoroccanPhone(phone)) {
      _showMessage('Veuillez saisir un numéro valide');
      return;
    }
    if (password != confirmPassword) {
      _showMessage('Les mots de passe ne correspondent pas');
      return;
    }
    if (!_acceptedTerms) {
      _showMessage("Veuillez accepter les conditions d’utilisation");
      return;
    }

    setState(() => _isLoading = true);
    try {
      final user = await _api.register(
        fullName: fullName,
        email: email,
        phone: phone,
        password: password,
      );
      TextInput.finishAutofillContext(shouldSave: true);
      if (!mounted) return;
      final appUser = AppUser.fromJson(user);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingStepIntroScreen(
            stepLabel: 'Etape 1 sur 5',
            title: 'Localiser votre exploitation',
            message:
                'La prochaine etape sert a centrer la carte et preparer le dessin de vos parcelles.',
            icon: Icons.location_on_outlined,
            items: const [
              'Vous pouvez autoriser la position du telephone ou choisir manuellement.',
              'La position sert seulement a faciliter le placement de la ferme.',
              'Vous pourrez encore corriger les coordonnees dans le formulaire.',
            ],
            buttonLabel: 'Continuer vers la localisation',
            destinationBuilder: (_) => LocationPermissionScreen(user: appUser),
          ),
        ),
      );
    } on AuthApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (e, st) {
      debugPrint('RegisterScreen unexpected error: $e\n$st');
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

  void _openLogin() {
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const AuthHeader(),
            Expanded(
              child: AutofillGroup(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(34, 0, 34, 20),
                  children: [
                    const Center(
                      child: Text(
                        'Inscription',
                        style: TextStyle(
                          color: AppColors.text,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                          height: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    AuthTextField(
                      controller: _fullNameController,
                      label: 'Nom et prénom',
                      hint: 'Saisissez votre nom complet',
                      keyboardType: TextInputType.name,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.name],
                      prefix: const Icon(
                        Icons.person_outline,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 15),
                    AuthTextField(
                      controller: _phoneController,
                      label: 'Numéro de téléphone',
                      hint: '+212',
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.telephoneNumber],
                      prefix: const Icon(
                        Icons.phone_outlined,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 15),
                    AuthTextField(
                      controller: _emailController,
                      label: 'E-mail',
                      hint: 'Entrez votre e-mail',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [
                        AutofillHints.email,
                        AutofillHints.username,
                      ],
                      prefix: const Icon(
                        Icons.email_outlined,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 15),
                    AuthTextField(
                      controller: _passwordController,
                      label: 'Mot de passe',
                      hint: 'Entrez votre mot de passe',
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.newPassword],
                      prefix: const Icon(
                        Icons.lock_outline,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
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
                    const SizedBox(height: 15),
                    AuthTextField(
                      controller: _confirmPasswordController,
                      label: 'Confirmer le mot de passe',
                      hint: 'Confirmez votre mot de passe',
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.newPassword],
                      prefix: const Icon(
                        Icons.lock_outline,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                      suffixIcon: IconButton(
                        color: AppColors.primaryDark,
                        onPressed: () {
                          setState(
                            () => _obscureConfirmPassword =
                                !_obscureConfirmPassword,
                          );
                        },
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                        ),
                      ),
                      onSubmitted: (_) {
                        if (!_isLoading) {
                          _register();
                        }
                      },
                    ),
                    const SizedBox(height: 15),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 26,
                          height: 26,
                          child: Checkbox(
                            value: _acceptedTerms,
                            onChanged: (value) {
                              setState(() => _acceptedTerms = value ?? false);
                            },
                            side: const BorderSide(
                              color: AppColors.fieldBorder,
                            ),
                            activeColor: AppColors.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: RichText(
                            text: const TextSpan(
                              style: TextStyle(
                                color: AppColors.muted,
                                fontSize: 10,
                                height: 1.25,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      "En vous inscrivant, vous acceptez nos ",
                                ),
                                TextSpan(
                                  text: "conditions d'utilisation",
                                  style: TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                TextSpan(text: ' et notre '),
                                TextSpan(
                                  text: 'politique de confidentialité',
                                  style: TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 15),
                    SizedBox(
                      height: 51,
                      child: FilledButton(
                        onPressed: _isLoading ? null : _register,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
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
                            : const Text('Inscription'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Vous avez déjà un compte ?',
                          style: TextStyle(
                            color: Color(0xFFB3B6B5),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        TextButton(
                          onPressed: _openLogin,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,

                            padding: const EdgeInsets.symmetric(horizontal: 2),
                          ),
                          child: const Text(
                            'Connectez-vous',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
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
