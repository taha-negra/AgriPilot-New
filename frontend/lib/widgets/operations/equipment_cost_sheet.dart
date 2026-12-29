import 'package:flutter/material.dart';

import '../../models/operation_costs.dart';
import '../../services/equipement_api.dart';
import '../../services/intrants_stock_api.dart';
import '../../utils/form_input.dart';
import '../../utils/format_helpers.dart';
import '../../utils/operation_match.dart';
import '../agri_form.dart';
import '../agri_notice.dart';
import '../agri_panel.dart';
import '../agri_pill_button.dart';
import '../agri_sheet.dart';
import '../edit_scope.dart';
import '../material_icon.dart';
import '../smart_selection_sheet.dart';
import 'intrant_cost_sheet.dart';
import '../equipment/material_picker.dart';

/// Saisie d'un matériel utilisé, avec son carburant et son conducteur. Renvoie
/// un [EquipmentCost].
class EquipmentCostSheet extends StatefulWidget {
  const EquipmentCostSheet({
    super.key,
    required this.owned,
    required this.materials,
    required this.fuels,
    required this.available,
    required this.operationCategory,
    this.operationHours,
    this.operationArea,
    this.operationDays,
    this.initial,
  });

  final List<EquipmentItem> owned;

  /// Types de matériel qu'on peut louer.
  final List<MaterialReference> materials;
  final List<IntrantStockItem> fuels;
  final double Function(IntrantStockItem) available;
  final String operationCategory;

  /// Durée et surface de l'opération, proposées comme réponses de départ.
  final double? operationHours;
  final double? operationArea;
  final int? operationDays;
  final EquipmentCost? initial;

  @override
  State<EquipmentCostSheet> createState() => _EquipmentCostSheetState();
}

