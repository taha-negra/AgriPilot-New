import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/exploitation_api.dart';
import '../services/form_draft_storage.dart';
import '../services/intrants_stock_api.dart';
import '../theme/app_colors.dart';
import '../utils/option_ordering.dart';
import '../utils/search_normalizer.dart';
import '../widgets/agri_pill_button.dart';
import '../widgets/stock/empty_movements_state.dart';
import '../widgets/stock/stock_error.dart';
import '../widgets/stock/stock_loader.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/bottom_sheet_handle.dart';
import '../widgets/profile_icon_button.dart';
import 'profile_screen.dart';

class IntrantsStockScreen extends StatefulWidget {
  const IntrantsStockScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.showBack = false,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final bool showBack;

  @override
  State<IntrantsStockScreen> createState() => _IntrantsStockScreenState();
}

class _IntrantsStockScreenState extends State<IntrantsStockScreen> {
  final _api = IntrantsStockApi();
  final _searchController = TextEditingController();

  late AppUser _currentUser;
  var _items = <IntrantStockItem>[];
  var _isLoading = true;
  String? _error;
  var _selectedCategory = StockCategory.fertilizer;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _searchController.addListener(() => setState(() {}));
    _loadStocks();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStocks() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final items = await _api.findByExploitation(widget.exploitation.id);
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } on IntrantsStockApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des stocks impossible';
        _isLoading = false;
      });
    }
  }

  Future<void> _openProfile() async {
    final updated = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => ProfileScreen(user: _currentUser)),
    );
    if (updated == null || !mounted) return;
    setState(() => _currentUser = updated);
  }

  Future<void> _openAddScreen() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddIntrantPurchaseScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          category: _selectedCategory,
        ),
      ),
    );
    if (saved == true) await _loadStocks();
  }

  Future<void> _openMovements(IntrantStockItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => IntrantMovementsScreen(
          user: _currentUser,
          exploitation: widget.exploitation,
          item: item,
        ),
      ),
    );
    if (mounted) await _loadStocks();
  }

  List<IntrantStockItem> get _visibleItems {
    final query = _searchController.text;
    return _items.where((item) {
      if (item.category != _selectedCategory) return false;
      if (query.isEmpty) return true;
      final haystack = [
        item.name,
        item.subType,
        item.composition,
        item.activeMatter,
        item.productForm,
        item.variety,
        item.associatedCulture,
        item.plantMaterialType,
        item.brand,
      ].whereType<String>().join(' ');
      return normalizedSearchContains(haystack, query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = _visibleItems;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AgriAppBar(
                  title: 'Intrants & Stocks',
                  showBack: widget.showBack,
                  onBack: Navigator.of(context).maybePop,
                  useFixedSlots: true,
                  trailing: IconButton(
                    tooltip: 'Profil',
                    onPressed: _openProfile,
                    icon: const Icon(
                      Icons.account_circle_outlined,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadStocks,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                      children: [
                        if (_isLoading)
                          const StockLoader()
                        else if (_error != null)
                          StockError(message: _error!, onRetry: _loadStocks)
                        else ...[
                          _StockSearchBar(controller: _searchController),
                          const SizedBox(height: 12),
                          _StockCategoryTabs(
                            selected: _selectedCategory,
                            onChanged: (category) {
                              setState(() => _selectedCategory = category);
                            },
                          ),
                          const SizedBox(height: 14),
                          _StockCategorySummary(
                            category: _selectedCategory,
                            items: visibleItems,
                          ),
                          const SizedBox(height: 12),
                          if (visibleItems.isEmpty)
                            _EmptyStockState(category: _selectedCategory)
                          else
                            for (final item in visibleItems)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _IntrantStockCard(
                                  item: item,
                                  onTap: () => _openMovements(item),
                                ),
                              ),
                        ],
                        const SizedBox(height: 14),
                        AgriPillButton(
                          label: _addButtonLabel(_selectedCategory),
                          icon: Icons.add,
                          onPressed: _openAddScreen,
                          height: 48,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class IntrantMovementsScreen extends StatefulWidget {
  const IntrantMovementsScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.item,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final IntrantStockItem item;

  @override
  State<IntrantMovementsScreen> createState() => _IntrantMovementsScreenState();
}

class _IntrantMovementsScreenState extends State<IntrantMovementsScreen> {
  final _api = IntrantsStockApi();

  late IntrantStockItem _item;
  var _movements = <IntrantStockMovement>[];
  var _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _loadMovements();
  }

  Future<void> _loadMovements() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await _api.findMovements(widget.item);
      if (!mounted) return;
      setState(() {
        _item = result.item;
        _movements = result.movements;
        _isLoading = false;
      });
    } on IntrantsStockApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des mouvements impossible';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                AgriAppBar(
                  title: 'Mouvements de stock',
                  showBack: true,
                  useFixedSlots: true,
                  trailing: ProfileIconButton(user: widget.user),
                ),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: _loadMovements,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                      children: [
                        _IntrantHeaderCard(item: _item),
                        const SizedBox(height: 18),
                        if (_isLoading)
                          const StockLoader()
                        else if (_error != null)
                          StockError(message: _error!, onRetry: _loadMovements)
                        else if (_movements.isEmpty)
                          const EmptyMovementsState()
                        else
                          _MovementsList(item: _item, movements: _movements),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AddIntrantPurchaseScreen extends StatefulWidget {
  const AddIntrantPurchaseScreen({
    super.key,
    required this.user,
    required this.exploitation,
    required this.category,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final StockCategory category;

  @override
  State<AddIntrantPurchaseScreen> createState() =>
      _AddIntrantPurchaseScreenState();
}

class _AddIntrantPurchaseScreenState extends State<AddIntrantPurchaseScreen> {
  final _api = IntrantsStockApi();
  final _draftStorage = const FormDraftStorage();
  final _nameController = TextEditingController();
  final _customFertilizerController = TextEditingController();
  final _supplierController = TextEditingController();
  final _quantityController = TextEditingController();
  final _bagCountController = TextEditingController();
  final _bagWeightController = TextEditingController(text: '50');
  final _totalPaidController = TextEditingController();
  final _activeMatterController = TextEditingController();
  final _varietyController = TextEditingController();
  final _brandController = TextEditingController();
  final _alertThresholdController = TextEditingController();
  final _lotController = TextEditingController();
  final _conditionnementController = TextEditingController();

  var _fertilizerGroups = <FertilizerReferenceGroup>[];
  var _cultures = <StockCultureOption>[];
  FertilizerReference? _selectedFertilizer;

  var _purchaseDate = DateTime.now();
  DateTime? _expirationDate;
  var _isSaving = false;
  var _isLoadingReferences = false;
  var _quantityMode = 'direct';
  var _phytoClass = 'Fongicide';
  var _phytoForm = 'Liquide';
  var _plantMaterialType = 'Semence';
  var _selectedCulture = '';
  var _unit = '';
  var _fuelType = 'Diesel / Gasoil';
  var _otherSubtype = 'Autre';
  late String _initialSnapshot;
  bool _allowPop = false;
  Timer? _draftDebounce;
  bool _draftRestored = false;
  bool _restoringDraft = false;
  bool _draftPersistenceEnabled = true;

  String get _draftKey =>
      'intrantPurchase.${widget.exploitation.id}.${widget.category.name}';

  @override
  void initState() {
    super.initState();
    _unit = _defaultUnitForCategory(widget.category, productForm: _phytoForm);
    for (final controller in _draftControllers) {
      controller.addListener(_scheduleDraftSave);
    }
    _loadReferences();
    _initialSnapshot = _computeSnapshot();
  }

  @override
  void dispose() {
    _draftDebounce?.cancel();
    if (_draftPersistenceEnabled) {
      unawaited(_saveDraftNow());
    }
    for (final controller in _draftControllers) {
      controller.removeListener(_scheduleDraftSave);
    }
    _nameController.dispose();
    _customFertilizerController.dispose();
    _supplierController.dispose();
    _quantityController.dispose();
    _bagCountController.dispose();
    _bagWeightController.dispose();
    _totalPaidController.dispose();
    _activeMatterController.dispose();
    _varietyController.dispose();
    _brandController.dispose();
    _alertThresholdController.dispose();
    _lotController.dispose();
    _conditionnementController.dispose();
    super.dispose();
  }

  Future<void> _loadReferences() async {
    if (widget.category == StockCategory.fertilizer) {
      setState(() => _isLoadingReferences = true);
      try {
        final groups = await _api.findFertilizerReferences();
        if (!mounted) return;
        setState(() {
          _fertilizerGroups = groups;
          _isLoadingReferences = false;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() => _isLoadingReferences = false);
      }
    }
    if (widget.category == StockCategory.seedPlant) {
      final cultures = await _api.findCultures();
      if (!mounted) return;
      final cultureNames = _uniqueCultureNames(cultures);
      final initialCulture = cultureNames.isEmpty ? '' : cultureNames.first;
      final varieties = _varietiesForCulture(cultures, initialCulture);
      setState(() {
        _cultures = cultures;
        _selectedCulture = initialCulture;
        _varietyController.text = varieties.isEmpty ? '' : varieties.first;
      });
    }
    await _restoreDraftIfNeeded();
  }

  List<TextEditingController> get _draftControllers => [
    _nameController,
    _customFertilizerController,
    _supplierController,
    _quantityController,
    _bagCountController,
    _bagWeightController,
    _totalPaidController,
    _activeMatterController,
    _varietyController,
    _brandController,
    _alertThresholdController,
    _lotController,
    _conditionnementController,
  ];

  String _computeSnapshot() {
    return [
      _nameController.text,
      _customFertilizerController.text,
      _supplierController.text,
      _quantityController.text,
      _bagCountController.text,
      _bagWeightController.text,
      _totalPaidController.text,
      _activeMatterController.text,
      _varietyController.text,
      _brandController.text,
      _alertThresholdController.text,
      _lotController.text,
      _conditionnementController.text,
      _selectedFertilizer?.id.toString(),
      _purchaseDate.toIso8601String(),
      _expirationDate?.toIso8601String(),
      _quantityMode,
      _phytoClass,
      _phytoForm,
      _plantMaterialType,
      _selectedCulture,
      _unit,
      _fuelType,
      _otherSubtype,
    ].join('|');
  }

  void _setDraftedState(VoidCallback update) {
    setState(update);
    _scheduleDraftSave();
  }

  Future<void> _restoreDraftIfNeeded() async {
    if (_draftRestored) return;
    _draftRestored = true;

    final draft = await _draftStorage.read(_draftKey);
    if (!mounted || draft == null) return;

    _restoringDraft = true;
    final fertilizerId = int.tryParse('${draft['fertilizerId'] ?? ''}');
    FertilizerReference? fertilizer;
    if (fertilizerId != null) {
      for (final group in _fertilizerGroups) {
        for (final item in group.items) {
          if (item.id == fertilizerId) {
            fertilizer = item;
            break;
          }
        }
        if (fertilizer != null) break;
      }
    }

    setState(() {
      _nameController.text = _draftText(draft, 'name');
      _customFertilizerController.text = _draftText(draft, 'customFertilizer');
      _supplierController.text = _draftText(draft, 'supplier');
      _quantityController.text = _draftText(draft, 'quantity');
      _bagCountController.text = _draftText(draft, 'bagCount');
      _bagWeightController.text = _draftText(draft, 'bagWeight');
      _totalPaidController.text = _draftText(draft, 'totalPaid');
      _activeMatterController.text = _draftText(draft, 'activeMatter');
      _varietyController.text = _draftText(draft, 'variety');
      _brandController.text = _draftText(draft, 'brand');
      _alertThresholdController.text = _draftText(draft, 'alertThreshold');
      _lotController.text = _draftText(draft, 'lot');
      _conditionnementController.text = _draftText(draft, 'conditionnement');
      _selectedFertilizer = fertilizer;
      _purchaseDate = _draftDate(draft, 'purchaseDate') ?? _purchaseDate;
      _expirationDate = _draftDate(draft, 'expirationDate');
      _quantityMode = _draftText(
        draft,
        'quantityMode',
        fallback: _quantityMode,
      );
      _phytoClass = _draftText(draft, 'phytoClass', fallback: _phytoClass);
      _phytoForm = _draftText(draft, 'phytoForm', fallback: _phytoForm);
      _plantMaterialType = _draftText(
        draft,
        'plantMaterialType',
        fallback: _plantMaterialType,
      );
      _selectedCulture = _draftText(
        draft,
        'selectedCulture',
        fallback: _selectedCulture,
      );
      _unit = _draftText(draft, 'unit', fallback: _unit);
      _fuelType = _draftText(draft, 'fuelType', fallback: _fuelType);
      _otherSubtype = _draftText(
        draft,
        'otherSubtype',
        fallback: _otherSubtype,
      );
    });
    _restoringDraft = false;

    if (!mounted) return;
    _showMessage('Brouillon d’achat restauré.', type: AgriSnackType.info);
  }

  void _scheduleDraftSave() {
    if (_restoringDraft || !_draftPersistenceEnabled) return;
    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_saveDraftNow());
    });
  }

  Future<void> _saveDraftNow() async {
    if (_restoringDraft || !_draftPersistenceEnabled) return;
    if (_computeSnapshot() == _initialSnapshot) {
      await _draftStorage.clear(_draftKey);
      return;
    }

    await _draftStorage.save(_draftKey, {
      'name': _nameController.text,
      'customFertilizer': _customFertilizerController.text,
      'supplier': _supplierController.text,
      'quantity': _quantityController.text,
      'bagCount': _bagCountController.text,
      'bagWeight': _bagWeightController.text,
      'totalPaid': _totalPaidController.text,
      'activeMatter': _activeMatterController.text,
      'variety': _varietyController.text,
      'brand': _brandController.text,
      'alertThreshold': _alertThresholdController.text,
      'lot': _lotController.text,
      'conditionnement': _conditionnementController.text,
      'fertilizerId': _selectedFertilizer?.id,
      'purchaseDate': _purchaseDate.toIso8601String(),
      'expirationDate': _expirationDate?.toIso8601String(),
      'quantityMode': _quantityMode,
      'phytoClass': _phytoClass,
      'phytoForm': _phytoForm,
      'plantMaterialType': _plantMaterialType,
      'selectedCulture': _selectedCulture,
      'unit': _unit,
      'fuelType': _fuelType,
      'otherSubtype': _otherSubtype,
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: "Date d'achat",
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null || !mounted) return;
    _setDraftedState(() => _purchaseDate = picked);
  }

  Future<void> _pickExpirationDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _expirationDate ??
          DateTime(_purchaseDate.year + 1, _purchaseDate.month),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      helpText: "Date d'expiration",
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null || !mounted) return;
    _setDraftedState(() => _expirationDate = picked);
  }

  double? get _convertedQuantity {
    if (widget.category == StockCategory.fertilizer &&
        _quantityMode == 'bags') {
      final bags = _numberFrom(_bagCountController.text);
      final weight = _numberFrom(_bagWeightController.text);
      if (bags == null || weight == null) return null;
      return bags * weight;
    }
    return _numberFrom(_quantityController.text);
  }

  double? get _totalPaid => _numberFrom(_totalPaidController.text);

  double? get _calculatedUnitPrice {
    final quantity = _convertedQuantity;
    final total = _totalPaid;
    if (quantity == null || quantity <= 0 || total == null || total <= 0) {
      return null;
    }
    return total / quantity;
  }

  String get _unitLabel {
    if (widget.category == StockCategory.fertilizer) return 'kg';
    if (widget.category == StockCategory.phyto) {
      return _phytoForm == 'Liquide' ? 'L' : _unit;
    }
    if (widget.category == StockCategory.fuel) return 'L';
    return _unit;
  }

  Future<void> _openFertilizerPicker() async {
    final selected = await showModalBottomSheet<FertilizerReference>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        var query = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final groups = _fertilizerGroups
                .map((group) {
                  final items = group.items.where((item) {
                    final haystack =
                        '${item.name} ${item.composition ?? ''} ${item.aliases ?? ''}';
                    return normalizedSearchContains(haystack, query);
                  }).toList();
                  return FertilizerReferenceGroup(
                    group: group.group,
                    items: items,
                  );
                })
                .where((group) => group.items.isNotEmpty)
                .toList();
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.78,
              minChildSize: 0.55,
              maxChildSize: 0.92,
              builder: (context, controller) {
                return ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    const BottomSheetHandle(),
                    const Text(
                      'Choisir le fertilisant',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      onChanged: (value) => setSheetState(() => query = value),
                      decoration:
                          _stockInputDecoration(
                            'Rechercher un fertilisant...',
                          ).copyWith(
                            prefixIcon: const Icon(
                              Icons.search,
                              color: AppColors.primaryDark,
                            ),
                          ),
                    ),
                    const SizedBox(height: 16),
                    for (final group in groups) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 6),
                        child: Text(
                          group.group,
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      for (final item in group.items)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            item.name,
                            style: const TextStyle(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          subtitle: item.composition == null
                              ? null
                              : Text(item.composition!),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).pop(item),
                        ),
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );
    if (selected == null || !mounted) return;
    _setDraftedState(() {
      _selectedFertilizer = selected;
      _nameController.text = selected.name;
      if (selected.isOther) _customFertilizerController.clear();
    });
  }

  Future<void> _save() async {
    final quantity = _convertedQuantity;
    final totalPaid = _totalPaid;
    final error = _validate(quantity, totalPaid);
    if (error != null) {
      _showMessage(error);
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _api.createPurchase(
        exploitationId: widget.exploitation.id,
        category: widget.category,
        name: _purchaseName,
        quantity: quantity!,
        unit: _unitLabel,
        totalPaid: totalPaid!,
        purchaseDate: _purchaseDate,
        supplier: _supplierController.text,
        alertThreshold: _alertThresholdController.text,
        lot: _lotController.text,
        conditionnement: _conditionnementController.text,
        expirationDate: _expirationDate,
        fertilizerReferenceId: _selectedFertilizer?.isOther == true
            ? null
            : _selectedFertilizer?.id,
        typeDetail: _typeDetailForPayload,
        composition: _selectedFertilizer?.composition,
        activeMatter: _activeMatterController.text,
        productForm: widget.category == StockCategory.phyto ? _phytoForm : null,
        variety: _varietyController.text,
        associatedCulture: _selectedCulture,
        plantMaterialType: widget.category == StockCategory.seedPlant
            ? _plantMaterialType
            : null,
        brand: _brandController.text,
        fuelType: widget.category == StockCategory.fuel ? _fuelType : null,
        subType: widget.category == StockCategory.other ? _otherSubtype : null,
        quantityMode: _quantityMode,
        bagCount: _numberFrom(_bagCountController.text),
        bagWeight: _numberFrom(_bagWeightController.text),
      );
      if (!mounted) return;
      _showMessage('Achat enregistré');
      _draftPersistenceEnabled = false;
      await _draftStorage.clear(_draftKey);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on IntrantsStockApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage("Enregistrement de l'achat impossible");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String? _validate(double? quantity, double? totalPaid) {
    if (quantity == null || quantity <= 0) {
      return 'Saisissez une quantité achetée valide.';
    }
    if (totalPaid == null || totalPaid <= 0) {
      return 'Saisissez le prix total payé. Le prix unitaire sera calculé automatiquement.';
    }
    if (widget.category == StockCategory.fertilizer) {
      if (_selectedFertilizer == null) {
        return 'Choisissez un fertilisant dans la liste.';
      }
      if (_selectedFertilizer!.isOther &&
          _customFertilizerController.text.trim().length < 2) {
        return 'Saisissez le nom du fertilisant.';
      }
    }
    if (widget.category == StockCategory.phyto &&
        _nameController.text.trim().length < 2) {
      return 'Saisissez le nom commercial du produit.';
    }
    if (widget.category == StockCategory.seedPlant) {
      if (_selectedCulture.trim().isEmpty) return 'Choisissez la culture.';
      if (_varietyController.text.trim().isEmpty) {
        return 'Saisissez ou choisissez la variété.';
      }
    }
    if (widget.category == StockCategory.other &&
        _nameController.text.trim().length < 2) {
      return "Saisissez le nom de l'article.";
    }
    return null;
  }

  String get _purchaseName {
    if (widget.category == StockCategory.fertilizer) {
      return _selectedFertilizer?.isOther == true
          ? _customFertilizerController.text.trim()
          : _selectedFertilizer?.name ?? '';
    }
    if (widget.category == StockCategory.fuel) return _fuelType;
    if (widget.category == StockCategory.seedPlant) {
      final prefix = switch (_plantMaterialType) {
        'Plant' => 'Plants',
        'Tubercule-semence' => 'Tubercules-semences',
        _ => 'Semence',
      };
      return '$prefix de $_selectedCulture - ${_varietyController.text.trim()}';
    }
    return _nameController.text.trim();
  }

  String? get _typeDetailForPayload {
    return switch (widget.category) {
      StockCategory.fertilizer => _selectedFertilizer?.group,
      StockCategory.phyto => _phytoClass,
      StockCategory.seedPlant => _plantMaterialType,
      StockCategory.fuel => _fuelType,
      StockCategory.other => _otherSubtype,
    };
  }

  void _showMessage(String message, {AgriSnackType type = AgriSnackType.info}) {
    AgriSnackBar.show(context, message, type: type);
  }

  static String _draftText(
    Map<String, dynamic> draft,
    String key, {
    String fallback = '',
  }) {
    final value = draft[key];
    if (value == null) return fallback;
    return '$value';
  }

  static DateTime? _draftDate(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    if (value == null) return null;
    return DateTime.tryParse('$value');
  }

  @override
  Widget build(BuildContext context) {
    final unitPrice = _calculatedUnitPrice;
    final isDirty = _computeSnapshot() != _initialSnapshot;
    return PopScope(
      canPop: _allowPop || !isDirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldDiscard = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Abandonner les modifications ?'),
            content: const Text(
              'Les modifications non enregistrées seront perdues.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Rester'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Abandonner'),
              ),
            ],
          ),
        );
        if (!context.mounted) return;
        if (shouldDiscard == true) {
          _draftPersistenceEnabled = false;
          await _draftStorage.clear(_draftKey);
          if (!context.mounted) return;
          _allowPop = true;
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  AgriAppBar(
                    title: _addTitle(widget.category),
                    showBack: true,
                    useFixedSlots: true,
                    trailing: ProfileIconButton(user: widget.user),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(22, 4, 22, 20),
                      children: [
                        _CategoryPurchaseFields(
                          category: widget.category,
                          selectedFertilizer: _selectedFertilizer,
                          isLoadingReferences: _isLoadingReferences,
                          openFertilizerPicker: _openFertilizerPicker,
                          customFertilizerController:
                              _customFertilizerController,
                          nameController: _nameController,
                          activeMatterController: _activeMatterController,
                          varietyController: _varietyController,
                          brandController: _brandController,
                          phytoClass: _phytoClass,
                          onPhytoClassChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(() => _phytoClass = value);
                          },
                          phytoForm: _phytoForm,
                          onPhytoFormChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(() {
                              _phytoForm = value;
                              _unit = value == 'Liquide' ? 'L' : 'kg';
                            });
                          },
                          plantMaterialType: _plantMaterialType,
                          onPlantTypeChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(() {
                              _plantMaterialType = value;
                              _unit = _unitForPlantType(value);
                            });
                          },
                          selectedCulture: _selectedCulture,
                          cultures: _cultures,
                          availableVarieties: _varietiesForCulture(
                            _cultures,
                            _selectedCulture,
                          ),
                          onCultureChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(() {
                              _selectedCulture = value;
                              final varieties = _varietiesForCulture(
                                _cultures,
                                value,
                              );
                              _varietyController.text = varieties.isEmpty
                                  ? ''
                                  : varieties.first;
                            });
                          },
                          onVarietyChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(
                              () => _varietyController.text = value,
                            );
                          },
                          fuelType: _fuelType,
                          onFuelTypeChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(() => _fuelType = value);
                          },
                          otherSubtype: _otherSubtype,
                          onOtherSubtypeChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(() => _otherSubtype = value);
                          },
                        ),
                        const SizedBox(height: 16),
                        _PurchaseQuantityFields(
                          category: widget.category,
                          quantityMode: _quantityMode,
                          onQuantityModeChanged: (value) {
                            if (value == null) return;
                            _setDraftedState(() => _quantityMode = value);
                          },
                          quantityController: _quantityController,
                          bagCountController: _bagCountController,
                          bagWeightController: _bagWeightController,
                          unit: _unitLabel,
                          onAnyChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _DateInputButton(
                                label: "Date d'achat",
                                value: _formatShortDate(_purchaseDate),
                                onTap: _pickDate,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _StockTextField(
                                controller: _totalPaidController,
                                label: 'Prix total payé',
                                hint: 'Ex : 2300',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _CalculatedPriceCard(
                          quantity: _convertedQuantity,
                          unit: _unitLabel,
                          unitPrice: unitPrice,
                        ),
                        const SizedBox(height: 14),
                        _StockTextField(
                          controller: _supplierController,
                          label: widget.category == StockCategory.fuel
                              ? 'Station ou fournisseur'
                              : 'Fournisseur ou origine',
                          hint: 'Optionnel',
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _StockTextField(
                                controller: _alertThresholdController,
                                label: 'Seuil stock faible',
                                hint: 'Optionnel',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _StockTextField(
                                controller: _lotController,
                                label: 'Lot',
                                hint: 'Optionnel',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _StockTextField(
                          controller: _conditionnementController,
                          label: 'Conditionnement',
                          hint: 'Ex : sac 50 kg, bidon 5 L',
                        ),
                        const SizedBox(height: 14),
                        _DateInputButton(
                          label: "Date d'expiration",
                          value: _expirationDate == null
                              ? 'Optionnel'
                              : _formatShortDate(_expirationDate!),
                          onTap: _pickExpirationDate,
                          onClear: _expirationDate == null
                              ? null
                              : () => _setDraftedState(
                                  () => _expirationDate = null,
                                ),
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _isSaving ? null : _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.white,
                            disabledBackgroundColor: AppColors.primary
                                .withValues(alpha: 0.55),
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: AppColors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Enregistrer l’achat'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StockSearchBar extends StatelessWidget {
  const _StockSearchBar({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: _stockInputDecoration('Rechercher dans le stock').copyWith(
        prefixIcon: const Icon(Icons.search, color: AppColors.primaryDark),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Effacer',
                onPressed: controller.clear,
                icon: const Icon(Icons.close, size: 18),
              ),
      ),
    );
  }
}

class _StockCategoryTabs extends StatefulWidget {
  const _StockCategoryTabs({required this.selected, required this.onChanged});

  final StockCategory selected;
  final ValueChanged<StockCategory> onChanged;

  @override
  State<_StockCategoryTabs> createState() => _StockCategoryTabsState();
}

class _StockCategoryTabsState extends State<_StockCategoryTabs> {
  final _controller = ScrollController();
  var _canScrollLeft = false;
  var _canScrollRight = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_updateScrollState);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollState());
  }

  @override
  void didUpdateWidget(covariant _StockCategoryTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollState());
  }

  @override
  void dispose() {
    _controller.removeListener(_updateScrollState);
    _controller.dispose();
    super.dispose();
  }

  void _updateScrollState() {
    if (!_controller.hasClients) return;
    final max = _controller.position.maxScrollExtent;
    final offset = _controller.offset;
    final left = offset > 4;
    final right = offset < max - 4;
    if (left == _canScrollLeft && right == _canScrollRight) return;
    setState(() {
      _canScrollLeft = left;
      _canScrollRight = right;
    });
  }

  void _scrollTabs(double direction) {
    if (!_controller.hasClients) return;
    final target = (_controller.offset + (direction * 170)).clamp(
      0.0,
      _controller.position.maxScrollExtent,
    );
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _TabScrollButton(
          icon: Icons.chevron_left,
          enabled: _canScrollLeft,
          onTap: () => _scrollTabs(-1),
        ),
        Expanded(
          child: Scrollbar(
            controller: _controller,
            thumbVisibility: true,
            radius: const Radius.circular(8),
            child: SingleChildScrollView(
              controller: _controller,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  for (final category in withOtherChoicesLast(
                    StockCategory.values,
                    labelOf: _tabLabel,
                  ))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: widget.selected == category,
                        label: Text(_tabLabel(category)),
                        onSelected: (_) => widget.onChanged(category),
                        selectedColor: AppColors.primary,
                        backgroundColor: const Color(0xFFF7FAF8),
                        side: const BorderSide(color: AppColors.fieldBorder),
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          color: widget.selected == category
                              ? AppColors.white
                              : AppColors.primaryDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        _TabScrollButton(
          icon: Icons.chevron_right,
          enabled: _canScrollRight,
          onTap: () => _scrollTabs(1),
        ),
      ],
    );
  }
}

class _TabScrollButton extends StatelessWidget {
  const _TabScrollButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onTap : null,
      icon: Icon(
        icon,
        color: enabled
            ? AppColors.primary
            : AppColors.muted.withValues(alpha: 0.35),
      ),
      tooltip: icon == Icons.chevron_left
          ? 'Voir les catégories précédentes'
          : 'Voir les catégories suivantes',
    );
  }
}

class _StockCategorySummary extends StatelessWidget {
  const _StockCategorySummary({required this.category, required this.items});

  final StockCategory category;
  final List<IntrantStockItem> items;

  @override
  Widget build(BuildContext context) {
    final lowStock = items.where((item) => item.alert).length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FBF7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD7EFE3)),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(_categoryIcon(category), color: AppColors.primary, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.label,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '${items.length} article(s) - $lowStock alerte(s)',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntrantStockCard extends StatelessWidget {
  const _IntrantStockCard({required this.item, required this.onTap});

  final IntrantStockItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stock = formatStockNumber(item.stockQuantity);
    final price = formatStockNumber(item.weightedUnitPrice);
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(8),
      elevation: 1.5,
      shadowColor: Colors.black.withValues(alpha: 0.13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: item.alert
                  ? const Color(0xFFF0B7B0)
                  : AppColors.fieldBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: item.alert
                      ? const Color(0xFFFFECEA)
                      : const Color(0xFFEAF7F1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  item.alert
                      ? Icons.warning_amber
                      : _categoryIcon(item.category),
                  color: item.alert ? Colors.redAccent : AppColors.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.primaryDark,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (item.alert) const _LowStockBadge(),
                      ],
                    ),
                    if (_detailLineForItem(item) != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        _detailLineForItem(item)!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _MiniInfoChip(
                          text: '$stock ${item.unitLabel}',
                          strong: true,
                        ),
                        _MiniInfoChip(text: '$price MAD/${item.unitLabel}'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right,
                color: AppColors.primary,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LowStockBadge extends StatelessWidget {
  const _LowStockBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFECEA),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'Stock faible',
        style: TextStyle(
          color: Color(0xFFC0392B),
          fontSize: 9,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _MiniInfoChip extends StatelessWidget {
  const _MiniInfoChip({required this.text, this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: strong ? AppColors.primaryDark : AppColors.muted,
        fontSize: 11,
        fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
      ),
    );
  }
}

class _IntrantHeaderCard extends StatelessWidget {
  const _IntrantHeaderCard({required this.item});

  final IntrantStockItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.fieldBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            _categoryIcon(item.category),
            color: AppColors.primary,
            size: 28,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Stock total : ${formatStockNumber(item.stockQuantity)} ${item.unitLabel}',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Prix unitaire pondéré : ${formatStockNumber(item.weightedUnitPrice)} MAD/${item.unitLabel}',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (item.nextExpirationDate != null)
                  Text(
                    'Expiration proche : ${formatStockDate(item.nextExpirationDate!)}',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MovementsList extends StatelessWidget {
  const _MovementsList({required this.item, required this.movements});

  final IntrantStockItem item;
  final List<IntrantStockMovement> movements;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final movement in movements)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _MovementCard(item: item, movement: movement),
          ),
      ],
    );
  }
}

class _MovementCard extends StatelessWidget {
  const _MovementCard({required this.item, required this.movement});

  final IntrantStockItem item;
  final IntrantStockMovement movement;

  @override
  Widget build(BuildContext context) {
    final color = movement.isPositive ? AppColors.primary : Colors.redAccent;
    final icon = movement.isPositive
        ? Icons.north_east_outlined
        : Icons.south_east_outlined;
    final origin = movement.supplier ?? movement.note ?? movement.source;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.fieldBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${movement.typeLabel} - ${formatStockDate(movement.date)}',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatStockNumber(movement.quantity)} ${movement.unit ?? item.unitLabel} - ${formatStockNumber(movement.unitPrice)} MAD/${movement.unit ?? item.unitLabel}',
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Total : ${formatStockNumber(movement.totalPrice)} MAD',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (origin != null)
                  Text(
                    origin,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (movement.conditionnement != null)
                  Text(
                    'Conditionnement : ${movement.conditionnement}',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPurchaseFields extends StatelessWidget {
  const _CategoryPurchaseFields({
    required this.category,
    required this.selectedFertilizer,
    required this.isLoadingReferences,
    required this.openFertilizerPicker,
    required this.customFertilizerController,
    required this.nameController,
    required this.activeMatterController,
    required this.varietyController,
    required this.brandController,
    required this.phytoClass,
    required this.onPhytoClassChanged,
    required this.phytoForm,
    required this.onPhytoFormChanged,
    required this.plantMaterialType,
    required this.onPlantTypeChanged,
    required this.selectedCulture,
    required this.cultures,
    required this.availableVarieties,
    required this.onCultureChanged,
    required this.onVarietyChanged,
    required this.fuelType,
    required this.onFuelTypeChanged,
    required this.otherSubtype,
    required this.onOtherSubtypeChanged,
  });

  final StockCategory category;
  final FertilizerReference? selectedFertilizer;
  final bool isLoadingReferences;
  final VoidCallback openFertilizerPicker;
  final TextEditingController customFertilizerController;
  final TextEditingController nameController;
  final TextEditingController activeMatterController;
  final TextEditingController varietyController;
  final TextEditingController brandController;
  final String phytoClass;
  final ValueChanged<String?> onPhytoClassChanged;
  final String phytoForm;
  final ValueChanged<String?> onPhytoFormChanged;
  final String plantMaterialType;
  final ValueChanged<String?> onPlantTypeChanged;
  final String selectedCulture;
  final List<StockCultureOption> cultures;
  final List<String> availableVarieties;
  final ValueChanged<String?> onCultureChanged;
  final ValueChanged<String?> onVarietyChanged;
  final String fuelType;
  final ValueChanged<String?> onFuelTypeChanged;
  final String otherSubtype;
  final ValueChanged<String?> onOtherSubtypeChanged;

  @override
  Widget build(BuildContext context) {
    return switch (category) {
      StockCategory.fertilizer => Column(
        children: [
          _ReadonlyPickerField(
            label: 'Choisir le fertilisant',
            value:
                selectedFertilizer?.name ??
                (isLoadingReferences ? 'Chargement...' : 'Sélectionner'),
            onTap: isLoadingReferences ? null : openFertilizerPicker,
          ),
          if (selectedFertilizer?.composition != null) ...[
            const SizedBox(height: 10),
            _InfoPanel(
              title: 'Composition',
              text: selectedFertilizer!.composition!,
            ),
          ],
          if (selectedFertilizer?.isOther == true) ...[
            const SizedBox(height: 14),
            _StockTextField(
              controller: customFertilizerController,
              label: 'Nom du fertilisant',
              hint: 'Ex : engrais organique local',
            ),
          ],
        ],
      ),
      StockCategory.phyto => Column(
        children: [
          _StockTextField(
            controller: nameController,
            label: 'Nom commercial',
            hint: 'Ex : Ridomil Gold MZ',
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StockDropdown(
                  label: 'Classe',
                  value: phytoClass,
                  items: const {
                    'Fongicide': 'Fongicide',
                    'Insecticide': 'Insecticide',
                    'Herbicide': 'Herbicide',
                    'Acaricide': 'Acaricide',
                    'Nématicide': 'Nématicide',
                    'Régulateur de croissance': 'Régulateur',
                    'Adjuvant': 'Adjuvant',
                    'Autre': 'Autre',
                  },
                  onChanged: onPhytoClassChanged,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StockDropdown(
                  label: 'Forme',
                  value: phytoForm,
                  items: const {
                    'Liquide': 'Liquide',
                    'Poudre / granulé': 'Poudre / granulé',
                    'Autre': 'Autre',
                  },
                  onChanged: onPhytoFormChanged,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _StockTextField(
            controller: activeMatterController,
            label: 'Matière active',
            hint: 'Optionnel',
          ),
          const SizedBox(height: 14),
          _StockTextField(
            controller: brandController,
            label: 'Marque',
            hint: 'Optionnel',
          ),
        ],
      ),
      StockCategory.seedPlant => Column(
        children: [
          _StockDropdown(
            label: 'Type de matériel végétal',
            value: plantMaterialType,
            items: const {
              'Semence': 'Semence',
              'Plant': 'Plant',
              'Tubercule-semence': 'Tubercule-semence',
              'Autre': 'Autre',
            },
            onChanged: onPlantTypeChanged,
          ),
          const SizedBox(height: 14),
          if (cultures.isEmpty)
            _StockTextField(
              controller: nameController,
              label: 'Culture',
              hint: 'Ex : Pomme de terre',
              onChanged: onCultureChanged,
            )
          else
            _StockDropdown(
              label: 'Culture',
              value: selectedCulture,
              items: {
                for (final culture in _uniqueCultureNames(cultures))
                  culture: culture,
              },
              onChanged: onCultureChanged,
            ),
          const SizedBox(height: 14),
          if (availableVarieties.isNotEmpty) ...[
            _StockDropdown(
              label: 'Variete proposee',
              value: availableVarieties.contains(varietyController.text)
                  ? varietyController.text
                  : availableVarieties.first,
              items: {
                for (final variety in availableVarieties) variety: variety,
              },
              onChanged: onVarietyChanged,
            ),
            const SizedBox(height: 14),
          ],
          _StockTextField(
            controller: varietyController,
            label: 'Variete retenue',
            hint: 'Selectionnee ou autre variete',
          ),
        ],
      ),
      StockCategory.fuel => _StockDropdown(
        label: 'Type de carburant',
        value: fuelType,
        items: const {
          'Diesel / Gasoil': 'Diesel / Gasoil',
          'Essence': 'Essence',
        },
        onChanged: onFuelTypeChanged,
      ),
      StockCategory.other => Column(
        children: [
          _StockTextField(
            controller: nameController,
            label: "Nom de l'article",
            hint: 'Ex : cagettes, compost, ficelle',
          ),
          const SizedBox(height: 14),
          _StockDropdown(
            label: 'Sous-type',
            value: otherSubtype,
            items: const {
              'Amendement': 'Amendement',
              'Emballage': 'Emballage',
              'Petit consommable': 'Petit consommable',
              'Matériel non durable': 'Matériel non durable',
              'Autre': 'Autre',
            },
            onChanged: onOtherSubtypeChanged,
          ),
        ],
      ),
    };
  }
}

List<String> _uniqueCultureNames(List<StockCultureOption> cultures) {
  final names = <String>[];
  final seen = <String>{};
  for (final culture in cultures) {
    final name = culture.name.trim();
    if (name.isEmpty) continue;
    final key = normalizeSearchText(name);
    if (seen.add(key)) names.add(name);
  }
  return names;
}

List<String> _varietiesForCulture(
  List<StockCultureOption> cultures,
  String selectedCulture,
) {
  final varieties = <String>[];
  final seen = <String>{};
  final selectedKey = normalizeSearchText(selectedCulture);
  for (final culture in cultures) {
    if (normalizeSearchText(culture.name) != selectedKey) continue;
    final variety = culture.variety?.trim();
    if (variety == null || variety.isEmpty) continue;
    final key = normalizeSearchText(variety);
    if (seen.add(key)) varieties.add(variety);
  }
  return varieties;
}

class _PurchaseQuantityFields extends StatelessWidget {
  const _PurchaseQuantityFields({
    required this.category,
    required this.quantityMode,
    required this.onQuantityModeChanged,
    required this.quantityController,
    required this.bagCountController,
    required this.bagWeightController,
    required this.unit,
    required this.onAnyChanged,
  });

  final StockCategory category;
  final String quantityMode;
  final ValueChanged<String?> onQuantityModeChanged;
  final TextEditingController quantityController;
  final TextEditingController bagCountController;
  final TextEditingController bagWeightController;
  final String unit;
  final ValueChanged<String> onAnyChanged;

  @override
  Widget build(BuildContext context) {
    if (category == StockCategory.fertilizer) {
      return Column(
        children: [
          _StockDropdown(
            label: 'Mode de quantité',
            value: quantityMode,
            items: const {
              'direct': 'Quantité directe en kg',
              'bags': 'Nombre de sacs',
            },
            onChanged: onQuantityModeChanged,
          ),
          const SizedBox(height: 14),
          if (quantityMode == 'bags')
            Row(
              children: [
                Expanded(
                  child: _StockTextField(
                    controller: bagCountController,
                    label: 'Nombre de sacs',
                    hint: 'Ex : 10',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: onAnyChanged,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StockTextField(
                    controller: bagWeightController,
                    label: 'Poids/sac',
                    hint: 'kg',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: onAnyChanged,
                  ),
                ),
              ],
            )
          else
            _StockTextField(
              controller: quantityController,
              label: 'Quantité achetée',
              hint: 'kg',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: onAnyChanged,
            ),
        ],
      );
    }

    return _StockTextField(
      controller: quantityController,
      label: 'Quantité achetée',
      hint: unit,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onAnyChanged,
    );
  }
}

class _CalculatedPriceCard extends StatelessWidget {
  const _CalculatedPriceCard({
    required this.quantity,
    required this.unit,
    required this.unitPrice,
  });

  final double? quantity;
  final String unit;
  final double? unitPrice;

  @override
  Widget build(BuildContext context) {
    final quantityText = quantity == null
        ? 'Quantité à renseigner'
        : '${formatStockNumber(quantity!)} $unit';
    final priceText = unitPrice == null
        ? 'Calculé automatiquement'
        : '${formatStockNumber(unitPrice!)} MAD/$unit';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAF8),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.fieldBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.calculate_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quantité convertie : $quantityText',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'Prix unitaire achat : $priceText',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAF8),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.fieldBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.overlayDark,
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _stockLabelStyle),
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadonlyPickerField extends StatelessWidget {
  const _ReadonlyPickerField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _stockLabelStyle),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: _stockInputDecoration(null),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StockTextField extends StatelessWidget {
  const _StockTextField({
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _stockLabelStyle),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          onChanged: onChanged,
          decoration: _stockInputDecoration(hint),
        ),
      ],
    );
  }
}

class _StockDropdown extends StatelessWidget {
  const _StockDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final Map<String, String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final safeValue = items.containsKey(value) ? value : items.keys.first;
    final orderedItems = mapEntriesWithOtherChoicesLast(items);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _stockLabelStyle),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: safeValue,
          isExpanded: true,
          items: [
            for (final item in orderedItems)
              DropdownMenuItem(
                value: item.key,
                child: Text(
                  item.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          selectedItemBuilder: (context) => [
            for (final item in orderedItems)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  item.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
          decoration: _stockInputDecoration(null),
          icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.primary),
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _DateInputButton extends StatelessWidget {
  const _DateInputButton({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _stockLabelStyle),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: _stockInputDecoration(null),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (onClear != null)
                  InkWell(
                    onTap: onClear,
                    borderRadius: BorderRadius.circular(12),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.close,
                        color: AppColors.muted,
                        size: 16,
                      ),
                    ),
                  )
                else
                  const Icon(
                    Icons.calendar_month,
                    color: AppColors.primary,
                    size: 18,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// _StockLoader et _StockError extraits dans lib/widgets/stock/ (Tier 2).

class _EmptyStockState extends StatelessWidget {
  const _EmptyStockState({required this.category});

  final StockCategory category;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42),
      child: EmptyState(
        icon: _categoryIcon(category),
        title: 'Aucun article dans ${category.label.toLowerCase()}',
        subtitle: _emptyHint(category),
      ),
    );
  }
}

// _EmptyMovementsState extrait dans lib/widgets/stock/empty_movements_state.dart (Tier 2).

String? _detailLineForItem(IntrantStockItem item) {
  String clean(List<String?> values) {
    return values
        .whereType<String>()
        .where((text) => text.trim().isNotEmpty)
        .join(' - ');
  }

  final detail = switch (item.category) {
    StockCategory.fertilizer => clean([
      item.composition,
      item.subType,
      item.brand,
    ]),
    StockCategory.phyto => clean([
      item.subType,
      item.productForm,
      item.activeMatter,
      item.brand,
    ]),
    StockCategory.seedPlant => clean([
      item.plantMaterialType,
      item.associatedCulture,
      item.variety,
    ]),
    StockCategory.fuel => clean([item.subType, item.brand]),
    StockCategory.other => clean([item.subType, item.conditionnement]),
  };
  return detail.isEmpty ? null : detail;
}

String _addButtonLabel(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer => '+ Ajouter un achat de fertilisant',
    StockCategory.phyto => '+ Ajouter un achat de produit phyto',
    StockCategory.seedPlant => '+ Ajouter un achat de semence ou plant',
    StockCategory.fuel => '+ Ajouter un achat de carburant',
    StockCategory.other => '+ Ajouter un autre article',
  };
}

String _addTitle(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer => 'Achat fertilisant',
    StockCategory.phyto => 'Achat produit phyto',
    StockCategory.seedPlant => 'Achat semence ou plant',
    StockCategory.fuel => 'Achat carburant',
    StockCategory.other => 'Achat autre article',
  };
}

String _tabLabel(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer => 'Fertilisants',
    StockCategory.phyto => 'Produits phyto',
    StockCategory.seedPlant => 'Semences & plants',
    StockCategory.fuel => 'Carburants',
    StockCategory.other => 'Autres',
  };
}

String _emptyHint(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer =>
      'Ajoutez un achat pour créer ou alimenter un stock de fertilisant.',
    StockCategory.phyto =>
      'Ajoutez un achat pour suivre vos produits phytosanitaires.',
    StockCategory.seedPlant =>
      'Ajoutez semences, plants ou tubercules-semences.',
    StockCategory.fuel =>
      'Ajoutez diesel, gasoil ou essence pour préparer le suivi matériel.',
    StockCategory.other =>
      'Ajoutez les articles utiles hors catégories principales.',
  };
}

IconData _categoryIcon(StockCategory category) {
  return switch (category) {
    StockCategory.fertilizer => Icons.science_outlined,
    StockCategory.phyto => Icons.health_and_safety_outlined,
    StockCategory.seedPlant => Icons.spa_outlined,
    StockCategory.fuel => Icons.local_gas_station_outlined,
    StockCategory.other => Icons.inventory_2_outlined,
  };
}

String _defaultUnitForCategory(
  StockCategory category, {
  String productForm = 'Liquide',
}) {
  return switch (category) {
    StockCategory.fertilizer => 'kg',
    StockCategory.phyto => productForm == 'Liquide' ? 'L' : 'kg',
    StockCategory.seedPlant => 'kg',
    StockCategory.fuel => 'L',
    StockCategory.other => 'unite',
  };
}

String _unitForPlantType(String type) {
  return switch (type) {
    'Plant' => 'plant',
    'Tubercule-semence' => 'kg',
    'Autre' => 'unite',
    _ => 'kg',
  };
}

InputDecoration _stockInputDecoration(String? hint) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(
      color: AppColors.muted,
      fontSize: 11,
      fontWeight: FontWeight.w600,
    ),
    filled: true,
    fillColor: AppColors.fieldFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.fieldBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
    ),
  );
}

const _stockLabelStyle = TextStyle(
  color: AppColors.primaryDark,
  fontSize: 12,
  fontWeight: FontWeight.w800,
);

double? _numberFrom(String value) {
  return double.tryParse(value.trim().replaceAll(',', '.'));
}

String _formatShortDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
