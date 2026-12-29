import 'package:flutter/material.dart';

import '../../models/operation_costs.dart';
import '../../models/operation_parcel.dart';
import '../../services/equipement_api.dart';
import '../../services/exploitation_api.dart';
import '../../services/intrants_stock_api.dart';
import '../../services/operation_api.dart';
import '../../services/parcelle_api.dart';
import '../../utils/form_input.dart';
import '../../utils/format_helpers.dart';
import '../../utils/json_read.dart';
import '../../utils/operation_match.dart';
import '../agri_error_state.dart';
import '../agri_form.dart';
import '../agri_form_page.dart';
import '../agri_notice.dart';
import '../agri_pill_button.dart';
import '../agri_sheet.dart';
import '../agri_skeleton.dart';
import '../agri_snackbar.dart';
import '../confirm_dialog.dart';
import '../parcel_plan/parcel_thumbnail.dart';
import '../smart_selection_sheet.dart';
import 'cost_group.dart';
import 'equipment_cost_sheet.dart';
import 'intrant_cost_sheet.dart';
import 'labor_cost_sheet.dart';
import '../form_result.dart';
import '../../utils/french_text.dart';
import '../../services/main_oeuvre_api.dart';

/// Formulaire d'une opération : ce qui a été fait, où, quand, et ce que ça a
/// coûté. Sert à en créer une, à réaliser une opération du planning et à en
/// corriger une.
class OperationForm extends StatefulWidget {
  const OperationForm({
    super.key,
    required this.title,
    required this.exploitation,
    required this.category,
    required this.name,
    this.plannedOperationId,
    this.plannedDate,
    this.parcelId,
    this.parcelSource,
    this.operation,
  });

  final String title;
  final CreatedExploitation exploitation;
  final String category;
  final String name;
  final int? plannedOperationId;
  final DateTime? plannedDate;

  /// Parcelle imposée par le planning ou par l'opération corrigée.
  final int? parcelId;

  /// Où lire le nom de cette parcelle si elle n'est plus dans la liste.
  final Map<String, dynamic>? parcelSource;

  /// Opération à corriger, telle que le serveur la renvoie.
  final Map<String, dynamic>? operation;

  @override
  State<OperationForm> createState() => _OperationFormState();
}

class _OperationFormState extends State<OperationForm> {
  static const _units = {
    'kg': 'kg',
    'tonne': 'Tonne',
    'caisse': 'Caisse',
    'sac': 'Sac',
    'autre': 'Autre',
  };

  final _form = GlobalKey<FormState>();
  final _api = OperationApi();
  final _name = TextEditingController();
  final _duration = TextEditingController();
  final _area = TextEditingController();
  final _remark = TextEditingController();
  final _harvested = TextEditingController();
  final _otherUnit = TextEditingController();
  final _permanent = TextEditingController();
  final _permanentHours = TextEditingController();

  late final String _category = operationCategory(widget.category);
  late final OperationCosts _savedCosts;
  late OperationCosts _costs;

  List<OperationParcel>? _parcels;
  List<IntrantStockItem> _stock = const [];
  List<EquipmentItem> _equipment = const [];
  List<MaterialReference> _materials = const [];

  /// Ouvriers payés au mois : combien l'exploitation en a.
  int _permanentCount = 0;
  String? _error;

  OperationParcel? _parcel;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  DateTime? _endDate;
  String _unit = 'kg';
  String _harvestMode = 'Manuelle';
  bool _hasChanges = false;
  bool _isSaving = false;

  bool get _isHarvest => _category == 'Recolte';

  @override
  void initState() {
    super.initState();
    final operation = widget.operation;
    _savedCosts = _costs = OperationCosts.fromJson(operation);
    _name.text = widget.name.trim().isEmpty ? _category : widget.name.trim();
    if (operation != null) _fill(operation);
    _load();
  }

