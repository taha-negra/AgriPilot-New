import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/auth_api.dart';
import 'agri_form.dart';
import 'agri_notice.dart';
import 'agri_sheet.dart';
import 'auth_text_field.dart';

/// Changer le mot de passe. Renvoie `true` quand c'est fait.
class PasswordChangeSheet extends StatefulWidget {
  const PasswordChangeSheet({super.key, required this.user, required this.api});

  final AppUser user;
  final AuthApi api;

  @override
  State<PasswordChangeSheet> createState() => _PasswordChangeSheetState();
}

class _PasswordChangeSheetState extends State<PasswordChangeSheet> {
  static const _shortest = 8;

  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _isSaving = false;
  String? _failure;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !validateForm(_formKey)) return;
    final user = widget.user;
    setState(() {
      _isSaving = true;
      _failure = null;
    });
    String? failure;
    try {
      await widget.api.updateProfile(
        userId: user.id,
        currentEmail: user.email,
        currentPassword: _current.text,
        nom: user.nom,
        prenom: user.prenom,
        email: user.email,
        phone: user.telephone,
        address: user.adresse,
        country: user.country,
        newPassword: _next.text,
      );
    } on AuthApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'Changement impossible. Vérifiez la connexion et réessayez.';
    }
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isSaving = false;
        _failure = failure;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: AgriSheet(
        title: 'Changer le mot de passe',
        action: FilledButton(
          onPressed: _isSaving ? null : _save,
          child: Text(_isSaving ? 'Enregistrement…' : 'Changer'),
        ),
        children: [
          AgriCheckedField(
            check: () => _current.text.isEmpty
                ? 'Indiquez votre mot de passe actuel'
                : null,
            builder: (error) => AuthPasswordField(
              controller: _current,
              label: 'Mot de passe actuel',
              error: error,
            ),
          ),
          AgriCheckedField(
            check: () => _next.text.trim().length < _shortest
                ? 'Choisissez au moins $_shortest caractères'
                : null,
            builder: (error) => AuthPasswordField(
              controller: _next,
              label: 'Nouveau mot de passe',
              helper: 'Au moins $_shortest caractères',
              error: error,
              isNew: true,
              onSubmitted: (_) => _save(),
            ),
          ),
          if (_failure case final failure?)
            AgriNotice(failure, tone: AgriNoticeTone.error),
        ],
      ),
    );
  }
}
