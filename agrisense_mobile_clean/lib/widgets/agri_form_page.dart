import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'agri_app_bar.dart';
import 'agri_page_body.dart';
import 'confirm_dialog.dart';
import 'edit_scope.dart';

/// Page de saisie : les questions défilent, l'action reste visible en bas.
/// Quitter avec une saisie en cours demande confirmation.
class AgriFormPage extends StatefulWidget {
  const AgriFormPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.formKey,
    required this.children,
    required this.action,
    this.summary,
    this.placeholder,
    this.hasChanges = false,
    this.keepsDraft = false,
  });

  final String title;
  final String? subtitle;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;

  /// Bouton d'enregistrement.
  final Widget action;

  /// Résultat de la saisie, à gauche du bouton : un total, par exemple.
  final Widget? summary;

  /// Remplace les questions pendant le chargement, ou s'il a échoué.
  final Widget? placeholder;

  /// Réponses changées en dehors des champs : une parcelle choisie, une ligne
  /// ajoutée.
  final bool hasChanges;

  /// La saisie est gardée en brouillon : quitter ne fait rien perdre.
  final bool keepsDraft;

  @override
  State<AgriFormPage> createState() => _AgriFormPageState();
}

class _AgriFormPageState extends State<AgriFormPage> {
  bool _isEdited = false;

  Future<void> _askBeforeLeaving() async {
    final leaves = await showConfirmDialog(
      context,
      title: 'Quitter sans enregistrer ?',
      message: 'Ce que vous venez de saisir sera perdu.',
      confirmLabel: 'Quitter',
      cancelLabel: 'Continuer la saisie',
    );
    if (leaves == true && mounted) Navigator.of(context).pop();
  }

  /// Pas de liste paresseuse : tous les champs doivent exister pour être
  /// vérifiés au moment d'enregistrer.
  Widget _questions() {
    return SingleChildScrollView(
      padding: AppSpacing.page,
      child: Form(
        key: widget.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 32,
          children: widget.children,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = widget.placeholder;
    return PopScope<Object?>(
      canPop: widget.keepsDraft || (!_isEdited && !widget.hasChanges),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askBeforeLeaving();
      },
      child: EditScope(
        onEdited: () {
          if (!_isEdited) setState(() => _isEdited = true);
        },
        child: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeBottom: placeholder == null,
                  child: AgriPageBody.form(
                    child: Column(
                      children: [
                        AgriAppBar(
                          title: widget.title,
                          subtitle: widget.subtitle,
                        ),
                        Expanded(
                          child: placeholder != null
                              ? ListView(
                                  padding: AppSpacing.page,
                                  children: [placeholder],
                                )
                              : _questions(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (placeholder == null)
                _ActionBar(summary: widget.summary, action: widget.action),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.summary, required this.action});

  final Widget? summary;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: AgriPageWidth(
          maxWidth: AppSpacing.formWidth,
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            child: Row(
              spacing: 16,
              children: [
                if (summary != null) Expanded(child: summary!),
                Expanded(child: action),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