  void _fill(Map<String, dynamic> operation) {
    _date = readDate(operation['date_operation']) ?? _date;
    _duration.text = numberInput(readDouble(operation['duree_heures']));
    _area.text = numberInput(readDouble(operation['surface_concernee']));
    _remark.text = readText(operation['remarques']) ?? '';
    final permanent = readInt(operation['nombre_personnes_permanentes']);
    if (permanent != null) {
      final hours = readDouble(
        operation['heures_reelles_main_oeuvre_permanente'],
      );
      _permanent.text = '$permanent';
      if (hours != null &&
          permanent > 0 &&
          hours != permanent * _numberIn(_duration)) {
        _permanentHours.text = numberInput(hours / permanent);
      }
    }
    if (readBool(operation['multi_jours'])) {
      final days = readInt(operation['nombre_jours']) ?? 1;
      _endDate =
          readDate(operation['date_fin_reelle']) ??
          DateUtils.addDaysToDate(_date, days < 1 ? 0 : days - 1);
    }
    final details = operation['details_techniques'];
    if (details is! Map) return;
    _harvested.text = numberInput(readDouble(details['quantite_recoltee']));
    _harvestMode = readText(details['mode_recolte']) ?? _harvestMode;
    final unit = readText(details['unite_recolte']) ?? 'kg';
    if (_units.containsKey(unit)) {
      _unit = unit;
    } else {
      _unit = 'autre';
      _otherUnit.text = unit;
    }
  }

