import 'package:flutter/material.dart';

import '../../models/country.dart';
import '../../models/worker_roles.dart';
import '../../services/main_oeuvre_api.dart';
import '../../services/photo_picker.dart';
import '../../utils/contact_validation.dart';
import '../../utils/form_input.dart';
import '../../utils/format_helpers.dart';
import '../../utils/json_read.dart';
import '../agri_form.dart';
import '../agri_panel.dart';
import '../agri_pill_button.dart';
import '../agri_sheet.dart';
import '../agri_snackbar.dart';
import '../edit_scope.dart';
import '../form_draft.dart';
import 'worker_avatar.dart';

/// Ajout ou correction d'un ouvrier permanent. Renvoie `true` une fois
/// enregistré.
class WorkerForm extends StatefulWidget {
  const WorkerForm({super.key, required this.exploitationId, this.worker});

  final int exploitationId;
  final WorkforcePerson? worker;

  @override
  State<WorkerForm> createState() => _WorkerFormState();
}

class _WorkerFormState extends State<WorkerForm> with FormDraft {
  final _form = GlobalKey<FormState>();
  final _api = MainOeuvreApi();

  final _name = TextEditingController();
  final _firstName = TextEditingController();
  final _phone = TextEditingController();
  final _customRole = TextEditingController();
  final _socialNumber = TextEditingController();
  final _salary = TextEditingController();
  final _contributions = TextEditingController();
  final _monthlyHours = TextEditingController();
  final _hourlyCost = TextEditingController();
  final _remark = TextEditingController();

  String _category = 'ouvriers_non_qualifies_saisonniers';
  String _role = 'Ouvrier agricole polyvalent';
  bool _isDeclared = false;
  bool _setsHourlyCost = false;
  DateTime? _startDate;
  DateTime? _affiliationDate;
  String? _photoUrl;
  bool _isPickingPhoto = false;
  bool _isSaving = false;

  static String get _socialBody => Country.current.socialBody;

  @override
  void initState() {
    super.initState();
    final worker = widget.worker;
    _monthlyHours.text = numberInput(
      worker?.monthlyHours ?? Country.current.monthlyHours,
    );
    if (worker != null) _fillFrom(worker);
    startDraft();
  }

  void _fillFrom(WorkforcePerson worker) {
    _name.text = worker.name;
    _firstName.text = worker.firstName ?? '';
    _phone.text = worker.phone ?? '';
    final role = worker.role ?? '';
    _category = worker.category ?? categoryOfRole(role) ?? _category;
    final roles = workerRoles(_category);
    if (roles.containsKey(role)) {
      _role = role;
    } else {
      _role = role.isEmpty ? roles.keys.first : 'Autre';
      _customRole.text = role;
    }
    _isDeclared = worker.declaredCnss ?? false;
    _socialNumber.text = worker.cnssNumber ?? '';
    _startDate = readDate(worker.startDate);
    _affiliationDate = readDate(worker.cnssAffiliationDate);
    _salary.text = numberInput(worker.monthlySalary);
    _contributions.text = numberInput(worker.monthlySocialContributions);
    _setsHourlyCost = worker.hourlyCostMode == 'personnalise';
    _hourlyCost.text = numberInput(worker.customHourlyCost);
    _remark.text = worker.remark ?? '';
    _photoUrl = worker.photoUrl;
  }

  @override
  void dispose() {
    // Le brouillon s'écrit d'abord : il lit encore les champs.
    final fields = draftFields.values.toList();
    super.dispose();
    for (final field in fields) {
      field.dispose();
    }
  }

  // --- Brouillon -----------------------------------------------------------

  @override
  String? get draftKey => widget.worker == null
      ? 'workforce.${widget.exploitationId}.permanent'
      : null;

  @override
  Map<String, TextEditingController> get draftFields => {
    'name': _name,
    'firstName': _firstName,
    'phone': _phone,
    'functionOther': _customRole,
    'cnssNumber': _socialNumber,
    'salary': _salary,
    'socialContributions': _contributions,
    'monthlyHours': _monthlyHours,
    'hourly': _hourlyCost,
    'remark': _remark,
  };

  @override
  Map<String, Object?> get draftChoices => {
    'categoryValue': _category,
    'functionValue': _role,
    'costMode': _setsHourlyCost ? 'personnalise' : 'automatique',
    'declaredCnss': _isDeclared,
    'startDate': _startDate?.toIso8601String(),
    'cnssAffiliationDate': _affiliationDate?.toIso8601String(),
    'photoUrl': _photoUrl,
  };