class _EquipmentCostSheetState extends State<EquipmentCostSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _supplier = TextEditingController();
  final _rate = TextEditingController();
  final _billed = TextEditingController();
  final _hours = TextEditingController();
  final _fuel = TextEditingController();
  final _driverRate = TextEditingController();
  final _driverDays = TextEditingController();

  late bool _isRented;
  EquipmentItem? _equipment;
  MaterialReference? _material;
  String _billing = 'heure';
  bool _usesFuel = false;
  bool _isFuelEstimated = false;
  IntrantStockItem? _fuelStock;
  bool _paysDriver = false;
  String _driverBilling = 'heure';

  @override
  void initState() {
    super.initState();
    final line = widget.initial;
    _isRented = line?.isRented ?? widget.owned.isEmpty;
    if (line == null) {
      _hours.text = numberInput(widget.operationHours);
      _billed.text = _usualBilled('heure');
      _driverDays.text = _usualBilled('jour');
      return;
    }
    _hours.text = line.hours > 0 ? numberInput(line.hours) : '';
    if (line.isRented) {
      _material = widget.materials
          .where((material) => material.id == line.id)
          .firstOrNull;
      _name.text = line.name == _material?.name ? '' : line.name;
      _supplier.text = line.supplier ?? '';
      _billing = line.billingMode!;
      _rate.text = numberInput(line.rate);
      _billed.text = numberInput(line.billedQuantity);
      _paysDriver = line.driverBillingMode != null;
      _driverBilling = line.driverBillingMode ?? 'heure';
      _driverRate.text = _paysDriver ? numberInput(line.driverRate) : '';
      _driverDays.text = _driverBilling == 'jour'
          ? numberInput(line.driverQuantity)
          : '';
    } else {
      _equipment = widget.owned
          .where((equipment) => equipment.id == line.id)
          .firstOrNull;
    }
    _usesFuel = line.usesStockFuel;
    _isFuelEstimated = line.isFuelEstimated && _consumption != null;
    if (_usesFuel) {
      _fuel.text = numberInput(line.fuelQuantity);
      _fuelStock = widget.fuels
          .where((fuel) => fuel.idIntrant == line.fuelStockId)
          .firstOrNull;
    }
  }

  @override
  void dispose() {
    for (final field in [
      _name,
      _supplier,
      _rate,
      _billed,
      _hours,
      _fuel,
      _driverRate,
      _driverDays,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  String _usualBilled(String billing) => switch (billing) {
    'heure' => numberInput(widget.operationHours),
    'hectare' => numberInput(widget.operationArea),
    'jour' => '${widget.operationDays ?? 1}',
    _ => '',
  };

  bool get _isBilledByHour => _isRented && _billing == 'heure';

  /// Temps de marche de la machine.
  double get _workHours =>
      parseNumber(_isBilledByHour ? _billed.text : _hours.text) ?? 0;

  bool get _burnsFuel => _isRented
      ? _material?.consumesFuel ?? false
      : _equipment?.consumesFuel ?? false;

  double? get _consumption {
    final litres = _isRented
        ? _material?.referenceConsumption
        : _equipment?.consumptionLH;
    return litres != null && litres > 0 ? litres : null;
  }

  double get _fuelQuantity => !_burnsFuel || !_usesFuel
      ? 0
      : _isFuelEstimated
      ? _workHours * (_consumption ?? 0)
      : parseNumber(_fuel.text) ?? 0;

  /// La ligne telle qu'elle est saisie, même incomplète.
  EquipmentCost get _line {
    final usesFuel = _burnsFuel && _usesFuel;
    final fuelCost = _fuelQuantity * (_fuelStock?.weightedUnitPrice ?? 0);
    if (!_isRented) {
      return EquipmentCost(
        isRented: false,
        id: _equipment?.id ?? 0,
        name: _equipment?.internalName ?? '',
        family: _equipment?.family ?? '',
        hours: _workHours,
        hourlyCost: _equipment?.hourlyCostWithoutFuel ?? 0,
        usesStockFuel: usesFuel,
        fuelQuantity: _fuelQuantity,
        fuelCost: fuelCost,
        fuelStockId: _fuelStock?.idIntrant,
        isFuelEstimated: _isFuelEstimated,
      );
    }
    return EquipmentCost(
      isRented: true,
      id: _material?.id ?? 0,
      name: typedText(_name.text) ?? _material?.name ?? '',
      family: _material?.family ?? '',
      hours: _workHours,
      billingMode: _billing,
      rate: parseNumber(_rate.text) ?? 0,
      billedQuantity: _billing == 'forfait'
          ? 1
          : parseNumber(_billed.text) ?? 0,
      supplier: typedText(_supplier.text),
      usesStockFuel: usesFuel,
      fuelQuantity: _fuelQuantity,
      fuelCost: fuelCost,
      fuelStockId: _fuelStock?.idIntrant,
      isFuelEstimated: _isFuelEstimated,
      driverBillingMode: _paysDriver ? _driverBilling : null,
      driverRate: _paysDriver ? parseNumber(_driverRate.text) ?? 0 : 0,
      driverQuantity: _driverBilling == 'jour'
          ? parseNumber(_driverDays.text) ?? 0
          : _workHours,
    );
  }

  void _refresh(String _) => setState(() {});

  /// Un autre moteur ne prend pas forcément le même carburant.
  void _resetFuel() {
    _fuelStock = null;
    _isFuelEstimated = false;
    if (_usesFuel) _chooseOnlyFuel();
  }

  void _chooseOnlyFuel() {
    final suitable = widget.fuels
        .where((fuel) => _suitsEngine(fuel) && widget.available(fuel) > 0)
        .toList();
    if (suitable.length == 1) _fuelStock = suitable.single;
  }

  bool _suitsEngine(IntrantStockItem fuel) => suitsEngine(
    fuel,
    _isRented ? _material?.energyType : _equipment?.fuelType,
  );

  Future<void> _pickEquipment() async {
    final picked = await showSmartSelectionSheet<EquipmentItem>(
      context,
      title: 'Matériel de l’exploitation',
      selectedValue: _equipment,
      searchHint: 'Rechercher un matériel',
      emptyMessage: 'Aucun matériel trouvé.',
      options: [
        for (final item in widget.owned)
          SmartSelectionOption(
            value: item,
            title: item.internalName,
            subtitle: item.referenceName,
            meta: formatCostPerHour(item.hourlyCostWithoutFuel),
            leading: MaterialIcon(
              name: item.referenceName,
              family: item.family,
            ),
            recommended:
                item.active && isUsualEquipment(item, widget.operationCategory),
            disabled: !item.active,
            warning: !item.active
                ? 'Désactivé'
                : item.hourlyCostWithoutFuel <= 0
                ? 'Coût horaire à compléter dans Équipements'
                : null,
            searchText: '${item.family} ${item.categories.join(' ')}',
          ),
      ],
    );
    if (picked == null || !mounted) return;
    EditScope.mark(context);
    setState(() {
      _equipment = picked;
      _resetFuel();
    });
  }

  Future<void> _pickMaterial() async {
    final picked = await pickMaterial(
      context,
      materials: widget.materials,
      selected: _material,
      isRecommended: (material) =>
          isUsualMaterial(material, widget.operationCategory),
    );
    if (picked == null || !mounted) return;
    EditScope.mark(context);
    setState(() {
      _material = picked;
      _resetFuel();
    });
  }

  Future<void> _pickFuel() async {
    final picked = await pickStockItem(
      context,
      title: 'Carburant en stock',
      items: widget.fuels,
      selected: _fuelStock,
      available: widget.available,
      isRecommended: _suitsEngine,
    );
    if (picked == null || !mounted) return;
    EditScope.mark(context);
    setState(() => _fuelStock = picked);
  }

  String? _checkFuelLeft() {
    final fuel = _fuelStock;
    if (fuel == null) return null;
    final available = widget.available(fuel);
    return _fuelQuantity > available
        ? 'Il reste ${formatQuantity(available)} L en stock'
        : null;
  }

  void _submit() {
    if (validateForm(_form)) Navigator.of(context).pop(_line);
  }

  @override
  Widget build(BuildContext context) {
    final line = _line;
    return Form(
      key: _form,
      child: AgriSheet(
        title: 'Matériel utilisé',
        spacing: 28,
        action: AgriPillButton(
          label: widget.initial == null ? 'Ajouter' : 'Valider',
          onPressed: _submit,
        ),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AgriFormSection.fieldGap,
            children: [
              AgriChoices<bool>(
                label: 'À qui est ce matériel ?',
                value: _isRented,
                options: const {false: 'À l’exploitation', true: 'Loué'},
                onChanged: (value) => setState(() {
                  _isRented = value;
                  _resetFuel();
                }),
              ),
              ...(_isRented ? _buildRented() : _buildOwned()),
            ],
          ),
          if (_burnsFuel) _buildFuel(),
          if (_isRented) _buildDriver(),
          if (line.total > 0) _CostPanel(line),
        ],
      ),
    );
  }

  List<Widget> _buildOwned() {
    final equipment = _equipment;
    return [
      AgriCheckedField(
        check: () => _equipment == null ? 'Choisissez un matériel' : null,
        builder: (error) => AgriPickField(
          label: 'Matériel',
          value: equipment?.internalName,
          hint: 'Choisir un matériel',
          detail: equipment == null
              ? null
              : formatCostPerHour(equipment.hourlyCostWithoutFuel),
          error: error,
          onTap: _pickEquipment,
        ),
      ),
      AgriTextField(
        controller: _hours,
        label: 'Durée d’utilisation',
        unit: 'h',
        validator: checkPositive,
        onChanged: _refresh,
      ),
    ];
  }

  List<Widget> _buildRented() {
    // La durée sert à estimer le carburant et à payer un conducteur à l'heure.
    final needsHours =
        (_burnsFuel && _usesFuel && _isFuelEstimated) ||
        (_paysDriver && _driverBilling == 'heure');
    return [
      AgriCheckedField(
        check: () => _material == null ? 'Choisissez un matériel' : null,
        builder: (error) => AgriPickField(
          label: 'Type de matériel',
          value: _material?.name,
          hint: 'Choisir un matériel',
          detail: _material?.family,
          helper:
              'Un seul matériel à la fois : ajoutez le tracteur, puis la remorque.',
          error: error,
          onTap: _pickMaterial,
        ),
      ),
      AgriFieldRow([
        AgriTextField(controller: _name, label: 'Modèle', optional: true),
        AgriTextField(controller: _supplier, label: 'Loueur', optional: true),
      ]),
      AgriChoices<String>(
        label: 'La location est facturée',
        value: _billing,
        options: const {
          'heure': 'À l’heure',
          'jour': 'À la journée',
          'hectare': 'À l’hectare',
          'forfait': 'Au forfait',
        },
        onChanged: (value) => setState(() {
          _billing = value;
          _billed.text = _usualBilled(value);
        }),
      ),
      AgriFieldRow([
        AgriTextField(
          controller: _rate,
          label: _billing == 'forfait' ? 'Prix du forfait' : 'Prix',
          unit: switch (_billing) {
            'heure' => '$moneySymbol/h',
            'jour' => '$moneySymbol/jour',
            'hectare' => '$moneySymbol/ha',
            _ => moneySymbol,
          },
          validator: checkPositive,
          onChanged: _refresh,
        ),
        if (_billing != 'forfait')
          AgriTextField(
            controller: _billed,
            label: switch (_billing) {
              'heure' => 'Heures facturées',
              'jour' => 'Jours facturés',
              _ => 'Surface facturée',
            },
            unit: switch (_billing) {
              'heure' => 'h',
              'jour' => 'j',
              _ => 'ha',
            },
            validator: checkPositive,
            onChanged: _refresh,
          ),
      ]),
      if (!_isBilledByHour)
        AgriTextField(
          controller: _hours,
          label: 'Durée d’utilisation',
          unit: 'h',
          optional: !needsHours,
          validator: needsHours ? checkPositive : checkOptionalNumber,
          onChanged: _refresh,
        ),
    ];
  }

  Widget _buildFuel() {
    final consumption = _consumption;
    return AgriFormSection(
      title: 'Carburant',
      children: [
        AgriSwitchField(
          label: 'Pris dans le stock',
          helper: _isRented
              ? 'Laissez éteint s’il est compris dans la location.'
              : null,
          value: _usesFuel,
          onChanged: (value) => setState(() {
            _usesFuel = value;
            if (value && _fuelStock == null) _chooseOnlyFuel();
          }),
        ),
        if (_usesFuel && widget.fuels.isEmpty)
          const AgriNotice(
            'Enregistrez d’abord un achat de carburant dans Stock.',
            title: 'Aucun carburant en stock',
            tone: AgriNoticeTone.warning,
          ),
        if (_usesFuel) ...[
          AgriCheckedField(
            check: () => _fuelStock == null ? 'Choisissez un carburant' : null,
            builder: (error) => AgriPickField(
              label: 'Carburant',
              value: _fuelStock?.name,
              hint: 'Choisir un carburant',
              detail: _fuelStock == null
                  ? null
                  : '${formatQuantity(widget.available(_fuelStock!))} L en stock',
              error: error,
              onTap: widget.fuels.isEmpty ? null : _pickFuel,
            ),
          ),
          if (consumption != null)
            AgriChoices<bool>(
              label: 'Quantité consommée',
              value: _isFuelEstimated,
              options: const {false: 'Mesurée', true: 'Estimée'},
              onChanged: (value) => setState(() => _isFuelEstimated = value),
            ),
          if (_isFuelEstimated)
            AgriCheckedField(
              check: _checkFuelLeft,
              builder: (error) => AgriNotice(
                error ??
                    (_workHours > 0
                        ? '${formatQuantity(_fuelQuantity)} L, soit ${formatQuantity(_workHours)} h à ${formatQuantity(consumption!)} L/h.'
                        : 'Indiquez la durée d’utilisation pour calculer la quantité.'),
                tone: error == null
                    ? AgriNoticeTone.info
                    : AgriNoticeTone.error,
              ),
            )
          else
            AgriTextField(
              controller: _fuel,
              label: consumption == null
                  ? 'Quantité consommée'
                  : 'Quantité mesurée',
              unit: 'L',
              validator: (text) => checkPositive(text) ?? _checkFuelLeft(),
              onChanged: _refresh,
            ),
        ],
      ],
    );
  }

  Widget _buildDriver() {
    return AgriFormSection(
      title: 'Conducteur',
      children: [
        AgriSwitchField(
          label: 'Payé en plus de la location',
          value: _paysDriver,
          onChanged: (value) => setState(() => _paysDriver = value),
        ),
        if (_paysDriver) ...[
          AgriChoices<String>(
            label: 'Il est payé',
            value: _driverBilling,
            options: const {
              'heure': 'À l’heure',
              'jour': 'À la journée',
              'forfait': 'Au forfait',
            },
            onChanged: (value) => setState(() => _driverBilling = value),
          ),
          AgriFieldRow([
            AgriTextField(
              controller: _driverRate,
              label: 'Tarif',
              unit: switch (_driverBilling) {
                'heure' => '$moneySymbol/h',
                'jour' => '$moneySymbol/jour',
                _ => moneySymbol,
              },
              helper: _driverBilling == 'heure'
                  ? 'Multiplié par la durée d’utilisation.'
                  : null,
              validator: checkPositive,
              onChanged: _refresh,
            ),
            if (_driverBilling == 'jour')
              AgriTextField(
                controller: _driverDays,
                label: 'Jours travaillés',
                unit: 'j',
                validator: checkPositive,
                onChanged: _refresh,
              ),
          ]),
        ],
      ],
    );
  }
}

/// Détail du coût, dès qu'il y a plus que le matériel lui-même.
class _CostPanel extends StatelessWidget {
  const _CostPanel(this.line);

  final EquipmentCost line;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (line.fuelCost > 0) ('Carburant', line.fuelCost),
      if (line.driverCost > 0) ('Conducteur', line.driverCost),
    ];
    return AgriPanel(
      children: [
        if (details.isNotEmpty)
          AgriValueRow(
            line.isRented ? 'Location' : 'Matériel',
            formatMoney(line.equipmentCost),
          ),
        for (final (label, amount) in details)
          AgriValueRow(label, formatMoney(amount)),
        AgriValueRow('Coût', formatMoney(line.total), strong: true),
      ],
    );
  }
}