  @override
  void dispose() {
    for (final field in [
      _name,
      _duration,
      _area,
      _remark,
      _harvested,
      _otherUnit,
      _permanent,
      _permanentHours,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final farm = widget.exploitation.id;
    try {
      final (rows, stock, equipment, materials, permanent) = await (
        ParcelleApi().findByExploitation(farm),
        IntrantsStockApi().findByExploitation(farm),
        EquipementApi().findByExploitation(farm),
        EquipementApi().findReferences(),
        _countPermanentWorkers(farm),
      ).wait;
      if (!mounted) return;
      final parcels = [
        for (final row in rows)
          if (OperationParcel.fromJson(row) case final parcel
              when parcel.id > 0)
            parcel,
      ];
      setState(() {
        _parcels = parcels;
        _stock = stock;
        _equipment = equipment;
        _materials = materials;
        _permanentCount = permanent;
        _parcel = _startingParcel(parcels);
        if (_area.text.isEmpty) _area.text = numberInput(_parcel?.area);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Le formulaire n’a pas pu se charger.');
    }
  }

  /// Sans cette liste, le formulaire reste utilisable.
  static Future<int> _countPermanentWorkers(int farm) async {
    try {
      final people = await MainOeuvreApi().findByExploitation(farm);
      return people
          .where((person) => person.active && person.type == 'permanent')
          .length;
    } catch (_) {
      return 0;
    }
  }

  static double _numberIn(TextEditingController field) =>
      parseNumber(field.text) ?? 0;

  /// Rien d'écrit : on ne sait pas. Zéro : personne n'était là.
  int? get _permanentWorkers => parseNumber(_permanent.text)?.round();

  /// Heures de tous les ouvriers permanents ensemble.
  double? get _permanentTotalHours {
    final count = _permanentWorkers;
    if (count == null) return null;
    final each = parseNumber(_permanentHours.text) ?? 0;
    return count * (each > 0 ? each : _numberIn(_duration));
  }

  OperationParcel? _startingParcel(List<OperationParcel> parcels) {
    final id = widget.parcelId;
    // Une seule parcelle : inutile de demander laquelle.
    if (id == null) return parcels.length == 1 ? parcels.single : null;
    final source = widget.parcelSource ?? const {};
    return parcels.where((parcel) => parcel.id == id).firstOrNull ??
        OperationParcel(
          id: id,
          name:
              firstText(source, const [
                'parcelle.nom_parcelle',
                'nom_parcelle',
              ]) ??
              'Parcelle liée',
          crop: firstText(source, const [
            'culture',
            'culture_snapshot',
            'parcelle.culture',
          ]),
          variety: firstText(source, const [
            'variete',
            'variete_snapshot',
            'parcelle.variete',
          ]),
        );
  }

  Future<void> _pickParcel() async {
    final picked = await showSmartSelectionSheet<OperationParcel>(
      context,
      title: 'Parcelle',
      selectedValue: _parcel,
      searchHint: 'Rechercher une parcelle ou une culture',
      emptyMessage: 'Aucune parcelle trouvée.',
      options: [
        for (final parcel in _parcels!)
          SmartSelectionOption(
            value: parcel,
            title: parcel.name,
            subtitle: parcel.cropLabel.isEmpty
                ? 'Culture à renseigner'
                : parcel.cropLabel,
            meta: parcel.area == null ? null : formatHectares(parcel.area!),
            leading: ParcelThumbnail(
              parcelId: parcel.id,
              parcelName: parcel.name,
              size: 40,
            ),
            warning: parcel.isCampaignClosed ? 'Campagne clôturée' : null,
          ),
      ],
    );
    if (picked == null) return;
    setState(() {
      _parcel = picked;
      _hasChanges = true;
      if (picked.area != null) _area.text = numberInput(picked.area);
    });
  }

  String? _checkArea(String? text) {
    final wrong = checkPositive(text);
    if (wrong != null) return wrong;
    final whole = _parcel?.area ?? 0;
    return whole > 0 && parseNumber(text!)! > whole + 0.0001
        ? 'La parcelle fait ${formatHectares(whole)}'
        : null;
  }

  int? get _days {
    final end = _endDate;
    if (end == null) return null;
    // En temps universel, un changement d'heure ne raccourcit pas un jour.
    DateTime day(DateTime date) =>
        DateTime.utc(date.year, date.month, date.day);
    return day(end).difference(day(_date)).inDays + 1;
  }

  // --- Coûts ---------------------------------------------------------------

  void _setCosts({
    List<LaborCost>? labor,
    List<IntrantCost>? intrants,
    List<EquipmentCost>? equipment,
  }) => setState(() {
    _hasChanges = true;
    _costs = OperationCosts(
      labor: labor ?? _costs.labor,
      intrants: intrants ?? _costs.intrants,
      equipment: equipment ?? _costs.equipment,
    );
  });

  /// La liste avec [line] à la place de [old], ou à la fin.
  static List<T> _put<T>(List<T> lines, T? old, T line) => old == null
      ? [...lines, line]
      : [for (final item in lines) identical(item, old) ? line : item];

  static List<T> _without<T>(List<T> lines, T? line) => [
    for (final item in lines)
      if (!identical(item, line)) item,
  ];

  /// Ce qu'il reste d'un article pour la ligne en cours de saisie.
  double Function(IntrantStockItem) _stockLeft({
    IntrantCost? intrant,
    EquipmentCost? equipment,
  }) {
    final others = OperationCosts(
      intrants: _without(_costs.intrants, intrant),
      equipment: _without(_costs.equipment, equipment),
    );
    return (item) =>
        item.stockQuantity +
        _savedCosts.takenFrom(item) -
        others.takenFrom(item);
  }

  Future<void> _editLabor([LaborCost? old]) async {
    final line = await showAgriSheet<LaborCost>(
      context,
      isForm: true,
      builder: (_) => LaborCostSheet(initial: old),
    );
    if (line != null) _setCosts(labor: _put(_costs.labor, old, line));
  }

  Future<void> _editIntrant([IntrantCost? old]) async {
    if (_stock.isEmpty) {
      AgriSnackBar.show(
        context,
        'Le stock est vide. Enregistrez d’abord un achat dans Stock.',
        type: AgriSnackType.warning,
      );
      return;
    }
    final line = await showAgriSheet<IntrantCost>(
      context,
      isForm: true,
      builder: (_) => IntrantCostSheet(
        items: _stock,
        available: _stockLeft(intrant: old),
        operationCategory: _category,
        initial: old,
      ),
    );
    if (line != null) _setCosts(intrants: _put(_costs.intrants, old, line));
  }

  Future<void> _editEquipment([EquipmentCost? old]) async {
    final line = await showAgriSheet<EquipmentCost>(
      context,
      isForm: true,
      builder: (_) => EquipmentCostSheet(
        owned: _equipment,
        materials: _materials,
        fuels: [
          for (final item in _stock)
            if (item.category == StockCategory.fuel) item,
        ],
        available: _stockLeft(equipment: old),
        operationCategory: _category,
        operationHours: parseNumber(_duration.text),
        operationArea: parseNumber(_area.text),
        operationDays: _days,
        initial: old,
      ),
    );
    if (line != null) _setCosts(equipment: _put(_costs.equipment, old, line));
  }

  // --- Enregistrement ------------------------------------------------------

  Future<void> _save() async {
    if (_isSaving || !validateForm(_form)) return;
    final parcel = _parcel!;
    if (parcel.isCampaignClosed) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Changer une campagne clôturée ?',
        message:
            'La marge, les coûts et la main-d’œuvre du bilan final de ${parcel.name} seront recalculés.',
        confirmLabel: 'Enregistrer',
        destructive: false,
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _isSaving = true);
    try {
      await (widget.operation == null ? _create(parcel) : _update(parcel));
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        widget.operation == null
            ? 'Opération enregistrée.'
            : 'Opération modifiée.',
        type: AgriSnackType.success,
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AgriSnackBar.show(
        context,
        error is OperationApiException
            ? error.message
            : 'L’opération n’a pas pu être enregistrée. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  Map<String, dynamic> get _details => {
    'libelle': _name.text.trim(),
    if (_isHarvest) ...{
      'quantite_recoltee': parseNumber(_harvested.text),
      'unite_recolte': _unit == 'autre' ? _otherUnit.text.trim() : _unit,
      'mode_recolte': _harvestMode,
    },
  };

  Future<void> _create(OperationParcel parcel) async {
    final created = await _api.createRealizedOperation(
      parcelId: parcel.id,
      category: _category,
      detailedType: _name.text.trim(),
      operationDate: _date,
      endDate: _endDate,
      durationHours: parseNumber(_duration.text)!,
      multiDay: _endDate != null,
      numberOfDays: _days,
      affectedArea: parseNumber(_area.text)!,
      remarks: _remark.text.trim(),
      technicalDetails: _details,
      laborLines: [for (final line in _costs.labor) line.toPayload()],
      intrantLines: [for (final line in _costs.intrants) line.toPayload()],
      equipmentLines: [for (final line in _costs.equipment) line.toPayload()],
      plannedOperationId: widget.plannedOperationId,
      permanentWorkers: _permanentWorkers,
      permanentHours: _permanentTotalHours,
    );
    final id = firstId(created, const [
      'id_operation',
      'operation.id_operation',
    ]);
    if (id == null) {
      throw OperationApiException(
        'Le serveur n’a pas confirmé l’enregistrement. Vérifiez l’historique avant de recommencer.',
        200,
      );
    }
  }

  Future<void> _update(OperationParcel parcel) {
    final operation = widget.operation!;
    final area = parseNumber(_area.text)!;
    // Les sorties de stock portent la date de l'opération, et le coût du
    // matériel à l'hectare dépend de la surface.
    final hasNewDate =
        apiDate(_date) != apiDate(readDate(operation['date_operation']));
    final hasNewArea = area != readDouble(operation['surface_concernee']);
    final sendsEquipment =
        !identical(_costs.equipment, _savedCosts.equipment) ||
        ((hasNewDate || hasNewArea) &&
            _costs.equipment.every((line) => line.canBeResent));
    return _api.updateRealizedOperation(
      operationId: readInt(operation['id_operation'])!,
      parcelId: parcel.id,
      category: _category,
      detailedType: _name.text.trim(),
      operationDate: _date,
      endDate: _endDate,
      durationHours: parseNumber(_duration.text)!,
      multiDay: _endDate != null,
      numberOfDays: _days,
      affectedArea: area,
      remarks: _remark.text.trim(),
      technicalDetails: _details,
      laborLines: identical(_costs.labor, _savedCosts.labor)
          ? null
          : [for (final line in _costs.labor) line.toPayload()],
      intrantLines:
          identical(_costs.intrants, _savedCosts.intrants) && !hasNewDate
          ? null
          : [for (final line in _costs.intrants) line.toPayload()],
      equipmentLines: sendsEquipment
          ? [for (final line in _costs.equipment) line.toPayload()]
          : null,
      origin: readText(operation['origine_operation']) ?? 'realisation',
      plannedOperationId: readInt(operation['id_operation_planifiee']),
      permanentWorkers: _permanentWorkers,
      permanentHours: _permanentTotalHours,
    );
  }

  // --- Affichage -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final planned = widget.plannedDate;
    return AgriFormPage(
      title: widget.title,
      subtitle: planned == null ? null : 'Prévue le ${longDate(planned)}',
      formKey: _form,
      hasChanges: _hasChanges,
      placeholder: _error != null
          ? AgriErrorState(message: _error!, onRetry: _load)
          : _parcels == null
          ? const AgriListSkeleton(rows: 6)
          : null,
      summary: FormResult(
        label: 'Coût total',
        value: formatMoney(_costs.total),
      ),
      action: AgriPillButton(
        label: 'Enregistrer',
        busy: _isSaving,
        onPressed: _save,
      ),
      children: [
        _buildOperation(),
        if (_isHarvest) _buildHarvest(),
        if (_permanentCount > 0 || _permanent.text.isNotEmpty)
          _buildPermanentWorkers(),
        _buildCosts(),
        AgriTextField(
          controller: _remark,
          label: 'Remarque',
          optional: true,
          maxLines: 4,
        ),
      ],
    );
  }

  Widget _buildOperation() {
    final parcel = _parcel;
    return AgriFormSection(
      title: 'Ce qui a été fait',
      children: [
        AgriTextField(
          controller: _name,
          label: 'Opération',
          readOnly: widget.plannedOperationId != null,
          validator: checkRequired,
        ),
        AgriCheckedField(
          check: () => _parcel == null ? 'Choisissez une parcelle' : null,
          builder: (error) => AgriPickField(
            label: 'Parcelle',
            value: parcel?.name,
            hint: 'Choisir une parcelle',
            detail: parcel == null
                ? null
                : [
                    if (parcel.cropLabel.isNotEmpty) parcel.cropLabel,
                    if (parcel.area != null) formatHectares(parcel.area!),
                  ].join(', '),
            leading: parcel == null
                ? null
                : ParcelThumbnail(
                    parcelId: parcel.id,
                    parcelName: parcel.name,
                    size: 34,
                  ),
            error: error,
            onTap: widget.parcelId == null ? _pickParcel : null,
          ),
        ),
        if (parcel?.isCampaignClosed ?? false)
          const AgriNotice(
            'Le bilan final de cette parcelle sera recalculé.',
            title: 'Campagne clôturée',
            tone: AgriNoticeTone.warning,
          ),
        AgriFieldRow([
          AgriDateField(
            label: _endDate == null ? 'Date' : 'Premier jour',
            value: _date,
            firstDate: DateTime(2020),
            onChanged: (date) => setState(() {
              _date = date!;
              if (_endDate?.isBefore(_date) ?? false) _endDate = _date;
            }),
          ),
          if (_endDate != null)
            AgriDateField(
              label: 'Dernier jour',
              value: _endDate,
              firstDate: _date,
              onChanged: (date) => setState(() => _endDate = date),
            ),
        ]),
        AgriSwitchField(
          label: 'L’opération a duré plusieurs jours',
          value: _endDate != null,
          onChanged: (value) => setState(() => _endDate = value ? _date : null),
        ),
        AgriFieldRow([
          AgriTextField(
            controller: _duration,
            label: 'Durée du travail',
            unit: 'h',
            validator: checkPositive,
          ),
          AgriTextField(
            controller: _area,
            label: 'Surface travaillée',
            unit: 'ha',
            validator: _checkArea,
          ),
        ]),
      ],
    );
  }

  Widget _buildHarvest() {
    return AgriFormSection(
      title: 'Récolte',
      text: 'La quantité entre dans le stock de production.',
      children: [
        AgriTextField(
          controller: _harvested,
          label: 'Quantité récoltée',
          unit: _unit == 'autre' ? _otherUnit.text.trim() : _unit,
          validator: checkPositive,
        ),
        AgriChoices<String>(
          label: 'Unité',
          value: _unit,
          options: _units,
          onChanged: (unit) => setState(() => _unit = unit),
        ),
        if (_unit == 'autre')
          AgriTextField(
            controller: _otherUnit,
            label: 'Nom de l’unité',
            hint: 'Par exemple : botte',
            validator: checkRequired,
            onChanged: (_) => setState(() {}),
          ),
        AgriChoices<String>(
          label: 'La récolte s’est faite',
          value: _harvestMode,
          options: const {
            'Manuelle': 'À la main',
            'Mecanisee': 'À la machine',
            'Mixte': 'Les deux',
          },
          onChanged: (mode) => setState(() => _harvestMode = mode),
        ),
      ],
    );
  }

  Widget _buildPermanentWorkers() {
    return AgriFormSection(
      title: 'Vos ouvriers permanents',
      text:
          'Facultatif. Leurs salaires se partagent entre les parcelles selon ces heures. Écrivez 0 si personne n’était là.',
      children: [
        AgriFieldRow([
          AgriTextField(
            controller: _permanent,
            label: 'Ouvriers présents',
            unit: _permanentCount > 0 ? 'sur $_permanentCount' : null,
            validator: _checkPermanentWorkers,
          ),
          AgriTextField(
            controller: _permanentHours,
            label: 'Heures de chacun',
            unit: 'h',
            hint: 'Toute la durée',
            validator: checkOptionalNumber,
          ),
        ]),
      ],
    );
  }

  static String? _checkPermanentWorkers(String? text) {
    final wrong = checkOptionalNumber(text);
    if (wrong != null || (text ?? '').trim().isEmpty) return wrong;
    final count = parseNumber(text!)!;
    return count == count.roundToDouble() ? null : 'Un nombre entier';
  }

  Widget _buildCosts() {
    return AgriFormSection(
      title: 'Ce que ça a coûté',
      text: 'Facultatif. Ces coûts entrent dans la marge de la parcelle.',
      children: [
        CostGroup(
          title: 'Main-d’œuvre occasionnelle',
          onAdd: _editLabor,
          lines: [
            for (final line in _costs.labor)
              CostLine(
                title: line.people == null
                    ? 'Main-d’œuvre'
                    : countLabel(line.people!, 'personne'),
                detail:
                    '${formatQuantity(line.hours)} h, ${formatCostPerHour(line.hourlyCost)}',
                amount: formatMoney(line.totalPaid),
                onTap: () => _editLabor(line),
                onRemove: () => _setCosts(labor: _without(_costs.labor, line)),
              ),
          ],
        ),
        CostGroup(
          title: 'Intrants du stock',
          onAdd: _editIntrant,
          lines: [
            for (final line in _costs.intrants)
              CostLine(
                title: withAccents(line.name),
                detail: '${formatQuantity(line.quantity)} ${line.unit}',
                amount: formatMoney(line.cost),
                onTap: () => _editIntrant(line),
                onRemove: () =>
                    _setCosts(intrants: _without(_costs.intrants, line)),
              ),
          ],
        ),
        CostGroup(
          title: 'Matériel',
          onAdd: _editEquipment,
          lines: [
            for (final line in _costs.equipment)
              CostLine(
                title: line.name,
                detail: _equipmentDetail(line),
                amount: formatMoney(line.total),
                onTap: () => _editEquipment(line),
                onRemove: () =>
                    _setCosts(equipment: _without(_costs.equipment, line)),
              ),
          ],
        ),
      ],
    );
  }

  static String _equipmentDetail(EquipmentCost line) => [
    if (line.isRented) 'Loué',
    if (line.hours > 0) '${formatQuantity(line.hours)} h',
    if (line.fuelQuantity > 0)
      '${formatQuantity(line.fuelQuantity)} L de carburant',
    if (line.driverBillingMode != null) 'conducteur payé à part',
  ].join(', ');
}