  @override
  void restoreChoices(Map<String, dynamic> choices) {
    final category = '${choices['categoryValue']}';
    if (workerCategories.containsKey(category)) _category = category;
    final roles = workerRoles(_category);
    final role = '${choices['functionValue']}';
    _role = roles.containsKey(role) ? role : roles.keys.first;
    _setsHourlyCost = choices['costMode'] == 'personnalise';
    _isDeclared = readBool(choices['declaredCnss']);
    _startDate = readDate(choices['startDate']);
    _affiliationDate = readDate(choices['cnssAffiliationDate']);
    _photoUrl = readText(choices['photoUrl']);
  }

  // --- Calcul --------------------------------------------------------------

  double get _monthlyCost =>
      (parseNumber(_salary.text) ?? 0) +
      (parseNumber(_contributions.text) ?? 0);

  double get _computedCost {
    final hours = parseNumber(_monthlyHours.text) ?? 0;
    return hours > 0 ? _monthlyCost / hours : 0;
  }

  static String? _checkPhone(String? text) =>
      (text ?? '').trim().isEmpty || ContactValidation.isValidPhone(text!)
      ? null
      : 'Numéro incomplet. Exemple : ${Country.current.phoneExample}';

  // --- Actions -------------------------------------------------------------

  Future<void> _pickPhoto() async {
    setState(() => _isPickingPhoto = true);
    String? problem;
    try {
      final picked = await PhotoPicker().pick();
      if (picked != null && mounted) {
        EditScope.mark(context);
        answer(() => _photoUrl = picked.dataUrl);
      }
    } on PhotoPickerException catch (error) {
      problem = error.message;
    } catch (_) {
      problem = 'Cette photo n’a pas pu être ouverte. Essayez-en une autre.';
    }
    if (!mounted) return;
    setState(() => _isPickingPhoto = false);
    if (problem != null) {
      AgriSnackBar.show(context, problem, type: AgriSnackType.error);
    }
  }

