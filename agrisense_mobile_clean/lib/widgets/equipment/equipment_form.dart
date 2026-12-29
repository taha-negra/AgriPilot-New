import 'package:flutter/material.dart';

import '../../models/equipment_estimate.dart';
import '../../services/equipement_api.dart';
import '../../utils/form_input.dart';
import '../../utils/format_helpers.dart';
import '../agri_form.dart';
import '../agri_panel.dart';
import '../agri_pill_button.dart';
import '../agri_sheet.dart';
import '../agri_snackbar.dart';
import '../edit_scope.dart';
import 'material_picker.dart';

/// Ajout ou correction d'un matériel de l'exploitation. Renvoie `true` une
/// fois enregistré.
class EquipmentForm extends StatefulWidget {
  const EquipmentForm({
    super.key,
    required this.exploitationId,
    required this.materials,
    this.initial,
  });

  final int exploitationId;
  final List<MaterialReference> materials;
  final EquipmentItem? initial;

  @override
  State<EquipmentForm> createState() => _EquipmentFormState();
}

class _EquipmentFormState extends State<EquipmentForm> {
  final _form = GlobalKey<FormState>();
  final _api = EquipementApi();
  final _currentYear = DateTime.now().year;

  final _name = TextEditingController();
  final _customType = TextEditingController();
  final _brand = TextEditingController();
  final _model = TextEditingController();
  final _purchaseYear = TextEditingController();
  final _builtYear = TextEditingController();
  final _hoursBefore = TextEditingController();
  final _price = TextEditingController();
  final _reconditioning = TextEditingController();
  final _maintenance = TextEditingController();
  final _repairIncrease = TextEditingController();
  final _life = TextEditingController();
  final _hours = TextEditingController();
  final _resale = TextEditingController();
  final _power = TextEditingController();
  final _consumption = TextEditingController();
  final _remark = TextEditingController();

  MaterialReference? _material;
  bool _isUsed = false;
  String _state = 'bon';
  String? _fuel;

