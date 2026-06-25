import 'dart:async';

import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../models/farm_parcel.dart';
import '../services/exploitation_api.dart';
import '../services/form_draft_storage.dart';
import '../services/recolte_api.dart';
import '../services/vente_api.dart';
import '../theme/app_colors.dart';
import '../utils/format_helpers.dart';
import '../utils/option_ordering.dart';
import '../widgets/agri_app_bar.dart';
import '../widgets/agri_snackbar.dart';
import '../widgets/empty_state.dart';
import '../widgets/profile_icon_button.dart';
import '../widgets/smart_selection_sheet.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({
    super.key,
    required this.user,
    required this.exploitation,
    this.parcel,
    this.availableParcels = const [],
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final FarmParcel? parcel;
  final List<FarmParcel> availableParcels;

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _api = VenteApi();

  late AppUser _currentUser;
  bool _isLoading = true;
  String? _error;
  List<ParcelSale> _sales = const [];
  ParcelSalesSummary _summary = const ParcelSalesSummary(
    salesCount: 0,
    totalAmountMad: 0,
    isTotalQuantityAvailable: false,
  );

  bool get _canCreateSale => widget.exploitation.id > 0;

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _loadSales();
  }

  Future<void> _loadSales() async {
    final exploitationId = widget.exploitation.id;
    if (exploitationId <= 0) {
      setState(() {
        _isLoading = false;
        _error =
            "L'exploitation doit être enregistrée avant de saisir une vente.";
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        _api.findByExploitation(exploitationId),
        _api.summaryByExploitation(exploitationId),
      ]);
      if (!mounted) return;
      setState(() {
        _sales = results[0] as List<ParcelSale>;
        _summary = results[1] as ParcelSalesSummary;
        _isLoading = false;
      });
    } on VenteApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement des ventes impossible.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openAddSale() async {
    if (!_canCreateSale) {
      AgriSnackBar.show(
        context,
        "L'exploitation doit être enregistrée avant de saisir une vente.",
        type: AgriSnackType.warning,
      );
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddSaleScreen(
          user: _currentUser,
          api: _api,
          exploitation: widget.exploitation,
          initialParcel: widget.parcel,
        ),
      ),
    );
    if (saved == true && mounted) {
      await _loadSales();
      if (!mounted) return;
      AgriSnackBar.show(
        context,
        'Vente enregistrée.',
        type: AgriSnackType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            AgriAppBar(
              title: 'Ventes',
              showBack: true,
              trailing: ProfileIconButton(
                user: _currentUser,
                onUserChanged: (user) => setState(() => _currentUser = user),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadSales,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    _SalesScopeCard(
                      exploitationName: widget.exploitation.name,
                      parcelsCount: widget.availableParcels.length,
                    ),
                    const SizedBox(height: 12),
                    if (!_canCreateSale)
                      const _SaleWarningCard(
                        message:
                            "L'exploitation doit être enregistrée avant de saisir une vente.",
                      ),
                    if (_canCreateSale) ...[
                      _SalesSummaryCard(summary: _summary),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _canCreateSale ? _openAddSale : null,
                        icon: const Icon(Icons.add),
                        label: const Text('Ajouter une vente'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_isLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(30),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_error != null)
                      _SaleWarningCard(message: _error!)
                    else if (_sales.isEmpty)
                      const _EmptySalesCard()
                    else
                      for (final sale in _sales) ...[
                        _SaleCard(sale: sale),
                        const SizedBox(height: 10),
                      ],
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

class AddSaleScreen extends StatefulWidget {
  const AddSaleScreen({
    super.key,
    required this.user,
    required this.api,
    required this.exploitation,
    this.initialParcel,
    this.initialLotId,
  });

  final AppUser user;
  final VenteApi api;
  final CreatedExploitation exploitation;
  final FarmParcel? initialParcel;
  final int? initialLotId;

  @override
  State<AddSaleScreen> createState() => _AddSaleScreenState();
}

class _AddSaleScreenState extends State<AddSaleScreen> {
  static const _standardUnits = ['kg', 'tonne', 'caisse', 'sac'];
  static const _channels = [
    'marche_gros',
    'intermediaire',
    'vente_directe',
    'cooperative',
    'autre',
  ];

  final _quantityController = TextEditingController();
  final _amountController = TextEditingController();
  final _buyerController = TextEditingController();
  final _otherChannelController = TextEditingController();
  final _noteController = TextEditingController();
  final _transportController = TextEditingController();
  final _emballageController = TextEditingController();
  final _commissionController = TextEditingController();
  final _manutentionController = TextEditingController();
  final _autresChargesController = TextEditingController();
  final _recolteApi = RecolteApi();
  final _draftStorage = const FormDraftStorage();

  late AppUser _currentUser;
  DateTime _saleDate = DateTime.now();
  String? _channel;
  bool _isSaving = false;
  bool _isLoadingLots = true;
  List<HarvestLot> _lots = const [];
  HarvestLot? _selectedLot;
  LotUnitCost? _lotUnitCost;
  Timer? _draftDebounce;
  bool _draftRestored = false;
  bool _restoringDraft = false;
  bool _draftPersistenceEnabled = true;

  String get _draftKey => 'sale.${widget.exploitation.id}';

  int? get _initialParcelId => widget.initialParcel?.backendId;
  String? get _product => _selectedLot?.culture.trim();
  String? get _sourceParcelName =>
      _selectedLot?.parcelName ?? widget.initialParcel?.name;
  double? get _quantity => _parseDouble(_quantityController.text);
  double? get _amount => _parseDouble(_amountController.text);
  String get _effectiveUnit {
    final lotUnit = _selectedLot?.unit.trim();
    if (lotUnit != null && lotUnit.isNotEmpty) return lotUnit;
    return 'lot';
  }

  String get _apiUnit {
    final lotUnit = _selectedLot?.unit.trim();
    if (lotUnit != null && lotUnit.isNotEmpty) {
      return _standardUnits.contains(lotUnit) ? lotUnit : 'autre';
    }
    return 'kg';
  }

  String? get _apiOtherUnit {
    final lotUnit = _selectedLot?.unit.trim();
    if (lotUnit != null && lotUnit.isNotEmpty) {
      return _standardUnits.contains(lotUnit) ? null : lotUnit;
    }
    return null;
  }

  double? get _unitPrice {
    final quantity = _quantity;
    final amount = _amount;
    if (quantity == null || quantity <= 0 || amount == null) return null;
    return amount / quantity;
  }

  double? get _totalChargesUnitPrice {
    final quantity = _quantity;
    if (quantity == null || quantity <= 0 || _totalCharges <= 0) return null;
    return _totalCharges / quantity;
  }

  double? get _productionUnitCost {
    return _lotUnitCost?.coutProductionUnitaire ??
        _lotUnitCost?.coutRevientUnitaire;
  }

  double? get _estimatedCostRevientUnit {
    final productionCost = _productionUnitCost;
    if (productionCost == null) return null;
    return productionCost + (_totalChargesUnitPrice ?? 0);
  }

  double? get _estimatedNetUnitMargin {
    final unitPrice = _unitPrice;
    final costRevient = _estimatedCostRevientUnit;
    if (unitPrice == null || costRevient == null) return null;
    return unitPrice - costRevient;
  }

  double? get _transport => _parseDouble(_transportController.text);
  double? get _emballage => _parseDouble(_emballageController.text);
  double? get _commission => _parseDouble(_commissionController.text);
  double? get _manutention => _parseDouble(_manutentionController.text);
  double? get _autresCharges => _parseDouble(_autresChargesController.text);

  double get _totalCharges {
    return (_transport ?? 0) +
        (_emballage ?? 0) +
        (_commission ?? 0) +
        (_manutention ?? 0) +
        (_autresCharges ?? 0);
  }

  double? get _netAmount {
    final amount = _amount;
    if (amount == null) return null;
    return amount - _totalCharges;
  }

  @override
  void initState() {
    super.initState();
    _currentUser = widget.user;
    _quantityController.addListener(_refresh);
    _amountController.addListener(_refresh);
    _transportController.addListener(_refresh);
    _emballageController.addListener(_refresh);
    _commissionController.addListener(_refresh);
    _manutentionController.addListener(_refresh);
    _autresChargesController.addListener(_refresh);
    for (final controller in _draftControllers) {
      controller.addListener(_scheduleDraftSave);
    }
    _loadLots();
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
    _quantityController.dispose();
    _amountController.dispose();
    _buyerController.dispose();
    _otherChannelController.dispose();
    _noteController.dispose();
    _transportController.dispose();
    _emballageController.dispose();
    _commissionController.dispose();
    _manutentionController.dispose();
    _autresChargesController.dispose();
    super.dispose();
  }

  Future<void> _loadLots() async {
    final exploitationId = widget.exploitation.id;
    if (exploitationId <= 0) {
      setState(() => _isLoadingLots = false);
      return;
    }
    try {
      final rows = await _recolteApi.findLotsByExploitation(exploitationId);
      if (!mounted) return;
      final availableLots = rows
          .where((lot) => lot.status != 'epuise' && lot.remainingQuantity > 0)
          .toList();

      HarvestLot? preferredLot;
      final initialLotId = widget.initialLotId;
      if (initialLotId != null) {
        for (final lot in availableLots) {
          if (lot.id == initialLotId) {
            preferredLot = lot;
            break;
          }
        }
      }

      final initialParcelId = _initialParcelId;
      if (preferredLot == null && initialParcelId != null) {
        for (final lot in availableLots) {
          if (lot.parcelId == initialParcelId) {
            preferredLot = lot;
            break;
          }
        }
      }

      final newLot = availableLots.any((lot) => lot.id == _selectedLot?.id)
          ? _selectedLot
          : preferredLot ??
                (availableLots.isNotEmpty ? availableLots.first : null);
      setState(() {
        _lots = availableLots;
        _selectedLot = newLot;
        _isLoadingLots = false;
      });
      if (newLot != null) {
        await _loadLotUnitCost(newLot.id);
      }
      await _restoreDraftIfNeeded();
    } on RecolteApiException catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingLots = false);
      await _restoreDraftIfNeeded();
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingLots = false);
      await _restoreDraftIfNeeded();
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  List<TextEditingController> get _draftControllers => [
    _quantityController,
    _amountController,
    _buyerController,
    _otherChannelController,
    _noteController,
    _transportController,
    _emballageController,
    _commissionController,
    _manutentionController,
    _autresChargesController,
  ];

  void _onLotChanged(HarvestLot? lot) {
    setState(() {
      _selectedLot = lot;
      _lotUnitCost = null;
    });
    _scheduleDraftSave();
    if (lot != null) {
      _loadLotUnitCost(lot.id);
    }
  }

  Future<void> _loadLotUnitCost(int lotId) async {
    try {
      final cost = await widget.api.getLotUnitCost(lotId);
      if (!mounted) return;
      setState(() => _lotUnitCost = cost);
    } on VenteApiException catch (_) {
      if (!mounted) return;
      setState(() => _lotUnitCost = null);
    } catch (_) {
      if (!mounted) return;
      setState(() => _lotUnitCost = null);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _saleDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _saleDate = picked);
    _scheduleDraftSave();
  }

  void _onChannelChanged(String? value) {
    setState(() => _channel = value);
    _scheduleDraftSave();
  }

  Future<void> _restoreDraftIfNeeded() async {
    if (_draftRestored) return;
    _draftRestored = true;

    final draft = await _draftStorage.read(_draftKey);
    if (!mounted || draft == null) return;

    _restoringDraft = true;
    final draftLotId = int.tryParse('${draft['lotId'] ?? ''}');
    HarvestLot? draftLot;
    if (draftLotId != null) {
      for (final lot in _lots) {
        if (lot.id == draftLotId) {
          draftLot = lot;
          break;
        }
      }
    }

    setState(() {
      _quantityController.text = _draftText(draft, 'quantity');
      _amountController.text = _draftText(draft, 'amount');
      _buyerController.text = _draftText(draft, 'buyer');
      _otherChannelController.text = _draftText(draft, 'otherChannel');
      _noteController.text = _draftText(draft, 'note');
      _transportController.text = _draftText(draft, 'transport');
      _emballageController.text = _draftText(draft, 'emballage');
      _commissionController.text = _draftText(draft, 'commission');
      _manutentionController.text = _draftText(draft, 'manutention');
      _autresChargesController.text = _draftText(draft, 'autresCharges');
      _channel = _draftNullableText(draft, 'channel');
      _saleDate = _draftDate(draft, 'saleDate') ?? _saleDate;
      if (draftLot != null) {
        _selectedLot = draftLot;
        _lotUnitCost = null;
      }
    });
    _restoringDraft = false;

    if (draftLot != null) {
      await _loadLotUnitCost(draftLot.id);
    }
    if (!mounted) return;
    AgriSnackBar.show(
      context,
      'Brouillon de vente restauré.',
      type: AgriSnackType.info,
    );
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
    if (!_hasDraftContent) {
      await _draftStorage.clear(_draftKey);
      return;
    }

    await _draftStorage.save(_draftKey, {
      'lotId': _selectedLot?.id,
      'saleDate': _saleDate.toIso8601String(),
      'quantity': _quantityController.text,
      'amount': _amountController.text,
      'buyer': _buyerController.text,
      'channel': _channel,
      'otherChannel': _otherChannelController.text,
      'note': _noteController.text,
      'transport': _transportController.text,
      'emballage': _emballageController.text,
      'commission': _commissionController.text,
      'manutention': _manutentionController.text,
      'autresCharges': _autresChargesController.text,
    });
  }

  bool get _hasDraftContent {
    return _draftControllers.any(
          (controller) => controller.text.trim().isNotEmpty,
        ) ||
        _channel != null;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (widget.exploitation.id <= 0) {
      _showMessage(
        "L'exploitation doit être enregistrée avant de saisir une vente.",
      );
      return;
    }
    final quantity = _quantity;
    if (quantity == null || quantity <= 0) {
      _showMessage('La quantité vendue doit être supérieure à 0.');
      return;
    }
    final amount = _amount;
    if (amount == null || amount < 0) {
      _showMessage('Le montant total reçu ne peut pas être négatif.');
      return;
    }
    if (_channel == 'autre' && _otherChannelController.text.trim().isEmpty) {
      _showMessage('Précisez le canal de vente.');
      return;
    }

    final lot = _selectedLot;
    if (_isLoadingLots) {
      _showMessage('Chargement des lots de récolte en cours.');
      return;
    }
    if (_lots.isEmpty) {
      _showMessage(
        "Aucun lot de récolte disponible dans le stock. Enregistrez d'abord une récolte avec sa parcelle source.",
      );
      return;
    }
    if (lot == null) {
      _showMessage('Sélectionnez le lot de récolte à vendre.');
      return;
    }
    if (quantity > lot.remainingQuantity) {
      _showMessage(
        'Stock insuffisant dans le lot ${lot.lotNumber}. Disponible: ${formatNumber(lot.remainingQuantity, decimals: 2)} ${lot.unit}.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await widget.api.createLotSale(
        lotId: lot.id,
        saleDate: _dateForApi(_saleDate),
        quantity: quantity,
        unit: _apiUnit,
        otherUnitLabel: _apiOtherUnit,
        totalAmountMad: amount,
        coutTransport: _transport,
        coutEmballage: _emballage,
        coutCommission: _commission,
        coutManutention: _manutention,
        autresChargesVente: _autresCharges,
        buyer: _buyerController.text,
        salesChannel: _channel,
        otherSalesChannel: _otherChannelController.text,
        note: _noteController.text,
      );
      if (!mounted) return;
      _draftPersistenceEnabled = false;
      await _draftStorage.clear(_draftKey);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on VenteApiException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (_) {
      if (!mounted) return;
      _showMessage("L'enregistrement de la vente est impossible.");
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    AgriSnackBar.show(context, message, type: AgriSnackType.warning);
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: Navigator.of(context).maybePop,
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'Ajouter une vente',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: ProfileIconButton(
                      user: _currentUser,
                      onUserChanged: (user) =>
                          setState(() => _currentUser = user),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  22,
                  10,
                  22,
                  24 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                children: [
                  _ReadOnlyField(
                    label: 'Exploitation',
                    value: widget.exploitation.name,
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                  const SizedBox(height: 12),
                  _ReadOnlyField(
                    label: 'Produit en stock',
                    value: product == null || product.isEmpty
                        ? 'Sélectionnez un lot'
                        : product,
                    icon: Icons.spa_outlined,
                  ),
                  if (_sourceParcelName != null) ...[
                    const SizedBox(height: 12),
                    _ReadOnlyField(
                      label: 'Parcelle source',
                      value: _sourceParcelName!,
                      icon: Icons.landscape_outlined,
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_isLoadingLots)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else if (_lots.isEmpty)
                    const _SaleWarningCard(
                      message:
                          "Aucun lot de récolte disponible dans le stock. La vente doit sortir d'un lot qui mentionne sa parcelle source.",
                    )
                  else if (_lots.isNotEmpty)
                    _LotSelector(
                      lots: _lots,
                      selectedLot: _selectedLot,
                      onChanged: _onLotChanged,
                    ),
                  const SizedBox(height: 16),
                  _DateField(date: _saleDate, onTap: _pickDate),
                  const SizedBox(height: 12),
                  _NumberField(
                    controller: _quantityController,
                    label: 'Quantité vendue depuis ce lot',
                    hint: '1000',
                  ),
                  const SizedBox(height: 12),
                  _ReadOnlyField(
                    label: 'Unité du stock vendu',
                    value: _selectedLot?.unit ?? 'Sélectionnez un lot',
                    icon: Icons.scale_outlined,
                  ),
                  const SizedBox(height: 12),
                  _NumberField(
                    controller: _amountController,
                    label: 'Montant total reçu en MAD',
                    hint: '4500',
                  ),
                  const SizedBox(height: 10),
                  _CalculatedPriceCard(
                    unitPrice: _unitPrice,
                    unit: _effectiveUnit,
                    lotUnitCost: _lotUnitCost,
                    chargesUnitPrice: _totalChargesUnitPrice,
                    coutRevientUnitPrice: _estimatedCostRevientUnit,
                    estimatedNetUnitMargin: _estimatedNetUnitMargin,
                  ),
                  const SizedBox(height: 10),
                  _NetAmountCard(netAmount: _netAmount),
                  const SizedBox(height: 18),
                  _ChargesSection(
                    transportController: _transportController,
                    emballageController: _emballageController,
                    commissionController: _commissionController,
                    manutentionController: _manutentionController,
                    autresChargesController: _autresChargesController,
                  ),
                  const SizedBox(height: 18),
                  _TextInput(
                    controller: _buyerController,
                    label: 'Acheteur / client (facultatif)',
                    hint: 'Nom du client',
                  ),
                  const SizedBox(height: 12),
                  _ChannelDropdown(
                    value: _channel,
                    items: _channels,
                    onChanged: _onChannelChanged,
                  ),
                  if (_channel == 'autre') ...[
                    const SizedBox(height: 12),
                    _TextInput(
                      controller: _otherChannelController,
                      label: 'Canal de vente',
                      hint: 'Preciser',
                    ),
                  ],
                  const SizedBox(height: 12),
                  _TextInput(
                    controller: _noteController,
                    label: 'Remarque (facultatif)',
                    hint: 'Observation sur cette vente',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 18),
                  _SaleRecap(
                    sourceParcelName: _sourceParcelName,
                    product: product,
                    saleDate: _saleDate,
                    quantity: _quantity,
                    unit: _effectiveUnit,
                    amount: _amount,
                    unitPrice: _unitPrice,
                    lot: _selectedLot,
                    buyer: _buyerController.text,
                    channel: _channelLabel(_channel),
                    note: _noteController.text,
                    totalCharges: _totalCharges,
                    productionUnitCost: _productionUnitCost,
                    coutRevientUnitPrice: _estimatedCostRevientUnit,
                    netAmount: _netAmount,
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _isSaving || _isLoadingLots || _lots.isEmpty
                          ? null
                          : _save,
                      icon: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: AppColors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.save_outlined),
                      label: const Text('Enregistrer la vente'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static double? _parseDouble(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  static String _draftText(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    if (value == null) return '';
    return '$value';
  }

  static String? _draftNullableText(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    if (value == null) return null;
    final text = '$value';
    return text.isEmpty ? null : text;
  }

  static DateTime? _draftDate(Map<String, dynamic> draft, String key) {
    final value = draft[key];
    if (value == null) return null;
    return DateTime.tryParse('$value');
  }
}

class _SalesScopeCard extends StatelessWidget {
  const _SalesScopeCard({
    required this.exploitationName,
    required this.parcelsCount,
  });

  final String exploitationName;
  final int parcelsCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _InfoLine(label: 'Exploitation', value: exploitationName),
          _InfoLine(label: 'Source', value: 'Lots de récolte en stock'),
          _InfoLine(
            label: 'Traçabilité',
            value:
                'Chaque lot vendu conserve sa parcelle source${parcelsCount > 0 ? ' parmi $parcelsCount parcelle(s)' : ''}.',
          ),
        ],
      ),
    );
  }
}

class _SalesSummaryCard extends StatelessWidget {
  const _SalesSummaryCard({required this.summary});

  final ParcelSalesSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: _SummaryItem(
              label: 'Ventes',
              value: '${summary.salesCount}',
            ),
          ),
          Expanded(
            child: _SummaryItem(
              label: 'Montant reçu',
              value: formatCurrencyMad(summary.totalAmountMad),
            ),
          ),
          Expanded(
            child: _SummaryItem(
              label: 'Quantite',
              value: summary.isTotalQuantityAvailable
                  ? '${formatNumber(summary.totalQuantity, decimals: 2)} ${summary.unit ?? ''}'
                  : '--',
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _SaleDetailSheet extends StatelessWidget {
  const _SaleDetailSheet({required this.sale});

  final ParcelSale sale;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.point_of_sale_outlined,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sale.product,
                        style: const TextStyle(
                          color: AppColors.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatDateFr(sale.saleDate),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _DetailSectionTitle('Informations générales'),
            _DetailRow(
              'Quantité',
              '${formatNumber(sale.quantity, decimals: 2)} ${sale.unit}',
            ),
            _DetailRow(
              'Prix unitaire',
              '${formatCurrencyMad(sale.unitPriceMad)} / ${sale.unit}',
            ),
            _DetailRow('Montant total', formatCurrencyMad(sale.totalAmountMad)),
            if (sale.lotNumber != null)
              _DetailRow('Lot de stock', sale.lotNumber!),
            if (sale.sourceParcel != null)
              _DetailRow('Parcelle source', sale.sourceParcel!),
            if (sale.buyer != null) _DetailRow('Acheteur', sale.buyer!),
            if (sale.salesChannel != null)
              _DetailRow('Canal de vente', sale.salesChannel!),
            if (sale.totalChargesVente != null &&
                sale.totalChargesVente! > 0) ...[
              const SizedBox(height: 18),
              _DetailSectionTitle('Charges de vente'),
              if (sale.coutTransport != null && sale.coutTransport! > 0)
                _DetailRow('Transport', formatCurrencyMad(sale.coutTransport)),
              if (sale.coutEmballage != null && sale.coutEmballage! > 0)
                _DetailRow('Emballage', formatCurrencyMad(sale.coutEmballage)),
              if (sale.coutCommission != null && sale.coutCommission! > 0)
                _DetailRow(
                  'Commission',
                  formatCurrencyMad(sale.coutCommission),
                ),
              if (sale.coutManutention != null && sale.coutManutention! > 0)
                _DetailRow(
                  'Manutention',
                  formatCurrencyMad(sale.coutManutention),
                ),
              if (sale.autresChargesVente != null &&
                  sale.autresChargesVente! > 0)
                _DetailRow(
                  'Autres charges',
                  formatCurrencyMad(sale.autresChargesVente),
                ),
              const Divider(height: 16, color: AppColors.border),
              _DetailRow(
                'Total charges',
                formatCurrencyMad(sale.totalChargesVente),
                valueColor: AppColors.warning,
                isBold: true,
              ),
              _DetailRow(
                'Montant net reçu',
                formatCurrencyMad(sale.montantNetRecuMad),
                valueColor: AppColors.success,
                isBold: true,
              ),
            ],
            const SizedBox(height: 18),
            _DetailSectionTitle('Analyse économique'),
            if (sale.coutProductionUnitaireMad != null)
              _DetailRow(
                'Coût de production / ${sale.unit}',
                formatCurrencyMad(sale.coutProductionUnitaireMad, decimals: 4),
              ),
            if (sale.coutRevientUnitaireMad != null)
              _DetailRow(
                'Coût de revient / ${sale.unit}',
                formatCurrencyMad(sale.coutRevientUnitaireMad, decimals: 4),
              ),
            if (sale.margeNetteUnitaireMad != null)
              _DetailRow(
                'Marge nette / ${sale.unit}',
                formatCurrencyMad(sale.margeNetteUnitaireMad, decimals: 4),
                valueColor: sale.margeNetteUnitaireMad! >= 0
                    ? AppColors.success
                    : AppColors.error,
                isBold: true,
              ),
            if (sale.note != null && sale.note!.isNotEmpty) ...[
              const SizedBox(height: 18),
              _DetailSectionTitle('Note'),
              Text(
                sale.note!,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Fermer'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailSectionTitle extends StatelessWidget {
  const _DetailSectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.primaryDark,
          fontSize: 13,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(
    this.label,
    this.value, {
    this.valueColor,
    this.isBold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? AppColors.text,
              fontSize: 13,
              fontWeight: isBold ? FontWeight.w900 : FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({required this.sale});

  final ParcelSale sale;

  void _openDetail(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SaleDetailSheet(sale: sale),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasCharges =
        sale.totalChargesVente != null && sale.totalChargesVente! > 0;

    return InkWell(
      onTap: () => _openDetail(context),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.point_of_sale_outlined,
                  color: AppColors.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    sale.product,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  formatDateFr(sale.saleDate),
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SaleInfoPill(
                    label: 'Quantité',
                    value:
                        '${formatNumber(sale.quantity, decimals: 2)} ${sale.unit}',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SaleInfoPill(
                    label: 'Montant',
                    value: formatCurrencyMad(sale.totalAmountMad),
                    valueColor: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _SaleInfoPill(
                    label: 'Prix unitaire',
                    value:
                        '${formatCurrencyMad(sale.unitPriceMad)} / ${sale.unit}',
                    valueColor: AppColors.primary,
                  ),
                ),
                if (hasCharges) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.warningLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            size: 14,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Charges : ${formatCurrencyMad(sale.totalChargesVente)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.warning,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _openDetail(context),
                icon: const Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: AppColors.primary,
                ),
                label: const Text(
                  'Voir le détail',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaleInfoPill extends StatelessWidget {
  const _SaleInfoPill({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor ?? AppColors.text,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySalesCard extends StatelessWidget {
  const _EmptySalesCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: const EmptyState(
        icon: Icons.receipt_long_outlined,
        title:
            "Aucune vente n'a encore été enregistrée depuis le stock de récolte.",
      ),
    );
  }
}

class _SaleWarningCard extends StatelessWidget {
  const _SaleWarningCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.warningLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.earth),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.soil,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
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

class _DateField extends StatelessWidget {
  const _DateField({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _TapField(
      label: 'Date de vente',
      value: formatDateTimeFr(date),
      icon: Icons.calendar_month_outlined,
      onTap: onTap,
    );
  }
}

class _TapField extends StatelessWidget {
  const _TapField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.primaryDark),
            ],
          ),
        ),
      ),
    );
  }
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return _TextInput(
      controller: controller,
      label: label,
      hint: hint,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    );
  }
}

class _TextInput extends StatelessWidget {
  const _TextInput({
    required this.controller,
    required this.label,
    required this.hint,
    this.keyboardType,
    this.maxLines = 1,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final TextInputType? keyboardType;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
        ),
      ),
    );
  }
}

class _ChannelDropdown extends StatelessWidget {
  const _ChannelDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _DropdownField(
      label: 'Canal de vente (facultatif)',
      value: value,
      items: items,
      labels: const {
        'marche_gros': 'marche de gros',
        'intermediaire': 'intermediaire',
        'vente_directe': 'vente directe',
        'cooperative': 'cooperative',
        'autre': 'autre',
      },
      onChanged: onChanged,
      allowEmpty: true,
    );
  }
}

class _DropdownField extends StatelessWidget {
  const _DropdownField({
    required this.label,
    required this.value,
    required this.items,
    required this.labels,
    required this.onChanged,
    this.allowEmpty = false,
  });

  final String label;
  final String? value;
  final List<String> items;
  final Map<String, String> labels;
  final ValueChanged<String?> onChanged;
  final bool allowEmpty;

  @override
  Widget build(BuildContext context) {
    final orderedItems = withOtherChoicesLast(
      items,
      labelOf: (item) => labels[item] ?? item,
    );
    final allItems = allowEmpty
        ? <String?>[null, ...orderedItems]
        : orderedItems;
    return DropdownButtonFormField<String?>(
      initialValue: value,
      items: allItems
          .map(
            (item) => DropdownMenuItem<String?>(
              value: item,
              child: Text(item == null ? '--' : labels[item] ?? item),
            ),
          )
          .toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      ),
    );
  }
}

class _CalculatedPriceCard extends StatelessWidget {
  const _CalculatedPriceCard({
    required this.unitPrice,
    required this.unit,
    this.lotUnitCost,
    this.chargesUnitPrice,
    this.coutRevientUnitPrice,
    this.estimatedNetUnitMargin,
  });

  final double? unitPrice;
  final String unit;
  final LotUnitCost? lotUnitCost;
  final double? chargesUnitPrice;
  final double? coutRevientUnitPrice;
  final double? estimatedNetUnitMargin;

  @override
  Widget build(BuildContext context) {
    final cost = lotUnitCost;
    final productionUnitCost =
        cost?.coutProductionUnitaire ?? cost?.coutRevientUnitaire;
    final permanentLabor = cost?.coutMainOeuvrePermanenteImputee ?? 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.successLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primaryLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calculate_outlined, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  unitPrice == null
                      ? 'Prix unitaire calcule automatiquement'
                      : 'Prix moyen de vente : ${formatCurrencyMad(unitPrice)} / $unit',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          if (cost != null) ...[
            const SizedBox(height: 8),
            const Divider(height: 1, color: AppColors.primaryLight),
            const SizedBox(height: 8),
            if (productionUnitCost != null)
              _InfoLine(
                label: 'Cout production',
                value: '${formatCurrencyMad(productionUnitCost)} / $unit',
              ),
            if (permanentLabor > 0)
              _InfoLine(
                label: 'MO permanente',
                value: formatCurrencyMad(permanentLabor),
              ),
            if (chargesUnitPrice != null && chargesUnitPrice! > 0)
              _InfoLine(
                label: 'Charges unit.',
                value: '${formatCurrencyMad(chargesUnitPrice)} / $unit',
              ),
            if (coutRevientUnitPrice != null)
              _InfoLine(
                label: 'Cout de revient',
                value: '${formatCurrencyMad(coutRevientUnitPrice)} / $unit',
              ),
            if (cost.prixVenteMoyen != null)
              _InfoLine(
                label: 'Prix vente moyen',
                value: '${formatCurrencyMad(cost.prixVenteMoyen)} / $unit',
              ),
            if (estimatedNetUnitMargin != null)
              _InfoLine(
                label: 'Marge nette estimee',
                value: '${formatCurrencyMad(estimatedNetUnitMargin)} / $unit',
                valueColor: estimatedNetUnitMargin! >= 0
                    ? AppColors.success
                    : AppColors.error,
              ),
            if (cost.margeNetteUnitaireSuggestion != null)
              _InfoLine(
                label: 'Marge nette suggeree',
                value: formatCurrencyMad(cost.margeNetteUnitaireSuggestion),
                valueColor: cost.margeNetteUnitaireSuggestion! >= 0
                    ? AppColors.success
                    : AppColors.error,
              ),
          ],
        ],
      ),
    );
  }
}

class _NetAmountCard extends StatelessWidget {
  const _NetAmountCard({required this.netAmount});

  final double? netAmount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primaryMedium.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              netAmount == null
                  ? 'Montant net : --'
                  : 'Montant net : ${formatCurrencyMad(netAmount)}',
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChargesSection extends StatelessWidget {
  const _ChargesSection({
    required this.transportController,
    required this.emballageController,
    required this.commissionController,
    required this.manutentionController,
    required this.autresChargesController,
  });

  final TextEditingController transportController;
  final TextEditingController emballageController;
  final TextEditingController commissionController;
  final TextEditingController manutentionController;
  final TextEditingController autresChargesController;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      child: ExpansionTile(
        title: const Text(
          'Charges de vente',
          style: TextStyle(
            color: AppColors.text,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: const Text(
          'Transport, emballage, commission...',
          style: TextStyle(
            color: AppColors.muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        iconColor: AppColors.primary,
        collapsedIconColor: AppColors.primary,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _NumberField(
            controller: transportController,
            label: 'Transport (MAD)',
            hint: '0',
          ),
          const SizedBox(height: 10),
          _NumberField(
            controller: emballageController,
            label: 'Emballage (MAD)',
            hint: '0',
          ),
          const SizedBox(height: 10),
          _NumberField(
            controller: commissionController,
            label: 'Commission (MAD)',
            hint: '0',
          ),
          const SizedBox(height: 10),
          _NumberField(
            controller: manutentionController,
            label: 'Manutention (MAD)',
            hint: '0',
          ),
          const SizedBox(height: 10),
          _NumberField(
            controller: autresChargesController,
            label: 'Autres charges (MAD)',
            hint: '0',
          ),
        ],
      ),
    );
  }
}

class _SaleRecap extends StatelessWidget {
  const _SaleRecap({
    required this.sourceParcelName,
    required this.product,
    required this.saleDate,
    required this.quantity,
    required this.unit,
    required this.amount,
    required this.unitPrice,
    required this.lot,
    required this.buyer,
    required this.channel,
    required this.note,
    this.totalCharges = 0,
    this.productionUnitCost,
    this.coutRevientUnitPrice,
    this.netAmount,
  });

  final String? sourceParcelName;
  final String? product;
  final DateTime saleDate;
  final double? quantity;
  final String unit;
  final double? amount;
  final double? unitPrice;
  final HarvestLot? lot;
  final String buyer;
  final String? channel;
  final String note;
  final double totalCharges;
  final double? productionUnitCost;
  final double? coutRevientUnitPrice;
  final double? netAmount;

  @override
  Widget build(BuildContext context) {
    final hasCharges = totalCharges > 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recapitulatif',
            style: TextStyle(
              color: AppColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          _InfoLine(label: 'Parcelle source', value: sourceParcelName ?? '--'),
          _InfoLine(label: 'Produit', value: product ?? '--'),
          _InfoLine(label: 'Lot de stock', value: lot?.lotNumber ?? '--'),
          _InfoLine(label: 'Date', value: formatDateTimeFr(saleDate)),
          _InfoLine(
            label: 'Quantite',
            value: quantity == null
                ? '--'
                : '${formatNumber(quantity, decimals: 2)} $unit',
          ),
          _InfoLine(label: 'Montant reçu', value: formatCurrencyMad(amount)),
          if (hasCharges) ...[
            _InfoLine(label: 'Charges', value: formatCurrencyMad(totalCharges)),
            _InfoLine(
              label: 'Montant net',
              value: formatCurrencyMad(netAmount),
              valueColor: (netAmount ?? 0) >= 0
                  ? AppColors.success
                  : AppColors.error,
            ),
          ],
          _InfoLine(
            label: 'Prix unitaire',
            value: unitPrice == null
                ? '--'
                : '${formatCurrencyMad(unitPrice)} / $unit',
          ),
          if (productionUnitCost != null)
            _InfoLine(
              label: 'Cout production',
              value: '${formatCurrencyMad(productionUnitCost)} / $unit',
            ),
          if (coutRevientUnitPrice != null)
            _InfoLine(
              label: 'Cout revient',
              value: '${formatCurrencyMad(coutRevientUnitPrice)} / $unit',
            ),
          if (buyer.trim().isNotEmpty)
            _InfoLine(label: 'Acheteur', value: buyer.trim()),
          if (channel != null) _InfoLine(label: 'Canal', value: channel!),
          if (note.trim().isNotEmpty)
            _InfoLine(label: 'Remarque', value: note.trim()),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              '$label :',
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? AppColors.primaryDark,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LotSelector extends StatelessWidget {
  const _LotSelector({
    required this.lots,
    required this.selectedLot,
    required this.onChanged,
  });

  final List<HarvestLot> lots;
  final HarvestLot? selectedLot;
  final ValueChanged<HarvestLot?> onChanged;

  Future<void> _openSelector(BuildContext context) async {
    final selected = await showSmartSelectionSheet<HarvestLot>(
      context,
      title: 'Choisir un lot de recolte',
      selectedValue: selectedLot,
      searchHint: 'Rechercher par lot, parcelle, culture ou qualite',
      emptyMessage: 'Aucun lot ne correspond a cette recherche.',
      options: lots.map((lot) {
        final unavailable =
            lot.remainingQuantity <= 0 || lot.status == 'epuise';
        final hasSourceParcel = (lot.parcelName ?? '').trim().isNotEmpty;
        return SmartSelectionOption<HarvestLot>(
          value: lot,
          title: lot.lotNumber,
          subtitle:
              [
                    lot.parcelName ?? 'Parcelle source non définie',
                    lot.culture,
                    lot.variety,
                  ]
                  .whereType<String>()
                  .where((item) => item.trim().isNotEmpty)
                  .join(' - '),
          meta:
              '${formatNumber(lot.remainingQuantity, decimals: 2)} ${lot.unit} disponibles | Statut : ${lot.statusLabel}',
          icon: Icons.inventory_2_outlined,
          recommended: !unavailable && hasSourceParcel,
          disabled: unavailable,
          warning: unavailable
              ? 'Lot epuise ou sans quantite disponible.'
              : hasSourceParcel
              ? null
              : 'Parcelle source non définie : à corriger pour une traçabilité complète.',
          searchText: [
            lot.quality,
            lot.status,
            lot.storageLocation,
            lot.date,
            lot.note,
          ].whereType<String>().join(' '),
        );
      }).toList(),
    );
    if (selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    return SmartSelectionField(
      label: 'Lot de recolte en stock',
      value: selectedLot == null
          ? 'Choisir un lot'
          : '${selectedLot!.lotNumber} - ${selectedLot!.culture}',
      subtitle: selectedLot == null
          ? 'La vente sort toujours d un lot avec parcelle source'
          : '${selectedLot!.parcelName ?? 'Parcelle source non définie'} - ${formatNumber(selectedLot!.remainingQuantity, decimals: 2)} ${selectedLot!.unit} disponibles',
      onTap: () => _openSelector(context),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppColors.border),
    boxShadow: [
      BoxShadow(
        color: AppColors.overlayDark,
        blurRadius: 10,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

String _dateForApi(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

String? _channelLabel(String? value) {
  return const {
    'marche_gros': 'marche de gros',
    'intermediaire': 'intermediaire',
    'vente_directe': 'vente directe',
    'cooperative': 'cooperative',
    'autre': 'autre',
  }[value];
}