  Future<void> _save() async {
    if (_isSaving || !validateForm(_form)) return;
    final role = _role == 'Autre' ? _customRole.text.trim() : _role;
    final phone = typedText(_phone.text);
    final salary = parseNumber(_salary.text) ?? 0;
    final hourlyCost = _setsHourlyCost ? parseNumber(_hourlyCost.text) : null;
    final payload = <String, dynamic>{
      'id_exploitation': widget.exploitationId,
      'type_main_oeuvre': 'permanent',
      'categorie_main_oeuvre': _category,
      'nom': _name.text.trim(),
      'prenom': _firstName.text.trim(),
      'telephone': phone == null
          ? null
          : ContactValidation.normalizePhone(phone),
      'fonction': role,
      'fonction_autre': _role == 'Autre' ? role : null,
      'poste_ou_role': role,
      'poste': role,
      'date_debut': apiDate(_startDate),
      'date_entree': apiDate(_startDate),
      'remarque': typedText(_remark.text),
      'photo_url': _photoUrl,
      'actif': widget.worker?.active ?? true,
      'declare_cnss': _isDeclared,
      'numero_cnss': _isDeclared ? typedText(_socialNumber.text) : null,
      'date_affiliation_cnss': _isDeclared ? apiDate(_affiliationDate) : null,
      'salaire_mensuel': salary,
      'salaire_mensuel_mad': salary,
      'cotisations_sociales_mensuelles_mad':
          parseNumber(_contributions.text) ?? 0,
      'heures_mensuelles_reference': parseNumber(_monthlyHours.text),
      'mode_calcul_cout_horaire': _setsHourlyCost
          ? 'personnalise'
          : 'automatique',
      'cout_horaire_direct': hourlyCost,
      'cout_horaire_personnalise_mad_h': hourlyCost,
    };
    setState(() => _isSaving = true);
    try {
      final worker = widget.worker;
      await (worker == null
          ? _api.create(payload)
          : _api.update(worker.cin, payload));
      await closeDraft();
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AgriSnackBar.show(
        context,
        error is MainOeuvreApiException
            ? error.message
            : 'La fiche n’a pas pu être enregistrée. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  // --- Affichage -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: AgriSheet(
        title: widget.worker == null
            ? 'Ajouter un ouvrier'
            : 'Modifier la fiche',
        subtitle: widget.worker?.fullName,
        spacing: 32,
        fullHeight: true,
        action: AgriPillButton(
          label: 'Enregistrer',
          busy: _isSaving,
          onPressed: _save,
        ),
        children: [
          ?buildDraftNotice(),
          _buildIdentity(),
          _buildJob(),
          _buildCost(),
          AgriTextField(
            controller: _remark,
            label: 'Remarque',
            optional: true,
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildIdentity() {
    return AgriFormSection(
      title: 'La personne',
      children: [
        Row(
          spacing: 14,
          children: [
            WorkerAvatar(
              photoUrl: _photoUrl,
              name: '${_firstName.text} ${_name.text}',
              size: 64,
            ),
            Expanded(
              child: Wrap(
                spacing: 4,
                children: [
                  TextButton(
                    onPressed: _isPickingPhoto ? null : _pickPhoto,
                    child: Text(
                      _isPickingPhoto
                          ? 'Ouverture de la photo'
                          : _photoUrl == null
                          ? 'Ajouter une photo'
                          : 'Changer la photo',
                    ),
                  ),
                  if (_photoUrl != null)
                    TextButton(
                      onPressed: () {
                        EditScope.mark(context);
                        answer(() => _photoUrl = null);
                      },
                      child: const Text('Retirer'),
                    ),
                ],
              ),
            ),
          ],
        ),
        AgriFieldRow([
          AgriTextField(
            controller: _firstName,
            label: 'Prénom',
            validator: checkRequired,
            onChanged: (_) => setState(() {}),
          ),
          AgriTextField(
            controller: _name,
            label: 'Nom',
            validator: checkRequired,
            onChanged: (_) => setState(() {}),
          ),
        ]),
        AgriTextField(
          controller: _phone,
          label: 'Téléphone',
          optional: true,
          hint: Country.current.phoneExample,
          keyboardType: TextInputType.phone,
          validator: _checkPhone,
        ),
      ],
    );
  }

  Widget _buildJob() {
    return AgriFormSection(
      title: 'Son travail',
      children: [
        AgriSelect<String>(
          label: 'Catégorie',
          value: _category,
          options: workerCategories,
          onChanged: (category) => answer(() {
            _category = category!;
            _role = workerRoles(_category).keys.first;
            _customRole.clear();
          }),
        ),
        AgriSelect<String>(
          label: 'Métier',
          value: _role,
          options: workerRoles(_category),
          onChanged: (role) => answer(() => _role = role!),
        ),
        if (_role == 'Autre')
          AgriTextField(
            controller: _customRole,
            label: 'Précisez le métier',
            validator: checkRequired,
          ),
        AgriDateField(
          label: 'Date d’arrivée',
          optional: true,
          value: _startDate,
          onChanged: (date) => answer(() => _startDate = date),
        ),
        AgriSwitchField(
          label: 'Déclaré à la $_socialBody',
          value: _isDeclared,
          onChanged: (value) => answer(() => _isDeclared = value),
        ),
        if (_isDeclared)
          AgriFieldRow([
            AgriTextField(
              controller: _socialNumber,
              label: 'Numéro $_socialBody',
              optional: true,
              keyboardType: TextInputType.text,
            ),
            AgriDateField(
              label: 'Déclaré depuis',
              optional: true,
              value: _affiliationDate,
              onChanged: (date) => answer(() => _affiliationDate = date),
            ),
          ]),
      ],
    );
  }

  Widget _buildCost() {
    // Un ouvrier désactivé peut rester sans salaire.
    final needsSalary = !_setsHourlyCost && (widget.worker?.active ?? true);
    return AgriFormSection(
      title: 'Son coût à l’heure',
      text: 'Il sert à répartir son salaire entre vos parcelles.',
      children: [
        AgriFieldRow([
          AgriTextField(
            controller: _salary,
            label: 'Salaire du mois',
            unit: moneySymbol,
            optional: !needsSalary,
            validator: needsSalary ? checkPositive : checkOptionalNumber,
            onChanged: (_) => setState(() {}),
          ),
          AgriTextField(
            controller: _contributions,
            label: 'Cotisations de l’employeur',
            optional: true,
            unit: moneySymbol,
            validator: checkOptionalNumber,
            onChanged: (_) => setState(() {}),
          ),
        ]),
        AgriChoices<bool>(
          label: 'Coût horaire',
          value: _setsHourlyCost,
          options: const {
            false: 'Calculé avec le salaire',
            true: 'Je le connais déjà',
          },
          onChanged: (value) => answer(() => _setsHourlyCost = value),
        ),
        if (_setsHourlyCost)
          AgriTextField(
            controller: _hourlyCost,
            label: 'Coût d’une heure',
            unit: '$moneySymbol/h',
            validator: checkPositive,
          )
        else ...[
          AgriTextField(
            controller: _monthlyHours,
            label: 'Heures de travail par mois',
            unit: 'h',
            helper:
                'Un temps plein fait ${formatQuantity(Country.current.monthlyHours)} h.',
            validator: checkPositive,
            onChanged: (_) => setState(() {}),
          ),
          AgriPanel(
            children: [
              AgriValueRow('Coût du mois', formatMoney(_monthlyCost)),
              AgriValueRow(
                'Coût d’une heure',
                formatCostPerHour(_computedCost),
                strong: true,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
