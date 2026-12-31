import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/country.dart';
import '../services/auth_api.dart';
import '../utils/contact_validation.dart';
import '../utils/form_input.dart';
import '../widgets/agri_form.dart';
import '../widgets/agri_form_page.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/auth_text_field.dart';

/// Toutes les informations du compte à la fois : le mot de passe n'est demandé
/// qu'une seule fois.
///
/// Renvoie le compte mis à jour.
class ProfileFormScreen extends StatefulWidget {
  const ProfileFormScreen({super.key, required this.user, this.api});

  final AppUser user;
  final AuthApi? api;

  @override
  State<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends State<ProfileFormScreen> {
  late final _api = widget.api ?? AuthApi();
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.user.prenom);
  late final _lastName = TextEditingController(text: widget.user.nom);
  late final _email = TextEditingController(text: widget.user.email);
  late final _phone = TextEditingController(text: widget.user.telephone);
  late final _address = TextEditingController(text: widget.user.adresse);
  final _password = TextEditingController();
  late Country _country = widget.user.country;
  bool _isSaving = false;

  @override
  void dispose() {
    for (final controller in [
      _firstName,
      _lastName,
      _email,
      _phone,
      _address,
      _password,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !validateForm(_formKey)) return;
    final phone = typedText(_phone.text);
    setState(() => _isSaving = true);
    try {
      final updated = await _api.updateProfile(
        userId: widget.user.id,
        currentEmail: widget.user.email,
        currentPassword: _password.text,
        nom: _lastName.text.trim(),
        prenom: _firstName.text.trim(),
        email: _email.text.trim(),
        phone: phone == null
            ? null
            : ContactValidation.normalizePhone(phone, country: _country),
        address: typedText(_address.text),
        country: _country,
      );
      Country.current = updated.country;
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Informations enregistrées.',
        type: AgriSnackType.success,
      );
      Navigator.of(context).pop(updated);
    } on AuthApiException catch (error) {
      _fail(error.message);
    } catch (_) {
      _fail('Enregistrement impossible. Vérifiez la connexion et réessayez.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    AgriSnackBar.show(context, message, type: AgriSnackType.error);
  }

  @override
  Widget build(BuildContext context) {
    return AgriFormPage(
      title: 'Mes informations',
      formKey: _formKey,
      action: FilledButton(
        onPressed: _isSaving ? null : _save,
        child: Text(_isSaving ? 'Enregistrement…' : 'Enregistrer'),
      ),
      children: [
        AgriFormSection(
          title: 'Vous',
          children: [
            AgriFieldRow([
              AgriTextField(
                controller: _firstName,
                label: 'Prénom',
                validator: checkRequired,
              ),
              AgriTextField(
                controller: _lastName,
                label: 'Nom',
                validator: checkRequired,
              ),
            ]),
            AgriTextField(
              controller: _email,
              label: 'E-mail',
              keyboardType: TextInputType.emailAddress,
              validator: (value) => ContactValidation.isValidEmail(value ?? '')
                  ? null
                  : 'Indiquez une adresse complète, par exemple nom@email.com',
            ),
            AgriTextField(
              controller: _phone,
              label: 'Téléphone',
              hint: _country.phoneExample,
              optional: true,
              keyboardType: TextInputType.phone,
              validator: (value) => typedText(value ?? '') == null
                  ? null
                  : ContactValidation.phoneProblem(value!, _country),
            ),
          ],
        ),
        AgriFormSection(
          title: 'Votre exploitation',
          children: [
            if (Country.offered.length > 1)
              AgriChoices<Country>(
                label: 'Pays',
                value: _country,
                options: {
                  for (final country in Country.offered) country: country.label,
                },
                helper: _country == widget.user.country
                    ? null
                    : 'Les montants s’afficheront en ${_country.currency}. Ceux déjà saisis ne sont pas convertis.',
                onChanged: (country) => setState(() => _country = country),
              ),
            AgriTextField(
              controller: _address,
              label: 'Adresse',
              optional: true,
              maxLines: 2,
              keyboardType: TextInputType.streetAddress,
            ),
          ],
        ),
        AgriFormSection(
          title: 'Confirmer que c’est vous',
          children: [
            AgriCheckedField(
              check: () => _password.text.isEmpty
                  ? 'Indiquez votre mot de passe actuel'
                  : null,
              builder: (error) => AuthPasswordField(
                controller: _password,
                label: 'Mot de passe actuel',
                error: error,
                onSubmitted: (_) => _save(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
