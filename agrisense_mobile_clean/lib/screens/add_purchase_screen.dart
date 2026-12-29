import 'package:flutter/material.dart';

import '../services/exploitation_api.dart';
import '../services/intrants_stock_api.dart';
import '../utils/form_input.dart';
import '../utils/format_helpers.dart';
import '../utils/json_read.dart';
import '../utils/search_normalizer.dart';
import '../widgets/agri_error_state.dart';
import '../widgets/agri_form.dart';
import '../widgets/agri_form_page.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/agri_skeleton.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/form_draft.dart';
import '../widgets/form_result.dart';
import '../widgets/smart_selection_sheet.dart';
import '../utils/french_text.dart';

/// Achat d'un intrant : il entre dans le stock avec son prix.
class AddIntrantPurchaseScreen extends StatefulWidget {
  const AddIntrantPurchaseScreen({
    super.key,
    required this.exploitation,
    required this.category,
  });

  final CreatedExploitation exploitation;
  final StockCategory category;

  @override
  State<AddIntrantPurchaseScreen> createState() =>
      _AddIntrantPurchaseScreenState();
}

class _AddIntrantPurchaseScreenState extends State<AddIntrantPurchaseScreen>
    with FormDraft {
  final _form = GlobalKey<FormState>();
  final _api = IntrantsStockApi();

  final _name = TextEditingController();
  final _customFertilizer = TextEditingController();
  final _culture = TextEditingController();
  final _variety = TextEditingController();
  final _activeMatter = TextEditingController();
  final _brand = TextEditingController();
  final _quantity = TextEditingController();
  final _bagCount = TextEditingController();
  final _bagWeight = TextEditingController(text: '50');
  final _totalPaid = TextEditingController();
  final _supplier = TextEditingController();
  final _lot = TextEditingController();
  final _packaging = TextEditingController();
  final _threshold = TextEditingController();

  /// Catalogues de cette catégorie, une fois lus.
  bool _isReady = false;
  String? _error;
  List<FertilizerReferenceGroup> _fertilizers = const [];
  List<StockCultureOption> _cultures = const [];

  FertilizerReference? _fertilizer;
  bool _typesVariety = false;
  bool _countsBags = false;
  String _phytoClass = 'Fongicide';
  String _phytoForm = 'Liquide';
  String _plantType = 'Semence';
  String _fuel = 'Diesel / Gasoil';
  String _otherType = 'Autre';
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  DateTime? _expiry;
  bool _isSaving = false;

  StockCategory get _category => widget.category;
  bool get _isFertilizer => _category == StockCategory.fertilizer;
  bool get _isPlant => _category == StockCategory.seedPlant;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    final fields = draftFields.values.toList();
    super.dispose();
    for (final field in fields) {
      field.dispose();
    }
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      if (_isFertilizer) _fertilizers = await _api.findFertilizerReferences();
      if (_isPlant) _cultures = await _api.findCultures();
      if (!mounted) return;
      setState(() => _isReady = true);
      await startDraft();
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'La liste des produits n’a pas pu se charger.');
    }
  }

  // --- Brouillon -----------------------------------------------------------

  @override
  String get draftKey =>
      'intrantPurchase.${widget.exploitation.id}.${_category.name}';

  @override
  Map<String, TextEditingController> get draftFields => {
    'name': _name,
    'customFertilizer': _customFertilizer,
    'selectedCulture': _culture,
    'variety': _variety,
    'activeMatter': _activeMatter,
    'brand': _brand,
    'quantity': _quantity,
    'bagCount': _bagCount,
    'bagWeight': _bagWeight,
    'totalPaid': _totalPaid,
    'supplier': _supplier,
    'lot': _lot,
    'conditionnement': _packaging,
    'alertThreshold': _threshold,
  };

  @override
  Map<String, Object?> get draftChoices => {
    'fertilizerId': _fertilizer?.id,
    'typesVariety': _typesVariety,
    'quantityMode': _countsBags ? 'bags' : 'direct',
    'phytoClass': _phytoClass,
    'phytoForm': _phytoForm,
    'plantMaterialType': _plantType,
    'fuelType': _fuel,
    'otherSubtype': _otherType,
    'purchaseDate': _date.toIso8601String(),
    'expirationDate': _expiry?.toIso8601String(),
  };

  @override
  void restoreChoices(Map<String, dynamic> choices) {
    final id = readInt(choices['fertilizerId']);
    _fertilizer = _fertilizers
        .expand((group) => group.items)
        .where((item) => item.id == id)
        .firstOrNull;
    _typesVariety = readBool(choices['typesVariety']);
    _countsBags = choices['quantityMode'] == 'bags';
    _phytoClass = _known(choices['phytoClass'], _phytoClasses) ?? _phytoClass;
    _phytoForm = _known(choices['phytoForm'], _phytoForms) ?? _phytoForm;
    _plantType =
        _known(choices['plantMaterialType'], _plantTypes) ?? _plantType;
    _fuel = _known(choices['fuelType'], _fuels) ?? _fuel;
    _otherType = _known(choices['otherSubtype'], _otherTypes) ?? _otherType;
    _date = readDate(choices['purchaseDate']) ?? _date;
    _expiry = readDate(choices['expirationDate']);
  }

  static String? _known(Object? value, Map<String, String> options) =>
      options.containsKey(value) ? '$value' : null;

  // --- Choix proposés ------------------------------------------------------

  static const _phytoClasses = {
    'Fongicide': 'Fongicide (maladies)',
    'Insecticide': 'Insecticide (insectes)',
    'Herbicide': 'Herbicide (mauvaises herbes)',
    'Acaricide': 'Acaricide (acariens)',
    'Nématicide': 'Nématicide (nématodes)',
    'Régulateur de croissance': 'Régulateur de croissance',
    'Adjuvant': 'Adjuvant',
    'Autre': 'Autre',
  };
  static const _phytoForms = {
    'Liquide': 'Liquide',
    'Poudre / granulé': 'Poudre ou granulés',
    'Autre': 'Autre',
  };
  static const _plantTypes = {
    'Semence': 'Semences',
    'Plant': 'Plants',
    'Tubercule-semence': 'Tubercules',
    'Autre': 'Autre',
  };
  static const _fuels = {
    'Diesel / Gasoil': 'Diesel / Gasoil',
    'Essence': 'Essence',
  };
  static const _otherTypes = {
    'Amendement': 'Amendement',
    'Emballage': 'Emballage',
    'Petit consommable': 'Petit consommable',
    'Matériel non durable': 'Matériel non durable',
    'Autre': 'Autre',
  };

  /// Noms sans doublon, qu'ils soient écrits avec ou sans accents.
  static Map<String, String> _distinct(Iterable<String?> names) {
    final byKey = <String, String>{};
    for (final name in names) {
      final text = name?.trim() ?? '';
      if (text.isEmpty) continue;
      byKey.putIfAbsent(normalizeSearchText(text), () => text);
    }
    return {for (final name in byKey.values) name: name};
  }

  Map<String, String> get _varieties {
    final culture = normalizeSearchText(_culture.text);
    return _distinct([
      for (final option in _cultures)
        if (normalizeSearchText(option.name) == culture) option.variety,
    ]);
  }

  // --- Calcul --------------------------------------------------------------

  String get _unit => switch (_category) {
    StockCategory.fertilizer => 'kg',
    StockCategory.phyto => _phytoForm == 'Liquide' ? 'L' : 'kg',
    StockCategory.seedPlant => switch (_plantType) {
      'Plant' => 'plant',
      'Autre' => 'unite',
      _ => 'kg',
    },
    StockCategory.fuel => 'L',
    StockCategory.other => 'unite',
  };

  String get _unitLabel => _unit == 'unite' ? 'unité' : _unit;

  double? get _bought {
    if (!_isFertilizer || !_countsBags) return parseNumber(_quantity.text);
    final count = parseNumber(_bagCount.text);
    final weight = parseNumber(_bagWeight.text);
    return count == null || weight == null ? null : count * weight;
  }

  double? get _unitPrice {
    final bought = _bought ?? 0;
    final paid = parseNumber(_totalPaid.text);
    return bought > 0 && paid != null ? paid / bought : null;
  }

  // --- Actions -------------------------------------------------------------

  Future<void> _pickFertilizer() async {
    final picked = await showSmartSelectionSheet<FertilizerReference>(
      context,
      title: 'Fertilisant',
      selectedValue: _fertilizer,
      searchHint: 'Rechercher un nom ou une composition',
      emptyMessage: 'Aucun fertilisant trouvé. Prenez « Autre ».',
      options: [
        for (final group in _fertilizers)
          for (final item in group.items)
            SmartSelectionOption(
              value: item,
              title: withAccents(item.name),
              subtitle: withAccents(item.composition ?? ''),
              group: withAccents(group.group),
              searchText: item.aliases,
            ),
      ],
    );
    if (picked != null) answer(() => _fertilizer = picked);
  }

  String get _productName {
    switch (_category) {
      case StockCategory.fertilizer:
        final fertilizer = _fertilizer!;
        return fertilizer.isOther
            ? _customFertilizer.text.trim()
            : fertilizer.name;
      case StockCategory.fuel:
        return _fuel;
      case StockCategory.seedPlant:
        final kind = switch (_plantType) {
          'Plant' => 'Plants',
          'Tubercule-semence' => 'Tubercules-semences',
          _ => 'Semence',
        };
        return '$kind de ${_culture.text.trim()} - ${_variety.text.trim()}';
      case StockCategory.phyto || StockCategory.other:
        return _name.text.trim();
    }
  }

  Future<void> _save() async {
    if (_isSaving || !validateForm(_form)) return;
    setState(() => _isSaving = true);
    try {
      final fertilizer = _fertilizer;
      await _api.createPurchase(
        exploitationId: widget.exploitation.id,
        category: _category,
        name: _productName,
        quantity: _bought!,
        unit: _unit,
        totalPaid: parseNumber(_totalPaid.text)!,
        purchaseDate: _date,
        supplier: _supplier.text,
        alertThreshold: _threshold.text,
        lot: _lot.text,
        conditionnement: _packaging.text,
        expirationDate: _expiry,
        fertilizerReferenceId: fertilizer == null || fertilizer.isOther
            ? null
            : fertilizer.id,
        typeDetail: switch (_category) {
          StockCategory.fertilizer => fertilizer!.group,
          StockCategory.phyto => _phytoClass,
          StockCategory.seedPlant => _plantType,
          StockCategory.fuel => _fuel,
          StockCategory.other => _otherType,
        },
        composition: fertilizer?.composition,
        activeMatter: _activeMatter.text,
        productForm: _category == StockCategory.phyto ? _phytoForm : null,
        variety: _variety.text,
        associatedCulture: _culture.text,
        plantMaterialType: _isPlant ? _plantType : null,
        brand: _brand.text,
        fuelType: _category == StockCategory.fuel ? _fuel : null,
        subType: _category == StockCategory.other ? _otherType : null,
        quantityMode: _countsBags ? 'bags' : 'direct',
        bagCount: parseNumber(_bagCount.text),
        bagWeight: parseNumber(_bagWeight.text),
      );
      await closeDraft();
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Achat enregistré.',
        type: AgriSnackType.success,
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AgriSnackBar.show(
        context,
        error is IntrantsStockApiException
            ? error.message
            : 'L’achat n’a pas pu être enregistré. Vérifiez votre connexion.',
        type: AgriSnackType.error,
      );
    }
  }

  // --- Affichage -----------------------------------------------------------

  String get _title => switch (_category) {
    StockCategory.fertilizer => 'Achat de fertilisant',
    StockCategory.phyto => 'Achat de produit phyto',
    StockCategory.seedPlant => 'Achat de semences ou de plants',
    StockCategory.fuel => 'Achat de carburant',
    StockCategory.other => 'Achat d’un autre article',
  };

  @override
  Widget build(BuildContext context) {
    final price = _unitPrice;
    return AgriFormPage(
      title: _title,
      formKey: _form,
      keepsDraft: true,
      placeholder: _error != null
          ? AgriErrorState(message: _error!, onRetry: _load)
          : !_isReady
          ? const AgriListSkeleton(rows: 6)
          : null,
      summary: FormResult(
        label: 'Prix d’achat',
        value: price == null ? '--' : '${formatMoney(price)}/$_unitLabel',
      ),
      action: AgriPillButton(
        label: 'Enregistrer',
        busy: _isSaving,
        onPressed: _save,
      ),
      children: [
        ?buildDraftNotice(),
        AgriFormSection(title: 'Le produit', children: _buildProduct()),
        _buildQuantity(),
        _buildDetails(),
      ],
    );
  }

  List<Widget> _buildProduct() => switch (_category) {
    StockCategory.fertilizer => [
      AgriCheckedField(
        check: () => _fertilizer == null ? 'Choisissez un fertilisant' : null,
        builder: (error) => AgriPickField(
          label: 'Fertilisant',
          value: _fertilizer == null ? null : withAccents(_fertilizer!.name),
          hint: 'Choisir dans la liste',
          detail: _fertilizer?.composition == null
              ? null
              : withAccents(_fertilizer!.composition!),
          error: error,
          onTap: _pickFertilizer,
        ),
      ),
      if (_fertilizer?.isOther ?? false)
        AgriTextField(
          controller: _customFertilizer,
          label: 'Nom du fertilisant',
          hint: 'Par exemple : fumier de volaille',
          validator: checkRequired,
        ),
    ],
    StockCategory.phyto => [
      AgriTextField(
        controller: _name,
        label: 'Nom du produit',
        helper: 'Celui écrit sur l’emballage.',
        validator: checkRequired,
      ),
      AgriSelect<String>(
        label: 'À quoi sert-il ?',
        value: _phytoClass,
        options: _phytoClasses,
        onChanged: (value) => answer(() => _phytoClass = value!),
      ),
      AgriChoices<String>(
        label: 'Forme',
        value: _phytoForm,
        options: _phytoForms,
        onChanged: (value) => answer(() => _phytoForm = value),
      ),
      AgriFieldRow([
        AgriTextField(
          controller: _activeMatter,
          label: 'Matière active',
          optional: true,
        ),
        AgriTextField(controller: _brand, label: 'Marque', optional: true),
      ]),
    ],
    StockCategory.seedPlant => _buildPlant(),
    StockCategory.fuel => [
      AgriChoices<String>(
        label: 'Carburant',
        value: _fuel,
        options: _fuels,
        onChanged: (value) => answer(() => _fuel = value),
      ),
    ],
    StockCategory.other => [
      AgriTextField(
        controller: _name,
        label: 'Article',
        hint: 'Par exemple : cagettes, ficelle',
        validator: checkRequired,
      ),
      AgriSelect<String>(
        label: 'Type',
        value: _otherType,
        options: _otherTypes,
        onChanged: (value) => answer(() => _otherType = value!),
      ),
    ],
  };

  List<Widget> _buildPlant() {
    final cultures = _distinct(_cultures.map((option) => option.name));
    final varieties = _varieties;
    final showsList = varieties.isNotEmpty && !_typesVariety;
    return [
      AgriChoices<String>(
        label: 'Vous achetez',
        value: _plantType,
        options: _plantTypes,
        onChanged: (value) => answer(() => _plantType = value),
      ),
      if (cultures.isEmpty)
        AgriTextField(
          controller: _culture,
          label: 'Culture',
          validator: checkRequired,
        )
      else
        AgriCheckedField(
          check: () => _culture.text.isEmpty ? 'Choisissez une culture' : null,
          builder: (error) => AgriSelect<String>(
            label: 'Culture',
            value: _culture.text.isEmpty ? null : _culture.text,
            options: cultures,
            error: error,
            onChanged: (value) => answer(() {
              _culture.text = value!;
              _variety.clear();
              _typesVariety = false;
            }),
          ),
        ),
      if (varieties.isNotEmpty)
        AgriCheckedField(
          check: () => showsList && _variety.text.isEmpty
              ? 'Choisissez une variété'
              : null,
          builder: (error) => AgriSelect<String>(
            label: 'Variété',
            value: _typesVariety
                ? ''
                : _variety.text.isEmpty
                ? null
                : _variety.text,
            options: {...varieties, '': 'Autre variété'},
            error: error,
            onChanged: (value) => answer(() {
              _typesVariety = value!.isEmpty;
              _variety.text = value;
            }),
          ),
        ),
      if (!showsList)
        AgriTextField(
          controller: _variety,
          label: varieties.isEmpty ? 'Variété' : 'Nom de la variété',
          validator: checkRequired,
        ),
    ];
  }

  Widget _buildQuantity() {
    return AgriFormSection(
      title: 'La quantité et le prix',
      children: [
        if (_isFertilizer)
          AgriChoices<bool>(
            label: 'Compter',
            value: _countsBags,
            options: const {false: 'En kilos', true: 'En sacs'},
            onChanged: (value) => answer(() => _countsBags = value),
          ),
        if (_isFertilizer && _countsBags)
          AgriFieldRow([
            AgriTextField(
              controller: _bagCount,
              label: 'Nombre de sacs',
              unit: 'sacs',
              helper: _bought == null
                  ? null
                  : 'Soit ${formatQuantity(_bought)} kg.',
              validator: checkPositive,
              onChanged: (_) => setState(() {}),
            ),
            AgriTextField(
              controller: _bagWeight,
              label: 'Poids d’un sac',
              unit: 'kg',
              validator: checkPositive,
              onChanged: (_) => setState(() {}),
            ),
          ])
        else
          AgriTextField(
            controller: _quantity,
            label: 'Quantité achetée',
            unit: _unitLabel,
            validator: checkPositive,
            onChanged: (_) => setState(() {}),
          ),
        AgriFieldRow([
          AgriTextField(
            controller: _totalPaid,
            label: 'Prix total payé',
            unit: moneySymbol,
            validator: checkPositive,
            onChanged: (_) => setState(() {}),
          ),
          AgriDateField(
            label: 'Date de l’achat',
            value: _date,
            firstDate: DateTime(2020),
            onChanged: (date) => answer(() => _date = date!),
          ),
        ]),
      ],
    );
  }

  Widget _buildDetails() {
    return AgriFormSection(
      title: 'Pour le retrouver',
      text: 'Facultatif.',
      children: [
        AgriFieldRow([
          AgriTextField(
            controller: _supplier,
            label: _category == StockCategory.fuel
                ? 'Station ou vendeur'
                : 'Fournisseur',
          ),
          AgriTextField(controller: _lot, label: 'Numéro de lot'),
        ]),
        AgriFieldRow([
          AgriTextField(
            controller: _packaging,
            label: 'Emballage',
            hint: _category == StockCategory.fuel
                ? 'Bidon, cuve'
                : 'Sac de 50 kg',
          ),
          AgriDateField(
            label: 'Date d’expiration',
            value: _expiry,
            firstDate: DateTime(2020),
            lastDate: DateTime(2045),
            onChanged: (date) => answer(() => _expiry = date),
          ),
        ]),
        AgriTextField(
          controller: _threshold,
          label: 'M’alerter quand il en reste moins de',
          unit: _unitLabel,
          validator: checkOptionalNumber,
        ),
      ],
    );
  }
}