  // Une valeur corrigée à la main n'est plus remplacée par la proposition.
  bool _keepsMaintenance = false;
  bool _keepsRepairIncrease = false;
  bool _keepsLife = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.initial;
    if (item == null) {
      _purchaseYear.text = '$_currentYear';
      return;
    }
    _material = widget.materials
        .where((material) => material.id == item.referenceId)
        .firstOrNull;
    _name.text = item.internalName;
    _customType.text = item.customType ?? '';
    _brand.text = item.brand ?? '';
    _model.text = item.model ?? '';
    _isUsed = item.acquisitionState == 'occasion';
    _state = item.currentState;
    _purchaseYear.text = '${item.acquisitionYear ?? _currentYear}';
    _builtYear.text = '${item.manufacturingYear ?? ''}';
    _hoursBefore.text = numberInput(item.usedHoursBeforePurchase);
    _price.text = numberInput(item.purchasePrice);
    _reconditioning.text = item.reconditioningCost > 0
        ? numberInput(item.reconditioningCost)
        : '';
    _maintenance.text = numberInput(item.annualMaintenance);
    _repairIncrease.text = numberInput(item.usedRepairIncreasePct);
    _life.text = numberInput(item.lifeYears);
    _hours.text = numberInput(item.annualHours);
    _resale.text = numberInput(item.residualRate * 100);
    _fuel = item.fuelType;
    _power.text = numberInput(item.power);
    _consumption.text = numberInput(item.consumptionLH);
    _remark.text = item.remark ?? '';
    _keepsLife = true;
    _keepsRepairIncrease = item.usedRepairIncreasePct != null;
    final suggested = _estimate.suggestedMaintenance;
    _keepsMaintenance =
        suggested == null || (item.annualMaintenance - suggested).abs() > 0.05;
  }

  @override
  void dispose() {
    for (final field in [
      _name,
      _customType,
      _brand,
      _model,
      _purchaseYear,
      _builtYear,
      _hoursBefore,
      _price,
      _reconditioning,
      _maintenance,
      _repairIncrease,
      _life,
      _hours,
      _resale,
      _power,
      _consumption,
      _remark,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  static double _number(TextEditingController field) =>
      parseNumber(field.text) ?? 0;

  static int? _year(TextEditingController field) =>
      int.tryParse(field.text.trim());

  EquipmentEstimate get _estimate => EquipmentEstimate(
    reference: _material,
    isUsed: _isUsed,
    state: _state,
    price: _number(_price),
    purchaseYear: _year(_purchaseYear) ?? _currentYear,
    currentYear: _currentYear,
    builtYear: _year(_builtYear),
    hoursBeforePurchase: _number(_hoursBefore),
    repairIncreasePct: _number(_repairIncrease),
    reconditioning: _number(_reconditioning),
  );

  /// Type libre, pour un matériel absent du catalogue.
  bool get _isOther {
    final material = _material;
    return material != null &&
        '${material.name} ${material.materialType ?? ''}'
            .toLowerCase()
            .contains('autre');
  }

  bool get _burnsFuel => _material?.consumesFuel ?? false;

  /// Recalcule les valeurs proposées, sauf celles corrigées à la main.
  void _propose() => setState(() {
    if (_isUsed && !_keepsRepairIncrease) {
      _repairIncrease.text = numberInput(
        _estimate.suggestedRepairIncreasePct.roundToDouble(),
      );
    }
    if (_material != null && !_keepsLife) {
      _life.text = numberInput(_estimate.suggestedLife);
    }
    final maintenance = _estimate.suggestedMaintenance;
    if (maintenance != null && !_keepsMaintenance) {
      _maintenance.text = numberInput(maintenance);
    }
  });

  void _proposeAll() {
    _keepsMaintenance = _keepsRepairIncrease = _keepsLife = false;
    _propose();
  }

  Future<void> _pickMaterial() async {
    final picked = await pickMaterial(
      context,
      materials: widget.materials,
      selected: _material,
    );
    if (picked == null || picked == _material || !mounted) return;
    EditScope.mark(context);
    // Un nom choisi par la personne reste ; celui du catalogue suit le type.
    final name = _name.text.trim();
    if (name.isEmpty || name == _material?.name) _name.text = picked.name;
    _material = picked;
    if (!_isOther) _customType.clear();
    _hours.text = numberInput(picked.suggestedAnnualHours);
    _resale.text = numberInput(picked.defaultResidualRate * 100);
    _consumption.text = numberInput(picked.referenceConsumption);
    _fuel = _fuels.containsKey(picked.energyType) ? picked.energyType : null;
    _proposeAll();
  }

  static const _fuels = {
    'diesel': 'Gasoil',
    'essence': 'Essence',
    'autre': 'Autre',
  };

  String? _checkPurchaseYear(String? text) {
    final year = int.tryParse((text ?? '').trim());
    return year == null || year < 1950 || year > _currentYear
        ? 'Une année entre 1950 et $_currentYear'
        : null;
  }

  String? _checkBuiltYear(String? text) {
    if ((text ?? '').trim().isEmpty) return null;
    final bought = _year(_purchaseYear) ?? _currentYear;
    return _checkPurchaseYear(text) ??
        (int.parse(text!.trim()) > bought ? 'Avant l’année d’achat' : null);
  }

  static String? _checkResale(String? text) =>
      checkAmount(text) ??
      (parseNumber(text!)! > 100 ? '100 % au maximum' : null);

  Future<void> _save() async {
    if (_isSaving || !validateForm(_form)) return;
    final material = _material!;
    final payload = <String, dynamic>{
      'id_exploitation': widget.exploitationId,
      'id_materiel_reference': material.id,
      'type_em': _isOther ? _customType.text.trim() : material.name,
      'nom_interne': _name.text.trim(),
      'marque': typedText(_brand.text),
      'modele': typedText(_model.text),
      'etat_acquisition': _isUsed ? 'occasion' : 'neuf',
      'annee_acquisition': _year(_purchaseYear),
      'annee_fabrication': _year(_builtYear),
      'heures_utilisation_avant_achat': _isUsed
          ? parseNumber(_hoursBefore.text)
          : null,
      'majoration_reparation_occasion_pct': _isUsed
          ? _number(_repairIncrease)
          : null,
      'cout_remise_etat_initiale_mad': _isUsed ? _number(_reconditioning) : 0,
      'etat_actuel': _state,
      'actif': widget.initial?.active ?? true,
      'prix_achat_mad': _number(_price),
      'cout_annuel_entretien_mad': _number(_maintenance),
      'duree_vie_retenue_ans': _number(_life),
      'heures_annuelles_retenues': _number(_hours),
      'taux_valeur_residuelle_applique': _number(_resale) / 100,
      'type_carburant': _burnsFuel ? _fuel : null,
      'puissance_ch': parseNumber(_power.text),
      'consommation_moyenne_l_h': _burnsFuel
          ? parseNumber(_consumption.text)
          : null,
      'remarque': typedText(_remark.text),
    };
    setState(() => _isSaving = true);
    try {
      final id = widget.initial?.id;
      await (id == null ? _api.create(payload) : _api.update(id, payload));
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AgriSnackBar.show(
        context,
        error is EquipementApiException
            ? error.message
            : 'Le matériel n’a pas pu être enregistré. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: AgriSheet(
        title: widget.initial == null
            ? 'Ajouter un matériel'
            : 'Modifier le matériel',
        spacing: 32,
        fullHeight: true,
        action: AgriPillButton(
          label: 'Enregistrer',
          busy: _isSaving,
          onPressed: _save,
        ),
        children: [
          _buildIdentity(),
          _buildPurchase(),
          if (_burnsFuel) _buildFuel(),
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
      title: 'Le matériel',
      children: [
        AgriCheckedField(
          check: () => _material == null ? 'Choisissez un type' : null,
          builder: (error) => AgriPickField(
            label: 'Type de matériel',
            value: _material?.name,
            hint: 'Choisir dans le catalogue',
            detail: _material?.family,
            error: error,
            onTap: _pickMaterial,
          ),
        ),
        if (_isOther)
          AgriTextField(
            controller: _customType,
            label: 'Précisez le type',
            validator: checkRequired,
          ),
        AgriTextField(
          controller: _name,
          label: 'Nom',
          helper: 'Celui que vous verrez dans vos opérations.',
          validator: checkRequired,
        ),
        AgriFieldRow([
          AgriTextField(controller: _brand, label: 'Marque', optional: true),
          AgriTextField(controller: _model, label: 'Modèle', optional: true),
        ]),
        AgriChoices<String>(
          label: 'État aujourd’hui',
          value: _state,
          options: const {
            'tres_bon': 'Très bon',
            'bon': 'Bon',
            'moyen': 'Moyen',
            'a_reparer': 'À réparer',
          },
          onChanged: (state) {
            _state = state;
            _propose();
          },
        ),
      ],
    );
  }

  Widget _buildPurchase() {
    return AgriFormSection(
      title: 'L’achat',
      children: [
        AgriChoices<bool>(
          label: 'Acheté',
          value: _isUsed,
          options: const {false: 'Neuf', true: 'D’occasion'},
          onChanged: (isUsed) {
            _isUsed = isUsed;
            _proposeAll();
          },
        ),
        AgriFieldRow([
          AgriTextField(
            controller: _price,
            label: 'Prix d’achat',
            unit: moneySymbol,
            validator: checkAmount,
            onChanged: (_) => _propose(),
          ),
          AgriTextField(
            controller: _purchaseYear,
            label: 'Année d’achat',
            keyboardType: TextInputType.number,
            validator: _checkPurchaseYear,
            onChanged: (_) => _propose(),
          ),
        ]),
        if (_isUsed) ...[
          AgriFieldRow([
            AgriTextField(
              controller: _builtYear,
              label: 'Année de fabrication',
              optional: true,
              keyboardType: TextInputType.number,
              validator: _checkBuiltYear,
              onChanged: (_) => _propose(),
            ),
            AgriTextField(
              controller: _hoursBefore,
              label: 'Heures au compteur',
              optional: true,
              unit: 'h',
              validator: checkOptionalNumber,
              onChanged: (_) => _propose(),
            ),
          ]),
          AgriTextField(
            controller: _reconditioning,
            label: 'Remise en état après l’achat',
            optional: true,
            unit: moneySymbol,
            helper: 'Comptée dans l’entretien de la première année.',
            validator: checkOptionalNumber,
            onChanged: (_) => _propose(),
          ),
        ],
      ],
    );
  }

  Widget _buildFuel() {
    return AgriFormSection(
      title: 'Le moteur',
      children: [
        AgriCheckedField(
          check: () => _fuel == null ? 'Choisissez un carburant' : null,
          builder: (error) => AgriChoices<String>(
            label: 'Carburant',
            value: _fuel,
            options: _fuels,
            error: error,
            onChanged: (fuel) => setState(() => _fuel = fuel),
          ),
        ),
        AgriFieldRow([
          AgriTextField(
            controller: _consumption,
            label: 'Consommation',
            optional: true,
            unit: 'L/h',
            helper: 'Sert à estimer le carburant d’une opération.',
            validator: checkOptionalNumber,
          ),
          AgriTextField(
            controller: _power,
            label: 'Puissance',
            optional: true,
            unit: 'ch',
            validator: checkOptionalNumber,
          ),
        ]),
      ],
    );
  }

  Widget _buildCost() {
    final hours = _number(_hours);
    final depreciation = _estimate.depreciationPerHour(
      life: _number(_life),
      hours: hours,
      resaleRate: _number(_resale) / 100,
    );
    final maintenance = hours > 0 ? _number(_maintenance) / hours : 0.0;
    return AgriFormSection(
      title: 'Son coût à l’heure',
      text: 'Ces valeurs sont proposées. Corrigez celles que vous connaissez.',
      children: [
        AgriTextField(
          controller: _maintenance,
          label: 'Entretien et réparations par an',
          unit: moneySymbol,
          helper: _maintenanceHelp,
          validator: checkAmount,
          onChanged: (_) => setState(() => _keepsMaintenance = true),
        ),
        if (_isUsed)
          AgriTextField(
            controller: _repairIncrease,
            label: 'Supplément de réparations, car d’occasion',
            unit: '%',
            validator: checkAmount,
            onChanged: (_) {
              _keepsRepairIncrease = true;
              _propose();
            },
          ),
        AgriFieldRow([
          AgriTextField(
            controller: _life,
            label: 'Années d’usage prévues',
            unit: 'ans',
            validator: checkPositive,
            onChanged: (_) => setState(() => _keepsLife = true),
          ),
          AgriTextField(
            controller: _hours,
            label: 'Heures par an',
            unit: 'h',
            validator: checkPositive,
            onChanged: (_) => setState(() {}),
          ),
        ]),
        AgriTextField(
          controller: _resale,
          label: 'Valeur de revente, en part du prix d’achat',
          unit: '%',
          validator: _checkResale,
          onChanged: (_) => setState(() {}),
        ),
        AgriPanel(
          children: [
            AgriValueRow('Perte de valeur', formatCostPerHour(depreciation)),
            AgriValueRow(
              'Entretien et réparations',
              formatCostPerHour(maintenance),
            ),
            AgriValueRow(
              'Coût hors carburant',
              formatCostPerHour(depreciation + maintenance),
              strong: true,
            ),
          ],
        ),
      ],
    );
  }

  String get _maintenanceHelp {
    final rate = _material?.repairRatePct;
    if (rate == null) return 'Pièces, vidanges, huiles et contrôles.';
    final usual = 'Proposé : ${formatQuantity(rate)} % du prix d’achat';
    return _isUsed ? '$usual, plus le supplément d’occasion.' : '$usual.';
  }
}
